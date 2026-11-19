# ShortcutField behaviour

How our recorder/matching dependency actually behaves. Anchored to
**ShortcutField 2.5.0** (`c6ce024`); verified against the resolved checkout at
`.build/checkouts/ShortcutField` on 2026-11-14. Older sections retain their original
verification dates and revisions.

Every claim says how it was established. **Verified** = we read the source or ran
it, with the date and version. **Documented** = upstream says so. When the
dependency moves, re-check the verified claims first — no changelog will tell you
they changed.

## Contents

- [Matching is by physical key code](#matching-is-by-physical-key-code)
- [Display resolves against the current layout](#display-resolves-against-the-current-layout)
- [Event delivery](#event-delivery)
- [Window ownership and interruption (2.5.0)](#window-ownership-and-interruption-250)
- [The text-input focus gate (2.4.0)](#the-text-input-focus-gate-240)
- [Internal seams we rely on](#internal-seams-we-rely-on)
- [Beep suppression](#beep-suppression)

## Matching is by physical key code

`DiscreteShortcut.Step` stores `kind: .key(keyCode: UInt16)` and matching is
`event.type == .keyDown && event.keyCode == keyCode`
(`Matching/DiscreteShortcut+Matching.swift`). Shortcuts are therefore
**layout-independent**.

*Verified 2026-08-23 against 2.3.1; unchanged in 2.4.0.*

**Why it matters:** hazards that afflict character-keyed libraries do not apply.
⌥+letter producing `å`, Shift+number producing punctuation — these break
libraries that key off `event.key` (TanStack Hotkeys falls back to `event.code`
for exactly this reason). We nearly shipped a borrowed "⌥+letter may not work"
warning on that false premise. See
[ADR 0003](../decisions/0003-layout-exclusive-keys-warn-optionletter-does-not.md).

**The real residual:** some physical keys exist on only one keyboard family —
`kVK_ISO_Section` on ISO, `kVK_JIS_*` on JIS. Those bindings work for whoever
recorded them and are unreachable elsewhere.

## Display resolves against the current layout

`keyToCharacter(keyCode:)` goes through
`TISCopyCurrentASCIICapableKeyboardLayoutInputSource` + `UCKeyTranslate` with
`kUCKeyActionDisplay` and `kUCKeyTranslateNoDeadKeysBit`
(`DiscreteShortcut+KeyMapping.swift`, adapted from sindresorhus/KeyboardShortcuts).

*Verified 2026-08-23 against 2.3.1.*

So a key renders with the cap the user actually has, and dead keys are
suppressed. Non-Latin layouts fall back to an ASCII-capable layout — that is what
"ASCIICapable" in the API name buys.

## Event delivery

`ShortcutEventDispatcher` installs a single app-wide
`NSEvent.addLocalMonitorForEvents`, lazily on first registration and torn down
when the last handler unregisters. Handlers are called **newest-first, all of
them** during uninterrupted delivery, so prefix-sharing matchers advance in
parallel. In 2.5.0, an ownership change during a handler invalidates that delivery
pass and stops the remaining handlers; starting recording also stops fanout.

*Verified 2026-08-25 against 2.4.0; fanout exception verified 2026-11-14
against 2.5.0 (`c6ce024`), `Matching/ShortcutEventDispatcher.swift`.*

**Consequence:** it *does* see OS-level shortcuts like ⌘Space. A
first-principles guess got this wrong once.

`ShortcutRecordingState.isAnyRecording` is a global gate at the top of
`handleEvent` — while any recorder is active, no matcher sees events.

## Window ownership and interruption (2.5.0)

`ShortcutEventDispatcher.acquireKeyboardOwnership(for:)` suppresses all local
shortcut kinds for events belonging to that exact window, returning the event to
AppKit so native responder input continues. Ownership does not extend to sheets
or child windows: acquire a token for the actual attached window. The Commands
search coordinator follows its field's `window`, releasing the previous token
when the field moves, including into a sheet.

Retain `ShortcutKeyboardOwnership` for the presentation lifetime. Tokens hold the
window weakly and may overlap; delivery resumes only after the last token is
released. `release()` is idempotent. Release explicitly before hiding a reusable
window; token deinitialization also releases, scheduling cleanup on the main actor
when necessary. Releasing after the window deallocates sends no interruption.

The `register(id:onInterruption:handler:)` callback runs synchronously for every
active registration when an unowned window first becomes owned, the last token
for a live window releases, or event delivery changes windows (including to/from
windowless events). Acquiring an additional token invalidates in-flight delivery
without repeating the ownership-boundary callback. Reentrant ownership changes
do not recursively notify consumers. Custom consumers must interrupt their
matchers and cancel queued work in this callback; the older registration overload
has an empty callback. Upstream `.onShortcut` wires matcher interruption itself.

`ShortcutMatcher.handle(_:)` also detects event-window changes directly.
`interrupt()` cancels pending sequences, timeouts, and continuous throttling while
retaining claimed gesture-tail and scroll-momentum suppression until the burst
ends. `reset()` additionally discards that suppression and window history; use
`interrupt()` at ownership boundaries to avoid firing again in the same gesture.

ShortcutKit's `RegistryEventRouter` interrupts its matchers and invokes the
registry's `ContinuousCoalescer.cancelPending()`. Cancellation clears queued
magnitudes and invalidates the remainder of an already-flushing batch. It emits
no synthetic zero-magnitude callback. Native recorders, independently installed
local monitors, and ShortcutKitGlobal's Carbon hotkeys remain independent of this
local dispatcher ownership gate.

The Commands search control uses its own native field editor to check
`hasMarkedText()` before decoding keyboard commands in both `keyDown(with:)` and
`performKeyEquivalent(with:)`. This keeps Return with AppKit during composition;
the always-false control delegate method alone cannot establish that forwarding.
Synthetic marked-text tests cover this connection; real IME candidate acceptance
still requires interactive verification.

*Verified 2026-11-14 against 2.5.0 (`c6ce024`):
`Matching/ShortcutEventDispatcher.swift`, `Matching/ShortcutKeyboardOwnership.swift`,
`Matching/ShortcutMatcher.swift`, `Matching/SequenceMatcher.swift`,
`Matching/ContinuousMatcher.swift`, and `OnShortcutModifier.swift`; integration
checked in ShortcutKit's `RegistryEventRouter`, `ContinuousCoalescer`, and
`CommandSearchField`.*

## The text-input focus gate (2.4.0)

While an editable `NSTextView` is first responder, a matching keystroke is
surrendered to the field. The rule is derived from the step's **shape**, not
configured:

| Step | Behaviour while editing |
|---|---|
| Carries ⌘ or ⌃ | fires |
| Escape, F1–F20 (`producesNoText`) | fires |
| Bare key, or ⇧/⌥-only | suppressed |
| Any step where `currentStep > 0` | fires |

*Verified 2026-08-25 against 2.4.0 (`fb0e78a`).*

**`NSTextView` is the only check**, and that is sufficient: AppKit installs a
text field's *field editor* — an `NSTextView` — as first responder, so it covers
`NSTextField`, `NSSearchField`, `NSTextView`, and the SwiftUI controls backed by
them. Buttons and other non-text responders are excluded by construction.

**Known gap, upstream's own note:** a `WKWebView` with a focused `contenteditable`
reports `false`. Detecting it needs an async `evaluateJavaScript` round trip, and
this runs synchronously inside an `NSEvent` monitor.

**The gate returns `.ignored`** — the same value as "did not match". A caller
cannot distinguish a focus-gated keystroke from an unbound one. This is what
blocks our debug surface from reporting the reason; tracked in
`docs/ROADMAP.md`.

## Internal seams we rely on

Both are `internal`, reachable from our tests via `@testable import ShortcutField`
(SwiftPM builds dependencies with testability in debug).

- **`TextInputFocus.responderOverride`** — replaces the live key-window lookup.
  Needed because a unit-test process has no key window, so the live lookup always
  reports no focus. Used by `TextInputFocusGateTests`.
- **`SequenceMatcher.currentStep` / `isTracking`** — `private(set)`, so
  mid-sequence state is *not* reachable from ShortcutKit. This is the constraint
  that decided [ADR 0001](../decisions/0001-event-matching-fixes-belong-in-shortcutfield.md).

*Verified 2026-08-25 against 2.4.0.*

## Beep suppression

An intermediate chord step is a *successful* match, but ShortcutField hands the
event back to AppKit unless it must be consumed. With no responder for it, AppKit
plays the system alert sound.

`.advanced(consumeEvent: false)` means the matcher **advanced**; it never means
the prefix was rejected. `consumeEvent` is `true` only for a `keyDown` the focus
system would intercept (in `SequenceMatcher.handle(_:)`), so an ordinary ⌘K prefix
returns `false` and beeps.

*Verified 2026-08-30 against 2.4.0 (`0d4ebe1`).*

Two public entry points install the fix, both landing in
`BeepSuppressor.installOverride` (`SuppressShortcutBeep.swift`):

- **`View.suppressShortcutBeep()`** — for a hosting window you don't own, e.g. a
  `WindowGroup` scene.
- **`ShortcutTracking.installBeepSuppression()`** — the same install with no view
  or window to hang it off. Idempotent, so it is safe on every launch path.

**The mechanism is a runtime swizzle.**
`ShortcutTracking.installBeepSuppression()` passes `NSResponder.self`, so
`method_setImplementation` patches every responder in the process.
`View.suppressShortcutBeep()` passes the concrete hosting-window class; for a
standard window, `class_getInstanceMethod` resolves the inherited
`NSResponder.noResponder(for:)` method and produces the same process-wide patch.
If a custom `NSWindow` subclass overrides the selector, the modifier patches
that override instead. Installation dedupes on the *resolved method* rather than
the class passed in, but **there is no uninstall path.**

**Its behavioural reach is narrow**, which is what makes that acceptable: the
replacement returns early only when the event selector is `keyDown(with:)` *and*
`ShortcutTracking.isActive`. Every other selector, and every `keyDown` outside an
in-progress sequence, reaches the original implementation.

**Unrecognized keys still beep.** A step that fails to match calls `reset()`
before returning `.ignored`, so `isActive` is already `false` by the time AppKit
goes looking for a responder. Only genuine mid-sequence steps are silenced.

**An `NSWindow` subclass that overrides `noResponder(for:)` bypasses a
process-wide `NSResponder` patch.** Apply `View.suppressShortcutBeep()` inside
that window to patch the subclass's implementation, or override
`noResponder(for:)` directly and gate on `ShortcutTracking.isActive`.

# ShortcutKitExample

A macOS SwiftUI app that demonstrates all four ShortcutKit products in one place.
The main window is a small **canvas app** (sidebar, inspector, canvas modes, a
new-project wizard) used to show the *realistic* mechanics; the **Settings**
window doubles as an in-app showcase of every UI component.

## Run it

```bash
just example      # from the repo root — builds and launches the app
```

(`just example` runs `xcodebuild` then launches the app; to only build, run the
`xcodebuild … build` step.)

## Where each feature is demonstrated

**Main window (realistic usage)**
- **Contexts & the activation stack** — app, sidebar, inspector, and per-mode
  canvas contexts activate/deactivate as views appear (`activeShortcutContext`).
- **Mutually-exclusive contexts** — the five canvas modes, the two selection
  contexts, and the wizard each form a mutex set.
- **Global hotkeys** — `⌃⌥⌘K` activates the app and fires confetti; `⌃⌥⌘P`
  opens the nonactivating command panel via `CarbonGlobalActivator`.
- **Command palette** — `⌘K` opens a sheet. The **Commands** rail shows custom
  command results, query-aware tips, provider invalidation and continuous ticks,
  plus appearance controls (size, font, shortcut style, color overrides) applied
  to both the sheet and the floating panel.
- **Legend / Hints rail** — switch between the `KeyBindingsLegendView` playground
  and live HUD controls for view, window, and screen presentation. The main and
  Inspector windows share one `ShortcutHintPresenter`.
- **Menu bar** — the *Actions* menu shows each action's live shortcut via the
  `.shortcut(_:in:)` helper; re-binding in Settings updates it.

**Settings window (component showcase)**
- **Regular / Dense** tabs — `KeyBindingsView` in both `KeyBindingsStyle`s
  (`.standalone` presentation), with live `ContextLayout` (stacked/picker) and
  search toggles.
- **Drop-in** tab — the canned `ShortcutPreferencesView`.
- **Legend** tab — `KeyBindingsLegendView` with live `LegendStyle` (panel / sheet),
  a Compact toggle, and column / cell / size controls.
- **Quick Setup** tab — single-action `ShortcutBindingEditor` rows.
- **Diagnostics** tab — `reload()`, `clear()`, `RawState.debugDescription`, a
  `FileStore(.toml)` export, and the live conflict list.
- **Conflict badges** — a deliberately-clashing "Conflict Demo" context surfaces
  `duplicate` and `shadowedByGlobal` conflicts in the binding tables.

> Reset persisted customization with `just reset-example`.


## Command palette integration

`PaletteWiring.shared` retains one palette, provider and reusable panel for the
app lifetime. The sheet has window-local presentation state; local activation
modifiers stay on the underlying content. Registry commands dispatch to the
latest active handler in the shared registry. This example shares models across
windows; an app requiring isolated window targets should use separate registries
or explicit custom commands.

The **New Project…** handler records a pending wizard while the palette sheet is
visible. The palette's SwiftUI `onDismiss` callback drains that intent. It does
not try to open a second sheet inside the command closure. The global panel
opener is excluded from palette results.

Default shortcuts:

| Action | Default |
| --- | --- |
| Palette sheet | `⌘K` |
| Global palette panel | `⌃⌥⌘P` |
| Legend | `⌥⌘L` |
| Confetti | `⌥⌘F` |
| Cheatsheet chord demo | `⌥⌘K`, then `⌘R` |
| Diagnostics chord demo | `⌥⌘K`, then `⌘D` |

These are declared defaults. Existing persisted overrides remain effective;
inspect Settings before testing a shortcut if it behaves differently. No reset
or migration is applied by the palette integration. The registry constructor
checks the complete default set for conflicts; the existing Conflict Demo adds
its intentional conflicts through overrides afterward.

## Repeatable palette QA

Build from the repository root (the two IDE flags disable nested SwiftPM
sandboxing when this command runs under nono):

```sh
timeout 900 xcodebuild -project Example/ShortcutKitExample.xcodeproj \
  -scheme ShortcutKitExample -configuration Debug -derivedDataPath .build/Example \
  -IDEPackageSupportDisableManifestSandbox=1 \
  -IDEPackageSupportDisablePluginExecutionSandbox=1 CODE_SIGNING_ALLOWED=NO build
open .build/Example/Build/Products/Debug/ShortcutKitExample.app
```

Choose **Commands** in the main window's right rail. If the rail is hidden, use
**Actions → Toggle Legend**. Record the macOS version, keyboard/input source and
whether overrides are present with the results of this procedure.

1. Open the sheet with `⌘K` or **Commands…**. Type `increment`, press Return,
   and verify **Custom executions** increments exactly once and the sheet closes.
   Reopen and run **Add Rectangle**; a rectangle should appear, proving local
   dispatch happened before sheet teardown.
2. Type `café` or another topic and choose **Tip: café**. Verify the rail displays
   that topic. Reopen, keep the query, and choose **Palette Demo → Refresh Tips**;
   the matching row should show the next revision without changing its identity.
3. Run **Rotate Right**. The rail's rotation should decrease by exactly 10° once
   (one magnitude-1 continuous dispatch), with no repeating or terminal tick.
4. Search for **New Project** and execute the registry action. Verify the palette
   dismisses, then the project wizard appears. Cancel the wizard and reopen the
   palette to check that input works again.
5. With the sheet open, choose **Palette Demo → Fill Context**. Search `Apply Red`
   and verify the fill action is present. Switch to **Select Context**; that row
   should disappear and **Lasso** should be available. Try Return after switching
   to ensure a stale row cannot execute.
6. Enable **Palette Demo → Duplicate App Activation**. Open the sheet and verify
   each app action appears once. Disable the toggle while open; app actions should
   remain available through the original activation. Execute **Fire Confetti** once.
7. Open Settings before opening the sheet. In Settings change the binding of
   **Fire Confetti**, then inspect the open sheet's row and the Actions menu for
   the new display. Restore the user's previous binding manually afterward.
8. Keep the sheet open and press `⌃⌥⌘P`. Verify a separate panel opens. Give it a
   different query, close it with Escape, and verify the sheet's query still works.
   Reopen the panel, invoke its hotkey again, and check its query is preserved;
   hide/reopen should start an empty query.
9. With the palette closed, exercise both `⌥⌘K` chords and inspect **Chord
   executions**. Start a chord, then open the panel before its second key; typing
   there must not fire the stale chord. In the sheet, type letters matching canvas
   shortcuts and verify no canvas actions fire. Check arrows, exact Control-J/K,
   Command-Up/Down, Return, Escape with empty/nonempty text, and Tab focus traversal.
10. Put another app in front and invoke `⌃⌥⌘P`. Check search focus and text entry,
    outside-click dismissal, and that dismissal does not activate this app.
    Repeat with an IME candidate window, dead keys, VoiceOver, increased text size,
    multiple screens/Spaces and full screen.
11. Open the sheet and immediately type `increment`. Repeat opening and typing;
    every character should remain, including text entered before deferred focus
    completes. With the sheet open, open **Palette Demo** through accessibility
    automation and type an unbound key; menu navigation and Escape should remain
    responsive. Repeat with ordinary mouse menu selection.
12. Open the panel via **Palette Demo → Open Floating Panel**, type a query,
    then change the size and a color override in the Commands rail. Verify the
    visible panel restyles live without losing the query.

### Verification record

Implementation checks on 2026-11-14: package formatting, strict lint,
warnings-as-errors build and all 533 tests passed (including the hosted-sheet
integration test). The Xcode Debug example build succeeded with the command
above and resolved ShortcutField 2.5.0, TOMLKit 0.6.0 and swift-toml-edit 3.0.1.
The package's existing Commands tests cover query refresh, stale execution,
independent sessions, native field-editor delivery and panel lifecycle. The new
`CommandSheetIntegrationTests` exercises the public SwiftUI modifier, a live local
activation, Return execution and replacement-sheet presentation through `onDismiss`.

VM checks on 2026-11-19 exercised the main sheet/panel workflows on macOS 27.2,
including external-app focus, dead-key input, live rebinding, full-screen overlap
and a VoiceOver activation smoke test. Follow-up regressions cover menu-event
requeueing and deferred focus preserving text already entered. The full package
suite passes 538 tests; the AppKit suites share a serialized parent because they
share application focus across asynchronous waits.

Real IME candidates, increased system text size, multiple displays/arbitrary
desktop Spaces and macOS 13 remain unverified. The example keeps its existing
macOS 26.3 deployment target, so it is not a macOS 13 runtime check.

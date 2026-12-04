# Repository Guidelines

This is the single source of truth for agentic coding instructions. Coding agents read this file directly.

## Project Structure & Module Organization

`ShortcutKit` is a Swift Package for macOS providing higher-level shortcut management, built on top of [ShortcutField](https://github.com/nielsmadan/ShortcutField). Four library products live under `Sources/`:

- **`Sources/ShortcutKit/` (Core)** — Action registry, context activation, dispatch + notify, persistence with append-only migrations, conflict detection, lookup API (`shortcuts(for:)`, `displayStrings(for:)`, `isCustomized(_:)`, `shortcutsChanges(for:)`), menu helpers. Re-exports ShortcutField's `Shortcut` and related types via `@_exported import`.
- **`Sources/ShortcutKitUI/`** — Auto-generated settings view (`KeyBindingsView`), legend (`KeyBindingsLegendView`), and discoverability HUD (`ShortcutHintHUD`).
- **`Sources/ShortcutKitCommands/`** — Optional command aggregation/providers, SwiftUI sheet, and floating panel, backed by Core command values.
- **`Sources/ShortcutKitGlobal/`** — System-wide hotkeys via Carbon `RegisterEventHotKey`; no external dependency on `KeyboardShortcuts`.

Tests mirror the source layout under `Tests/`. Each target has its own DocC catalog (`Sources/<Target>/<Target>.docc/`).

Where to look:

| Need | Doc |
|---|---|
| Public API, concepts, guides | DocC catalogs (`Sources/<Target>/<Target>.docc/`), published to Swift Package Index |
| Decided post-1.0 limitations | [`docs/ROADMAP.md`](docs/ROADMAP.md) |
| Why something is the way it is | [`docs/decisions/`](docs/decisions/) (ADRs) |
| How ShortcutField actually behaves | [`docs/reference/shortcutfield.md`](docs/reference/shortcutfield.md) |
| Package boundaries & invariants | [`docs/architecture.md`](docs/architecture.md) |

Temporary planning files are local working material. Anything durable belongs in `docs/architecture.md`, `docs/decisions/`, `docs/reference/`, `docs/ROADMAP.md`, this file, or the DocC catalogs. Completed tracked plans are recoverable through git history.

## Build, Test, and Development Commands

Use `just` for the common workflow:

```bash
just setup          # Resolve dependencies, install hooks, and verify the checkout
just doctor         # Verify tools and hook installation
just check          # Format check, lint, strict build, and tests
just build          # Build the package (swift build -Xswiftc -warnings-as-errors)
just test           # Run the full test suite (swift test)
just lint           # Check style with SwiftLint (--strict)
just lint-fix       # Apply SwiftLint auto-corrections before submitting
just format         # Format the repository with SwiftFormat
just clean          # Remove the build directory
just example        # Build and run the SwiftUI example app
just reset-example  # Clear the example app's persisted overrides
just release          # Propose, check, confirm or override, and publish a version (needs curtains)
just release minor    # Propose a minor bump through the same confirmation flow
just release --dry-run # Inspect the release proposal without checks or publication
```

`pre-commit` (via `lefthook`) auto-runs `swiftformat` + `swiftlint --strict` on staged Swift files; `pre-push` runs `just check` and `just build-docs` through `curtains run`, so pushing needs `curtains` on `PATH` and `just release` skips whatever the push already passed. Run `just setup` on a fresh checkout to resolve dependencies and install hooks.

## Coding Style & Naming Conventions

This package targets Swift 6.2 (strict concurrency — all public types must be `Sendable`) and macOS 13+. Follow the existing style: 4-space indentation, 120-character line width, and `Sendable`-safe code for new types. UpperCamelCase for types (`ShortcutContext`), lowerCamelCase for properties and methods (`displayString`), and keep file names aligned with the primary type or extension they contain (`Shortcut+Matching.swift`-style extension files).

## Testing Guidelines

Tests use Swift Testing (`@Test`, `#expect`). Test files live in the target's matching `Tests/<Target>Tests/` directory. Cross-target integration tests live in the consuming target's test suite (e.g., UI ↔ Core integration goes in `ShortcutKitUITests/`, not `ShortcutKitTests/`).

When adding a DocC code example longer than 3 lines, add a matching test named `test_DocExample_<topicSlug>` in the target's test suite — keeps documentation from silently drifting from the API.

In `#expect`, don't put bare integer-literal arithmetic on one side of `==` against a `CGFloat`/`Double` — the macro evaluates the arithmetic operand as `Int`, giving a false failure that reads as "152.0 == 152 unequal". Use a single typed literal (`#expect(center.x == 152)`) or precompute the expected value into a `CGFloat`/`Double` `let`.

## Verifying dependency behavior

Before asserting what a dependency does — especially event handling, availability annotations, or OS event interception — read its source, don't reason from first principles. ShortcutField and KeyboardShortcuts are checked out as siblings (`../ShortcutField`, `../KeyboardShortcuts`); read them directly. (ShortcutField uses `NSEvent.addLocalMonitorForEvents`, so it *does* see OS-level shortcuts like ⌘Space — a first-principles guess got this wrong once.)

Verified findings about how ShortcutField actually behaves — key-code matching, layout-aware display, the text-input focus gate, the test seams — live in [`docs/reference/shortcutfield.md`](docs/reference/shortcutfield.md). Read it before reasoning about matching or focus; it exists because these get guessed wrong.

### Which layer a fix belongs to

Event matching, focus, and key-shape concerns belong in **ShortcutField**, not ShortcutKit — even when ShortcutKit is where the bug was noticed. Two tests:

1. Does `.onShortcut` have the same bug without ShortcutKit? If yes, a ShortcutKit-level fix leaves standalone adopters broken.
2. Does the fix need matcher-internal state (`currentStep`, step shape)? `RegistryEventRouter` sees `.advanced` only *after* a matcher consumed the event, so anything needing mid-sequence context cannot be done from here without duplicating state.

Accept the cross-repo release rather than working around it in Core. Rationale and the counter-case: [ADR 0001](docs/decisions/0001-event-matching-fixes-belong-in-shortcutfield.md), [ADR 0002](docs/decisions/0002-key-repeat-is-per-action-policy-in-core.md).

## Conflict detection

Adding a case to `Conflict` requires four wiring points, not two. The compiler catches three; the fourth is silent:

1. `Conflict.severity`
2. `Conflict.occurrences`
3. `ShortcutRegistry.describeConflict` (default-level assertion text)
4. `ConflictPopover` in ShortcutKitUI — plus a `Localizable.strings` entry per new user-facing string

`conflictsByActionRef()` needs no update: it derives refs from `occurrences`, so case 2 covers it.

## Localization

`Sources/ShortcutKitUI/Resources/en.lproj/Localizable.strings` is **hand-maintained** — SwiftPM does not extract keys from source (that is an Xcode build phase), so a new `uiString("…")` call site needs a matching entry added by hand.

A missing key is invisible in English: `String(localized:)` falls back to the key, and the keys *are* the English text, so the UI looks correct and tests pass. `LocalizationCoverageTests` scans call sites and fails on drift in both directions — missing entries and dead ones. If it fails, fix the catalogue rather than the test.

## Squashing history

Don't use the squash-commits skill's default `git merge --squash <tip> && git commit` here: the lefthook pre-commit reformats staged content (rebuilt tree diverges) and `rerere.enabled=true` replays stale conflict resolutions, producing phantom conflicts mid-rebuild. Rebuild the chain with `git commit-tree` instead (stamp each group-tip's exact tree onto a parent chain — no hook, no merge, no rerere), then `git reset --soft`. Verify `git diff ORIG_TIP NEW` is empty and keep a backup tag first.

## Phase status & phase-aware work

The original package plan used four sequential phases. The three library products in that original plan are implemented and tested; the public API is stabilizing toward 1.0. ShortcutKitCommands was subsequently added as a fourth library product. Its automated checks pass; native GUI acceptance remains outstanding (including real IME, VoiceOver, external-app focus, Spaces/full-screen, and macOS 13).

| Phase | Target | Status |
|---|---|---|
| Phase 1 | `ShortcutKit` (Core) | Implemented (pre-1.0) |
| Phase 2 | `ShortcutKitUI` | Implemented (pre-1.0) |
| Phase 3 | `ShortcutKitGlobal` | Implemented (pre-1.0) |
| Phase 4 | `shortcutkit.dev` docs site | Not started |

Each phase has its own brainstorm → spec → plan → execute cycle. Avoid pulling work from a later phase into an earlier one without revisiting the phase boundaries.

## Cross-phase invariants

All invariants in [`docs/architecture.md`](docs/architecture.md) are load-bearing. The high-impact ones for day-to-day work:

1. **Stable persistence IDs** — action raw values and context IDs persist forever; renames go through declared migrations.
2. **Headless-first** — every UI affordance has a `Sendable` data type in Core, with the SwiftUI view layered in UI.
3. **Append-only migrations** — adopter appends to the migration list; migrations are idempotent / content-detecting (Zed-style) so no version counter is needed on `RawState`.
4. **ShortcutField is canonical** — never redefine `Shortcut` / `Step` / `Kind`.
5. **Public symbol minimalism** — default `internal`; promote to `public` only when adopters need it.

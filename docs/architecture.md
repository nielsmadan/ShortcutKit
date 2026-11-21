# Architecture

ShortcutKit is one Swift package with four library products and one release tag.
The split keeps the Core usable without SwiftUI settings or Carbon hotkeys while letting adopters add presentation and hotkey layers independently.

## Product boundaries

| Product | Responsibility | Dependencies |
| --- | --- | --- |
| `ShortcutKit` | Action and context model, activation, dispatch, persistence, conflict analysis, headless key-binding data, and menu helpers | ShortcutField, TOMLKit, swift-toml-edit |
| `ShortcutKitUI` | Settings, recorder, legend, and shortcut-hint SwiftUI views | ShortcutKit, ShortcutField |
| `ShortcutKitGlobal` | System-wide registration and status through Carbon | ShortcutKit |
| `ShortcutKitCommands` | Main-actor aggregation/providers, independent presentation sessions, sheet and floating panel | ShortcutKit, ShortcutField |

`ShortcutKit` is the umbrella Core product, not a façade over the other products.
UI, Global, and Commands depend inward on Core; Core does not import them.
ShortcutField remains the canonical owner of `Shortcut`, `Shortcut.Step`, and `Shortcut.Kind`, which Core re-exports for adopters.

## Data and dispatch flow

Adopters declare `CaseIterable` string-backed `ShortcutAction` values and group them in a stable-ID `ShortcutContext`.
A `ShortcutRegistry` combines declared defaults with persisted overrides and routes active local contexts or registered global contexts.

`ShortcutContext.dispatch(_:)` invokes the active handler and publishes an action-fired event.
`ShortcutContext.notify(_:)` publishes the same event without invoking the handler, for actions the adopter already executed elsewhere.
Lookup stays on the context through `shortcuts(for:)`, `displayStrings(for:)`, `isCustomized(_:)`, and `shortcutsChanges(for:)`.

Visible features follow a headless-first split.
Core owns `Sendable` data such as `KeyBindings`; `ShortcutKitUI` renders those values and owns presentation state.

## Persistence

Only user overrides and non-default preferences are stored; declared defaults remain in code and are merged at read time.
Context IDs and action raw values are persistence identifiers and must remain stable.
Renames, moves, and resets use an append-only list of idempotent, content-detecting `ShortcutMigration` values.
There is no applied-version counter, so every shipped migration must remain safe to run again.

`TOMLFile` owns lossless assignment edits, coherent snapshots, structured
diagnostics, stale-revision checks, and atomic file replacement. A namespaced
`FileStore` owns ShortcutKit's schema within those bytes. An adopter sharing the
file with another schema owns the aggregate validation and submits one composed
edit plan, so neither schema can commit a document invalid for the other.

## Package invariants

1. The four products ship from one package and one semantic-version tag.
2. Core never depends on UI, Global, or Commands.
3. UI affordances are backed by headless `Sendable` Core values.
4. `dispatch(_:)` and `notify(_:)` remain distinct entry points.
5. Defaults live in code; persistence contains only overrides and non-default preferences.
6. Context IDs and action raw values are stable persistence IDs.
7. Migrations are append-only, idempotent, and content-detecting.
8. ShortcutField owns the shortcut value types; ShortcutKit does not redefine them.
9. Action enumeration uses `CaseIterable`, never reflection.
10. All public types are `Sendable`, and UI-bound types and mutation are main-actor isolated.
11. Public symbols are added for adopter needs; cross-target wiring stays internal or package-visible.
12. Tests live with the target that consumes the behavior, including cross-target integration tests in the consuming target's suite.

## Documentation ownership

The DocC catalogs under `Sources/<Target>/<Target>.docc/` document public APIs and adopter workflows.
This file owns package boundaries and invariants, `docs/decisions/` owns rationale, and `docs/ROADMAP.md` owns accepted future work.

## Command palette

Core owns immutable Sendable `Command` and `CommandList` values and headless fuzzy filtering. Commands owns the main-actor `CommandPalette`, synchronous `CommandProvider` contract, and independent presentation sessions. Registry sources enumerate active locals and all global contexts, including unbound actions, independently of settings visibility. Action IDs are structured `ActionRef` values; custom IDs pair a stable source namespace with a command ID.

Registry changes publish after mutation. Each visible session refreshes its own snapshot, selection, observation, and cancellable 50 ms query debounce. Execution gathers current commands synchronously, resolves the selected ID again, invokes once, then dismisses that presentation generation. Registry commands use programmatic dispatch and the latest active handler; multi-window target isolation requires separate registries or explicit custom commands. Continuous actions deliver one magnitude-1 tick.

Hosts acquire ShortcutField 2.5.0 keyboard ownership for their actual NSWindow before focusing input and release it at teardown. Ownership interrupts local matcher/coalescer work; it neither disables Carbon hotkeys nor controls unrelated event monitors. Sheets inherit their SwiftUI environment; the standalone panel uses app/system defaults. Appearance is a per-presentation `CommandPaletteAppearance` value — sheets read it from the environment, the panel from its `appearance` property (see [ADR 0008](decisions/0008-command-palette-appearance-is-a-value-type-api.md)). Replacement sheets are scheduled through the sheet modifier's SwiftUI `onDismiss` callback. See ADR 0007 for the boundary and lifecycle decisions.

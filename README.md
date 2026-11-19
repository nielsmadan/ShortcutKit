# ShortcutKit

[![Swift 6.2](https://img.shields.io/badge/Swift-6.2-orange.svg)](https://swift.org)
[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-blue.svg)](https://developer.apple.com/macos/)
[![License](https://img.shields.io/badge/license-MIT-lightgrey.svg)](LICENSE)

VS Code–style keybindings for native macOS apps. Higher-level shortcut management built on top of [ShortcutField](https://github.com/nielsmadan/ShortcutField).

> ⚠️ **Pre-release.** ShortcutKit is under active development. Public API stabilizes at 1.0 alongside the documentation site at `shortcutkit.dev`. Track what's planned in the [roadmap](docs/ROADMAP.md).

## Products

| Product | Purpose |
|---|---|
| `ShortcutKit` | Action registry, context activation, dispatch + notify, persistence, conflict detection. |
| `ShortcutKitUI` | Auto-generated settings view, legend, discoverability HUD. |
| `ShortcutKitGlobal` | System-wide (global) hotkeys integrated with the registry. |
| `ShortcutKitCommands` | Optional searchable command palette, SwiftUI sheet, and floating panel. |

## Installation

Swift Package Manager (pre-1.0 — pin a minor version, as the API may change):

```swift
dependencies: [
    .package(url: "https://github.com/nielsmadan/ShortcutKit", from: "0.5.1")
]
```

Per-target imports:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "ShortcutKit",       package: "ShortcutKit"),
        .product(name: "ShortcutKitUI",     package: "ShortcutKit"),
        .product(name: "ShortcutKitGlobal", package: "ShortcutKit"),
        .product(name: "ShortcutKitCommands", package: "ShortcutKit"),
    ]
)
```

## Command palette

Add the optional `ShortcutKitCommands` product to present registry actions and custom commands through `commandPalette(isPresented:palette:onDismiss:)` or a retained `CommandPalettePanel`. Keep the palette at app/model lifetime and local contexts active beneath the sheet. The app chooses its trigger; the example uses Command-K. See the [Commands getting started guide](Sources/ShortcutKitCommands/ShortcutKitCommands.docc/CommandsGettingStarted.md) and [example validation notes](Example/README.md).

## Status

All four products — `ShortcutKit` (Core), `ShortcutKitUI`, `ShortcutKitGlobal`, and `ShortcutKitCommands` — are implemented in this checkout. Commands is unreleased; the installation version above does not include it. The public API is stabilizing toward 1.0; the `shortcutkit.dev` docs site is still to come.

See [`docs/ROADMAP.md`](docs/ROADMAP.md) for the forward-looking backlog and [`docs/architecture.md`](docs/architecture.md) for package boundaries and invariants.

## Releases

Releases use [curtains](https://github.com/nielsmadan/curtaincall); install it first with
`brew install nielsmadan/tap/curtaincall`. Run `just release` from a clean `main` checkout with
complete history. It proposes a version, runs `just check` and `just build-docs`, then prompts.
Enter `y` to publish, a version or `patch`/`minor`/`major` to revise the proposal, or press Enter
to cancel.

`just release minor` and `just release 1.0.0` preselect an override through the same prompt.
`just release --dry-run` reads Git state and previews without the tool check, checks or
publication. `--yes` explicitly confirms unattended use; other nonterminal invocations fail.
`feat` proposes a minor bump, `fix`/`perf` a patch, and breaking changes a major bump (minor
during `0.x`). Maintenance-only changes require an explicit bump.

Curtains never fetches: the fetched `origin/main` must be an ancestor of `HEAD`. Every historical
`vMAJOR.MINOR.PATCH` tag must exist both locally and on origin and point to the same commit.

Confirmation atomically pushes `main` and an annotated tag for Swift Package Manager consumers.
There is no version-file preparation commit. The preview counts existing local commits included
in the push. Checks are declared in `scripts/release.json`. Failed pushes leave the local tag for
inspection; public tags must not be replaced.

## License

[MIT](LICENSE).

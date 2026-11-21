# Getting Started with Commands

Add the `ShortcutKitCommands` product to your application target and import both `ShortcutKit` and `ShortcutKitCommands`.

## Build and retain a palette

Pass your existing registry to `CommandPalette(registry:)`. Keep the palette and any floating panel at app/model lifetime, rather than recreating them during SwiftUI body evaluation. Active local actions and all global contexts are included, even without a Carbon activator; actions need no assigned shortcut. `includeInPalette: false` opts out independently of `includeInSettings`.

This example uses an empty registry to demonstrate a custom source:

```swift
let registry = ShortcutRegistry(contexts: [])
let palette = CommandPalette(registry: registry)
let command = Command(id: .custom(sourceID: "help", commandID: "tips"),
                      displayName: "Show Tips") { print("Tips requested") }
palette.addCommands(sourceID: "help", [command])
```

Every source ID must be stable, nonempty, and unique in that palette. Each command must use its source namespace and a unique nonempty command ID. Invalid registrations fail developer preconditions. Matching IDs identify commands; they do not imply equal metadata or behavior.

## Present a sheet or panel

Attach the sheet to content that keeps your local shortcut contexts active:

```swift
content.commandPalette(isPresented: $showsCommands, palette: palette)
```

The application chooses the trigger; no Command-K shortcut is installed by the library. A command executes synchronously while local contexts are still active, then its exact presentation is dismissed. For a replacement sheet, record a pending intent in the command closure and present it from `onDismiss`:

```swift
content.commandPalette(isPresented: $showsCommands, palette: palette,
                       onDismiss: presentPendingSheet)
```

`onDismiss` is SwiftUI's dismissal callback; it does not promise a particular responder-restoration or representable-destruction order.

Retain a `CommandPalettePanel(palette:)` and call `show()` / `hide()`. Repeated `show()` focuses an already visible panel and preserves the query; showing after hiding begins empty. `isVisible` reports its visibility. Sheet and panel sessions may overlap without sharing selection or cancelling each other's observations. Sheets inherit their SwiftUI environment; the standalone panel takes its appearance from its `appearance` property and otherwise uses app/system defaults, not a specific content view's locale or theme.

## Customize appearance

`CommandPaletteAppearance` scales the palette and restyles its fonts and colors. Apply it to a sheet with `.commandPaletteAppearance(_:)` outside `.commandPalette` (after it in the modifier chain), or pass it to a panel — setting `appearance` restyles a visible panel in place. The palette's frame bounds and the panel window are fixed; the size setting scales content within them.

```swift
let appearance = CommandPaletteAppearance(
    size: .large,
    titleFont: CommandPaletteFont(face: .named("Avenir Next")),
    shortcutStyle: .compact,
    selectionColor: .indigo.opacity(0.25)
)
content.commandPalette(isPresented: $showsCommands, palette: palette)
    .commandPaletteAppearance(appearance)
let panel = CommandPalettePanel(palette: palette, appearance: appearance)
```

Every field defaults to the built-in look, and `nil` font fields inherit, so changing a face keeps the size scaling. The composition is fixed — the search field, keyboard handling, and layout are not replaceable; build a custom UI on Core's `CommandList` data for that.

## Supply changing commands

Implement the main-actor `CommandProvider` protocol's synchronous `commands(query:) -> [Command]`. The query is trimmed. Enumerate current in-memory data quickly, without blocking I/O or mutating sources during enumeration. Palette filtering still applies to provider results. Register with `addCommandProvider(sourceID:_:)` and call `invalidateCommands()` after custom/provider state changes. Static source registration also invalidates visible sessions. `commandList(query:)` gathers fresh data even without a visible presentation.

Empty queries preserve registry order followed by source registration and provider order. Nonempty queries rank the maximum fuzzy match across name, subtitle, and individual keywords, preserving original order for ties. Registry changes refresh visible results after the new state is installed. Query edits select the first match; refresh preserves the selected ID when it survives. Typing is debounced by 50 ms; Return flushes the latest query, and clicks re-resolve their row ID before execution.

## Execution and targeting

Registry commands recheck current eligibility and call `registry.dispatch(ref)`. Dispatch uses the latest active handler for that context, which may belong to another window. Use separate registries or explicit custom commands for isolated multi-window targets. A continuous action receives one magnitude-1 tick, without a terminal zero. Opt it out if that operation is unsuitable.

Registry execution emits the existing `.programmatic` action event and can show discoverability hints according to app activity and hint preferences. Custom closures emit no registry event unless they explicitly dispatch. Execution is synchronous on MainActor, with no suspension between validation and invocation.

## Keyboard and input ownership

Arrow Up/Down and exact Control-J/K navigate; exact Command-Up/Down choose first/last. Return or keypad Enter executes; Escape dismisses. Extra modifiers are rejected. Tab and Shift-Tab retain normal focus traversal. While marked text exists, IME owns Return, Escape, and arrows; normal AppKit text editing remains native.

Each host acquires ShortcutField 2.5.0 keyboard ownership for its actual window before focus and releases it on teardown. This interrupts local pending sequence/throttle/coalescer work and preserves claimed gesture-tail suppression. It does not disable Carbon hotkeys or independent event monitors. Platform acceptance procedures and unverified runtime cases are recorded in the example README; automated seams alone do not establish real IME, VoiceOver, Spaces, or macOS 13 behavior.

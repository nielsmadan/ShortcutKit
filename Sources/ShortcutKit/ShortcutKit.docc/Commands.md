# Command Data and Filtering

Build headless command lists in Core, then optionally add ShortcutKitCommands for aggregation and presentation.

## Command values

``Command`` is an immutable Sendable value with resolved display text, optional subtitle and shortcut, keywords, and a main-actor Sendable execution closure. Its structured ID is either `.action(ActionRef)` or `.custom(sourceID:commandID:)`; dotted context/action IDs remain distinct pairs. Commands and lists do not equate content by identity.

```swift
let command = Command(id: .custom(sourceID: "help", commandID: "tips"),
                      displayName: "Show Tips", keywords: ["guide"]) {}
let list = CommandList(commands: [command])
let matches = list.filter(query: " guide ")
```

``CommandList`` exposes immutable items containing a command and score. Initial scores are zero. Filtering trims whitespace/newlines and operates on the current items: an empty query preserves that list, while subsequent filtering can only narrow it. To search a different query against all commands, start from the original list. Nonempty queries use the maximum fuzzy score across display name, subtitle, and individual keywords; ties retain original order.

## Action metadata

All `ShortcutActionDefinition` initializers and `KeyBindings.Entry` accept defaulted `includeInPalette: Bool = true` and `searchKeywords: [LocalizedStringResource] = []`. The palette resolves each action's display name, description, and keyword resource using its own locale/bundle; description falls back to context name for the subtitle. Custom callers supply already localized Strings.

Palette visibility is independent of settings visibility. Active locals, global contexts, and unbound actions are eligible unless opted out. Core owns command data and filtering without importing the optional Commands presentation module.

# 0008 — Command palette appearance is a value-type API

Date: 2026-11-21 · Status: Accepted

## Context

The palette needs restyling without giving up what makes it work. Its search
field is an AppKit `NSSearchField` that owns keyboard ownership, focus, and IME
composition per [ADR 0007](0007-command-palette-boundaries.md), so the font has
to reach it as `NSFont`, not an opaque SwiftUI `Font`. A SwiftUI `Style`
protocol would hand composition to the adopter — the search field, keyboard
handling, and row layout are exactly the parts that must stay fixed.

## Decision

Expose a `CommandPaletteAppearance` value type: a `CommandPaletteSize` scale,
per-slot `CommandPaletteFont`s, colors, and a shortcut label style, each
defaulting to the built-in look. Sheets pick it up through a
`.commandPaletteAppearance(_:)` environment modifier; the panel takes it as a
property — it has no SwiftUI parent to inherit an environment from — and
re-roots its hosting view in place when it changes.

`CommandPaletteFont` mirrors `LegendFont` rather than sharing it: Commands must
not depend on ShortcutKitUI, and Core stays presentation-free, so the two
modules each carry their own sendable font value.

## Consequences

The search field, its live field editor, and its placeholder share one resolved
`NSFont`, and the editor follows live color changes, so they cannot disagree.
Result rows resolve their own slots once per list pass. The duplicated font
type must stay in sync with `LegendFont` semantics — `nil` fields inherit,
invalid sizes are stored as `nil`, missing named faces fall back to the slot
built-in — while diverging where the palettes differ: the shortcut slot's
built-in is the monospaced system font, not the legend's Menlo, and a `nil`
`shortcutStyle` keeps the plain display string rather than `.compact`. The
panel window size is not scaled; `CommandPaletteSize` scales the content inside
the existing frame.

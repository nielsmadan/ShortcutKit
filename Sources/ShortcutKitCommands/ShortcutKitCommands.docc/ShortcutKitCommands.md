# ``ShortcutKitCommands``

Present searchable registry actions and custom commands in a SwiftUI sheet or floating panel.

## Overview

This optional fourth product shares ShortcutKit's package and release stream. It depends on Core and ShortcutField, and does not require ShortcutKitUI or ShortcutKitGlobal. Core supplies the Sendable command values and filtering; this module supplies main-actor aggregation and presentation.

Create one palette for a registry, register stable custom sources, and retain it at model lifetime. Each sheet or panel owns its query, selection, observation, and input ownership independently. There is no public embedded palette view.

## Topics

### Getting Started

- <doc:CommandsGettingStarted>

### Sources

- ``CommandPalette``
- ``CommandProvider``

### Presentation

- ``CommandPalettePanel``

### Appearance

- ``CommandPaletteAppearance``
- ``CommandPaletteFont``
- ``CommandPaletteSize``

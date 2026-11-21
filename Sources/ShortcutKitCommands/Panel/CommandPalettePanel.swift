import AppKit

@MainActor
public final class CommandPalettePanel {
    private let host: CommandPalettePanelHost

    /// Retained floating palette. `appearance` defaults to the built-in look; the sheet
    /// equivalent is the `.commandPaletteAppearance(_:)` environment modifier.
    public init(palette: CommandPalette, appearance: CommandPaletteAppearance = .default) {
        host = CommandPalettePanelHost(palette: palette, appearance: appearance)
    }

    /// The palette's appearance. Assign to restyle a visible panel in place;
    /// the query, selection, and search-field focus are preserved.
    public var appearance: CommandPaletteAppearance {
        get { host.paletteAppearance }
        set { host.paletteAppearance = newValue }
    }

    public var isVisible: Bool {
        host.isVisible
    }

    public func show() {
        host.showPalette()
    }

    public func hide() {
        host.hidePalette()
    }

    isolated deinit {
        host.hidePalette()
    }
}

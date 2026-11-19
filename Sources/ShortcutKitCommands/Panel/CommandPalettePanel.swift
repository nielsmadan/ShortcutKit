import AppKit

@MainActor
public final class CommandPalettePanel {
    private let host: CommandPalettePanelHost

    public init(palette: CommandPalette) {
        host = CommandPalettePanelHost(palette: palette)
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

import AppKit
import ShortcutKit
import ShortcutKitCommands
import SwiftUI
import Testing

@MainActor
struct CommandDocExampleTests {
    @Test func test_DocExample_customSource() {
        let registry = ShortcutRegistry(contexts: [])
        let palette = CommandPalette(registry: registry)
        let command = Command(id: .custom(sourceID: "help", commandID: "tips"),
                              displayName: "Show Tips") { print("Tips requested") }
        palette.addCommands(sourceID: "help", [command])
        #expect(palette.commandList(query: "tips").items.map(\.command.id) == [command.id])
    }

    @Test func test_DocExample_appearance() {
        _ = NSApplication.shared
        let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
        let appearance = CommandPaletteAppearance(
            size: .large,
            titleFont: CommandPaletteFont(face: .named("Avenir Next")),
            shortcutStyle: .compact,
            selectionColor: .indigo.opacity(0.25)
        )
        let content = Text("content")
        _ = content.commandPalette(isPresented: .constant(false), palette: palette)
            .commandPaletteAppearance(appearance)
        let panel = CommandPalettePanel(palette: palette, appearance: appearance)
        defer { panel.hide() }
        #expect(panel.appearance == appearance)
        #expect(panel.isVisible == false)
    }
}

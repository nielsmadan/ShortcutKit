import ShortcutKit
import ShortcutKitCommands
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
}

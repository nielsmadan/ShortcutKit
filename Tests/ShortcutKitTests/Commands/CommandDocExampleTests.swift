import ShortcutKit
import Testing

struct CommandDocExampleTests {
    @Test func test_DocExample_commandFiltering() {
        let command = Command(id: .custom(sourceID: "help", commandID: "tips"),
                              displayName: "Show Tips", keywords: ["guide"]) {}
        let list = CommandList(commands: [command])
        let matches = list.filter(query: " guide ")
        #expect(matches.items.map(\.command.id) == [command.id])
        #expect(matches.items[0].score > 0)
    }
}

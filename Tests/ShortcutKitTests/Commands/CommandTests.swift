import ShortcutKit
import Testing

struct CommandTests {
    @Test func defaultsAndStructuredIdentity() {
        let first = Command.ID.action(ActionRef(contextID: "a.b", actionID: "c"))
        let second = Command.ID.action(ActionRef(contextID: "a", actionID: "b.c"))
        let custom = Command.ID.custom(sourceID: "a.b", commandID: "c")
        #expect(Set([first, second, custom]).count == 3)
        let command = Command(id: first, displayName: "Save") {}
        #expect(command.id == first)
        #expect(command.displayName == "Save")
        #expect(command.subtitle == nil)
        #expect(command.keywords == [])
        #expect(command.shortcut == nil)
        #expect(CommandList().items.isEmpty)
        #expect(CommandList(commands: [command]).items.map(\.score) == [0])
    }

    @MainActor @Test func closureAndMetadata() {
        var executed = 0
        let command = Command(id: .custom(sourceID: "app", commandID: "save"), displayName: "Save",
                              subtitle: "Document", keywords: ["Write"], shortcut: "cmd+s") { executed += 1 }
        command.execute()
        #expect(executed == 1)
        #expect(command.subtitle == "Document")
        #expect(command.keywords == ["Write"])
        #expect(command.shortcut == Shortcut("cmd+s"))
    }
}

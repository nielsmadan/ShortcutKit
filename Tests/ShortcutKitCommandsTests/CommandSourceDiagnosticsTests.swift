import ShortcutKit
@testable import ShortcutKitCommands
import Testing

struct CommandSourceDiagnosticsTests {
    func command(_ id: Command.ID) -> Command {
        Command(id: id, displayName: "Command") {}
    }

    @Test func registrationDiagnostics() {
        #expect(CommandSourceDiagnostics.registrationIssue(sourceID: "", existingIDs: []) ==
            "Command source ID must not be empty")
        #expect(CommandSourceDiagnostics.registrationIssue(sourceID: "a", existingIDs: ["a"]) ==
            "Duplicate command source ID: a")
        #expect(CommandSourceDiagnostics.registrationIssue(sourceID: "a", existingIDs: ["b"]) == nil)
    }

    @Test func commandDiagnostics() {
        let valid = command(.custom(sourceID: "a", commandID: "one"))
        #expect(CommandSourceDiagnostics.commandsIssue([valid], sourceID: "a") == nil)
        #expect(CommandSourceDiagnostics.commandsIssue([], sourceID: "a") == nil)
        #expect(CommandSourceDiagnostics.commandsIssue([valid, valid], sourceID: "a") ==
            "Duplicate command ID in source a: one")
        #expect(CommandSourceDiagnostics.commandsIssue([valid], sourceID: "b") ==
            "Command namespace a does not match source b")
        #expect(CommandSourceDiagnostics.commandsIssue(
            [command(.custom(sourceID: "a", commandID: ""))],
            sourceID: "a"
        ) ==
            "Command ID in source a must not be empty")
        #expect(CommandSourceDiagnostics.commandsIssue([
            command(.action(ActionRef(contextID: "a", actionID: "one"))),
        ], sourceID: "a") == "Commands in source a must use custom IDs")
    }
}

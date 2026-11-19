import ShortcutKit

@MainActor
struct CommandSource {
    enum Content {
        case commands([Command])
        case provider(any CommandProvider)
    }

    let id: String
    let content: Content

    func commands(query: String) -> [Command] {
        let commands: [Command] = switch content {
        case let .commands(values): values
        case let .provider(provider): provider.commands(query: query)
        }
        let issue = CommandSourceDiagnostics.commandsIssue(commands, sourceID: id)
        precondition(issue == nil, issue ?? "Invalid commands")
        return commands
    }
}

enum CommandSourceDiagnostics {
    static func registrationIssue(sourceID: String, existingIDs: [String]) -> String? {
        guard !sourceID.isEmpty else { return "Command source ID must not be empty" }
        guard !existingIDs.contains(sourceID) else { return "Duplicate command source ID: \(sourceID)" }
        return nil
    }

    static func commandsIssue(_ commands: [Command], sourceID: String) -> String? {
        var seen: Set<String> = []
        for command in commands {
            guard case let .custom(namespace, commandID) = command.id else {
                return "Commands in source \(sourceID) must use custom IDs"
            }
            guard namespace == sourceID else {
                return "Command namespace \(namespace) does not match source \(sourceID)"
            }
            guard !commandID.isEmpty else { return "Command ID in source \(sourceID) must not be empty" }
            guard seen.insert(commandID).inserted else {
                return "Duplicate command ID in source \(sourceID): \(commandID)"
            }
        }
        return nil
    }
}

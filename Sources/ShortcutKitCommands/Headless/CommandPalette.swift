import Combine
import Foundation
import ShortcutKit

@MainActor
public final class CommandPalette: ObservableObject {
    private let registry: ShortcutRegistry
    private var sources: [CommandSource] = []
    private let changes = PassthroughSubject<Void, Never>()
    private var registryObservation: AnyCancellable?

    public init(registry: ShortcutRegistry) {
        self.registry = registry
        registryObservation = registry.commandChanges.sink { [weak self] in
            self?.invalidateCommands()
        }
    }

    public func addCommands(sourceID: String, _ commands: [Command]) {
        let issue = CommandSourceDiagnostics.commandsIssue(commands, sourceID: sourceID)
        precondition(issue == nil, issue ?? "Invalid commands")
        addSource(.init(id: sourceID, content: .commands(commands)))
    }

    public func addCommandProvider(sourceID: String, _ provider: any CommandProvider) {
        addSource(.init(id: sourceID, content: .provider(provider)))
    }

    public func commandList(query: String) -> CommandList {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let commands = registry.registryCommands() + sources.flatMap { $0.commands(query: query) }
        return CommandList(commands: commands).filter(query: query)
    }

    public func invalidateCommands() {
        objectWillChange.send()
        changes.send()
    }

    func observeChanges(_ onChange: @escaping @MainActor () -> Void) -> AnyCancellable {
        changes.sink { onChange() }
    }

    private func addSource(_ source: CommandSource) {
        let issue = CommandSourceDiagnostics.registrationIssue(sourceID: source.id, existingIDs: sources.map(\.id))
        precondition(issue == nil, issue ?? "Invalid command source")
        sources.append(source)
        invalidateCommands()
    }
}

import Combine
import Foundation
@testable import ShortcutKit
import Testing

@MainActor
struct CommandObservationTests {
    enum Action: String, ShortcutAction {
        case save
        var definition: ShortcutActionDefinition {
            .init("Save", "cmd+s")
        }
    }

    @Test func activationCallbacksSeeUUIDOrderAndCurrentCommands() {
        let context = ShortcutContext<Action>("editor")
        let registry = ShortcutRegistry(contexts: [context])
        let first = UUID()
        let second = UUID()
        var snapshots: [[UUID]] = []
        var commandCounts: [Int] = []
        let observation = registry.commandChanges.sink {
            snapshots.append(registry.activationSnapshot.entries.map(\.activationID))
            let commands = registry.registryCommands()
            commandCounts.append(commands.count)
        }
        registry.activateContext(id: "editor", activationID: first)
        registry.activateContext(id: "editor", activationID: second)
        registry.activateContext(id: "editor", activationID: first)
        registry.deactivateContext(activationID: first)
        registry.deactivateContext(activationID: second)
        #expect(snapshots == [[first], [first, second], [second, first], [second], []])
        #expect(commandCounts == [1, 1, 1, 1, 0])
        withExtendedLifetime(observation) {}
    }

    @Test func bindingCallbacksSeeInstalledOverridesResetReloadAndCommit() throws {
        let suite = "ShortcutKitTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsStore(defaults: defaults)
        let context = ShortcutContext<Action>(global: "editor") { _, _ in }
        let registry = ShortcutRegistry(contexts: [context], store: store)
        var tableSnapshots: [[Shortcut]] = []
        var commandSnapshots: [Shortcut?] = []
        let observation = registry.commandChanges.sink {
            tableSnapshots.append(registry.keyBindings.groups.flatMap(\.entries).flatMap(\.effectiveShortcuts))
            commandSnapshots.append(registry.registryCommands().first?.shortcut)
        }
        context.setShortcuts(["ctrl+s"], for: .save)
        context.reset(.save)
        context.setShortcuts(["opt+s"], for: .save)
        registry.resetAll()
        #expect(registry.flushPendingSave())
        var external = RawState()
        external[context: "editor", action: "save"] = [Shortcut("cmd+opt+s")]
        try store.save(external)
        #expect(registry.reload())
        var next = RawState()
        next[context: "editor", action: "save"] = [Shortcut("ctrl+opt+s")]
        let preparation = try registry.prepare(next)
        #expect(tableSnapshots.count == 5)
        try registry.commit(preparation.preparedState)
        #expect(tableSnapshots == [
            [Shortcut("ctrl+s")], [Shortcut("cmd+s")], [Shortcut("opt+s")],
            [Shortcut("cmd+s")], [Shortcut("cmd+opt+s")], [Shortcut("ctrl+opt+s")],
        ])
        #expect(commandSnapshots == [
            Shortcut("ctrl+s"), Shortcut("cmd+s"), Shortcut("opt+s"),
            Shortcut("cmd+s"), Shortcut("cmd+opt+s"), Shortcut("ctrl+opt+s"),
        ])
        withExtendedLifetime(observation) {}
    }
}

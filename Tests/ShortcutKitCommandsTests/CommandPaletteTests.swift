import Combine
import Foundation
@testable import ShortcutKit
@testable import ShortcutKitCommands
import Testing

@MainActor
struct CommandPaletteTests {
    enum Action: String, ShortcutAction {
        case save
        var definition: ShortcutActionDefinition {
            .init("Save", kind: .discrete)
        }
    }

    final class Provider: CommandProvider {
        var values: [Command] = []
        var queries: [String] = []
        func commands(query: String) -> [Command] {
            queries.append(query)
            return values
        }
    }

    @MainActor
    final class Observer {
        var count = 0
        var observation: AnyCancellable?
        init(palette: CommandPalette) {
            observation = palette.observeChanges { [weak self] in self?.count += 1 }
        }
    }

    func command(_ source: String, _ id: String, name: String) -> Command {
        Command(id: .custom(sourceID: source, commandID: id), displayName: name) {}
    }

    @Test func sourceOrderAndFreshQueriesWithoutObservers() {
        let context = ShortcutContext<Action>(global: "global") { _, _ in }
        let palette = CommandPalette(registry: ShortcutRegistry(contexts: [context]))
        let provider = Provider()
        provider.values = [command("provider", "one", name: "Middle")]
        palette.addCommands(sourceID: "z", [command("z", "one", name: "Zulu")])
        palette.addCommandProvider(sourceID: "provider", provider)
        palette.addCommands(sourceID: "a", [command("a", "one", name: "Alpha")])
        #expect(palette.commandList(query: "").items.map(\.command.displayName) == ["Save", "Zulu", "Middle", "Alpha"])
        #expect(palette.commandList(query: " \nMiddle  ").items.map(\.command.displayName) == ["Middle"])
        #expect(provider.queries == ["", "Middle"])
        provider.values = [command("provider", "two", name: "Fresh")]
        #expect(palette.commandList(query: "Fresh").items.map(\.command.displayName) == ["Fresh"])
        #expect(palette.commandList(query: "Zulu").items.map(\.command.displayName) == ["Zulu"])
    }

    @Test func observationsCancelIndependentlyAndReadFreshRegistration() {
        let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
        var first = 0
        var snapshots: [[String]] = []
        let firstToken = palette.observeChanges { first += 1 }
        let secondToken = palette.observeChanges {
            snapshots.append(palette.commandList(query: "").items.map(\.command.displayName))
        }
        palette.addCommands(sourceID: "one", [command("one", "a", name: "First")])
        #expect(first == 1)
        #expect(snapshots == [["First"]])
        firstToken.cancel()
        palette.addCommands(sourceID: "two", [command("two", "a", name: "Second")])
        palette.invalidateCommands()
        #expect(first == 1)
        #expect(snapshots == [["First"], ["First", "Second"], ["First", "Second"]])
        secondToken.cancel()
        palette.invalidateCommands()
        #expect(snapshots.count == 3)
    }

    @Test func registryNotificationsDeliverPostMutationValues() {
        let context = ShortcutContext<Action>("editor")
        let registry = ShortcutRegistry(contexts: [context])
        let palette = CommandPalette(registry: registry)
        var snapshots: [[Command.ID]] = []
        let token = palette.observeChanges { snapshots.append(palette.commandList(query: "").items.map(\.command.id)) }
        let activation = UUID()
        registry.activateContext(id: "editor", activationID: activation)
        registry.deactivateContext(activationID: activation)
        #expect(snapshots == [[.action(ActionRef(contextID: "editor", actionID: "save"))], []])
        withExtendedLifetime(token) {}
    }

    @Test func sameIDReplacesEveryFieldAndExecution() throws {
        let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
        let provider = Provider()
        let id = Command.ID.custom(sourceID: "dynamic", commandID: "value")
        var executions: [Int] = []
        provider.values = [Command(id: id, displayName: "Old") { executions.append(1) }]
        palette.addCommandProvider(sourceID: "dynamic", provider)
        let old = try #require(palette.commandList(query: "").items.first?.command)
        var refreshed: Command?
        let token = palette.observeChanges { refreshed = palette.commandList(query: "").items.first?.command }
        provider.values = [Command(id: id, displayName: "New", subtitle: "Details", keywords: ["Find"],
                                   shortcut: Shortcut("cmd+s")) { executions.append(2) }]
        palette.invalidateCommands()
        let new = try #require(refreshed)
        #expect(new.id == old.id)
        #expect(new.displayName == "New")
        #expect(new.subtitle == "Details")
        #expect(new.keywords == ["Find"])
        #expect(new.shortcut == Shortcut("cmd+s"))
        new.execute()
        old.execute()
        #expect(executions == [2, 1])
        withExtendedLifetime(token) {}
    }

    @Test func observerAndPaletteLifetimes() throws {
        var registry: ShortcutRegistry? = ShortcutRegistry(contexts: [])
        var palette: CommandPalette? = try CommandPalette(registry: #require(registry))
        weak let weakRegistry = registry
        weak let weakPalette = palette
        var observer: Observer? = try Observer(palette: #require(palette))
        weak let weakObserver = observer
        palette?.invalidateCommands()
        #expect(observer?.count == 1)
        observer = nil
        #expect(weakObserver == nil)
        palette?.invalidateCommands()
        registry = nil
        palette = nil
        #expect(weakPalette == nil)
        #expect(weakRegistry == nil)
    }

    @Test func retainedRegistryCommandDoesNotRetainPaletteOrRegistry() throws {
        let context = ShortcutContext<Action>(global: "global") { _, _ in }
        var registry: ShortcutRegistry? = ShortcutRegistry(contexts: [context])
        var palette: CommandPalette? = try CommandPalette(registry: #require(registry))
        weak let weakRegistry = registry
        weak let weakPalette = palette
        let value = try #require(palette?.commandList(query: "").items.first?.command)
        registry = nil
        palette = nil
        #expect(weakRegistry == nil)
        #expect(weakPalette == nil)
        value.execute()
    }
}

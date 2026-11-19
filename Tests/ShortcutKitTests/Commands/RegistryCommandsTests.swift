import Combine
import Foundation
@testable import ShortcutKit
import Testing

@MainActor
struct RegistryCommandsTests {
    enum Action: String, ShortcutAction {
        case save, unbound, hidden, continuous
        var definition: ShortcutActionDefinition {
            switch self {
            case .save: .init("Save", description: "Document", kind: .discrete, searchKeywords: ["Write"])
            case .unbound: .init("Unbound", kind: .discrete)
            case .hidden: .init("Hidden", kind: .discrete, includeInPalette: false)
            case .continuous: .init("Continuous", kind: .continuous)
            }
        }
    }

    enum Dotted: String, ShortcutAction {
        case plain = "c"
        case dotted = "b.c"
        var definition: ShortcutActionDefinition {
            .init("Action", kind: .discrete)
        }
    }

    enum LocalizedAction: String, ShortcutAction {
        case save
        static func resource(_ key: String.LocalizationValue, locale: String) -> LocalizedStringResource {
            LocalizedStringResource(key, locale: Locale(identifier: locale), bundle: .atURL(
                Bundle.module.resourceURL!.appendingPathComponent("Fixtures/CommandLocalization.bundle")
            ))
        }

        var definition: ShortcutActionDefinition {
            .init(Self.resource("command.name", locale: "de"),
                  description: Self.resource("command.description", locale: "fr"), kind: .discrete,
                  searchKeywords: [Self.resource("command.keyword", locale: "de")])
        }
    }

    @Test func resolvesEachResourcesBundleAndLocale() throws {
        let context = ShortcutContext<LocalizedAction>(global: "localized") { _, _ in }
        let registry = ShortcutRegistry(contexts: [context])
        let command = try #require(registry.registryCommands().first)
        #expect(command.displayName == "Speichern")
        #expect(command.subtitle == "Enregistrer le document")
        #expect(command.keywords == ["Schreiben"])
    }

    @Test func enumerationAndOverrides() throws {
        let local = ShortcutContext<Action>("z", displayName: "Local", includeInSettings: false)
        let global = ShortcutContext<Action>(global: "a") { _, _ in }
        let registry = ShortcutRegistry(contexts: [local, global])
        #expect(registry.registryCommands().map(\.id) == ["save", "unbound", "continuous"].map {
            .action(ActionRef(contextID: "a", actionID: $0))
        })
        let first = UUID()
        let second = UUID()
        registry.activateContext(id: "z", activationID: first)
        registry.activateContext(id: "z", activationID: second)
        local.setShortcuts(["ctrl+s", "opt+s"], for: .save)
        let commands = registry.registryCommands()
        #expect(commands.count == 6)
        #expect(commands.map(\.displayName) == ["Save", "Unbound", "Continuous", "Save", "Unbound", "Continuous"])
        let save = try #require(commands.first)
        #expect(save.id == .action(ActionRef(contextID: "z", actionID: "save")))
        #expect(save.shortcut == Shortcut("ctrl+s"))
        #expect(save.subtitle == "Document")
        #expect(save.keywords == ["Write"])
        #expect(commands[1].shortcut == nil)
        #expect(commands[1].subtitle == "Local")
        registry.deactivateContext(activationID: second)
        #expect(registry.registryCommands().count == 6)
        registry.deactivateContext(activationID: first)
        #expect(registry.registryCommands().count == 3)
    }

    @Test func retainedCommandUsesLatestHandlerAndRejectsInactiveContext() throws {
        let context = ShortcutContext<Action>("editor")
        let registry = ShortcutRegistry(contexts: [context])
        let first = UUID()
        let second = UUID()
        var calls: [String] = []
        context.__setActiveHandler({ _, _ in calls.append("first") }, for: first)
        registry.activateContext(id: "editor", activationID: first)
        let command = try #require(registry.registryCommands().first)
        context.__setActiveHandler({ _, _ in calls.append("second") }, for: second)
        registry.activateContext(id: "editor", activationID: second)
        command.execute()
        #expect(calls == ["second"])
        context.__clearActiveHandler(for: second)
        registry.deactivateContext(activationID: second)
        command.execute()
        #expect(calls == ["second", "first"])
        registry.deactivateContext(activationID: first)
        var events: [ActionFiredEvent] = []
        let observation = registry.actionFired.sink { events.append($0) }
        command.execute()
        #expect(calls == ["second", "first"])
        #expect(events.isEmpty)
        withExtendedLifetime(observation) {}
    }

    @Test func continuousDispatchAndWeakLifetime() throws {
        var ticks: [ShortcutDispatch] = []
        let context = ShortcutContext<Action>(global: "global") { _, kind in ticks.append(kind) }
        var registry: ShortcutRegistry? = ShortcutRegistry(contexts: [context])
        weak let weakRegistry = registry
        let command = try #require(registry?.registryCommands().first { $0.displayName == "Continuous" })
        var events: [ActionFiredEvent] = []
        let observation = registry?.actionFired.sink { events.append($0) }
        command.execute()
        #expect(ticks == [.continuous(magnitude: 1)])
        #expect(events.map(\.source) == [.programmatic])
        registry = nil
        #expect(weakRegistry == nil)
        command.execute()
        #expect(ticks == [.continuous(magnitude: 1)])
        withExtendedLifetime(observation) {}
    }

    @Test func dottedPairsRemainDistinctInConversion() {
        let first = ShortcutContext<Dotted>(global: "a.b") { _, _ in }
        let second = ShortcutContext<Dotted>(global: "a") { _, _ in }
        let registry = ShortcutRegistry(contexts: [first, second])
        let identities = registry.registryCommands().map(\.id)
        #expect(Set(identities).count == 4)
        #expect(identities.contains(.action(ActionRef(contextID: "a.b", actionID: "c"))))
        #expect(identities.contains(.action(ActionRef(contextID: "a", actionID: "b.c"))))
    }
}

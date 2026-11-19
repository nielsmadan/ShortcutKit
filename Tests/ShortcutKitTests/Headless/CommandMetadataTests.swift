import Foundation
@testable import ShortcutKit
import Testing

@MainActor
@Suite("Command metadata") struct CommandMetadataTests {
    enum Action: String, ShortcutAction {
        case save, unbound
        var definition: ShortcutActionDefinition {
            switch self {
            case .save:
                .init("Save", "cmd+s", description: "Save document",
                      includeInPalette: false, searchKeywords: ["Write", "Document"])
            case .unbound:
                .init("Unbound", kind: .discrete, searchKeywords: ["Unassigned"])
            }
        }
    }

    private func expectMetadata(_ bindings: KeyBindings, boundOnly: Bool = false) throws {
        let entries = bindings.groups.flatMap(\.entries)
        let save = try #require(entries.first { $0.actionID == "save" })
        #expect(save.includeInPalette == false)
        #expect(save.searchKeywords == ["Write", "Document"])
        #expect(save.description == "Save document")
        #expect(save.displayName == "Save")
        if !boundOnly {
            let unbound = try #require(entries.first { $0.actionID == "unbound" })
            #expect(unbound.includeInPalette)
            #expect(unbound.searchKeywords == ["Unassigned"])
        }
    }

    @Test("entry initializer keeps existing call sites compatible")
    func entryDefaultsAndExplicitMetadata() {
        let entry = KeyBindings.Entry(contextID: "editor", actionID: "save", displayName: "Save",
                                      kind: .discrete, effectiveShortcuts: [], isCustomized: false, conflicts: [])
        #expect(entry.includeInPalette)
        #expect(entry.searchKeywords == [])
        let explicit = KeyBindings.Entry(contextID: "editor", actionID: "save", displayName: "Save",
                                         kind: .discrete, effectiveShortcuts: [], isCustomized: false, conflicts: [],
                                         includeInPalette: false, searchKeywords: ["Write"])
        #expect(explicit.includeInPalette == false)
        #expect(explicit.searchKeywords == ["Write"])
    }

    @Test("metadata survives binding projections and persistence refreshes")
    func metadataSurvivesRefreshes() throws {
        let suite = "ShortcutKitTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsStore(defaults: defaults)
        let context = ShortcutContext<Action>("editor", includeInSettings: false)
        let registry = ShortcutRegistry(contexts: [context], store: store)
        registry.activateContext(id: "editor", activationID: UUID())
        try expectMetadata(registry.keyBindings)
        try expectMetadata(registry.activeBindings())
        try expectMetadata(registry.bindings(for: ["editor"]))
        try expectMetadata(registry.keyBindings.filter(query: "Save"), boundOnly: true)
        try expectMetadata(registry.keyBindings.boundOnly(), boundOnly: true)

        context.setShortcuts(["ctrl+s"], for: .save)
        try expectMetadata(registry.activeBindings())
        #expect(context.shortcuts(for: .save) == [Shortcut("ctrl+s")])
        context.reset(.save)
        try expectMetadata(registry.keyBindings)
        #expect(context.shortcuts(for: .save) == [Shortcut("cmd+s")])
        #expect(registry.flushPendingSave())
        var external = RawState()
        external[context: "editor", action: "save"] = [Shortcut("cmd+opt+s")]
        try store.save(external)
        #expect(registry.reload())
        try expectMetadata(registry.activeBindings())
        #expect(context.shortcuts(for: .save) == [Shortcut("cmd+opt+s")])
    }
}

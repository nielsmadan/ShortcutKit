import Foundation
@testable import ShortcutKit
import Testing

@Suite("ShortcutAction") struct ShortcutActionTests {
    enum SampleAction: String, ShortcutAction {
        case save, quit
        var definition: ShortcutActionDefinition {
            switch self {
            case .save: .init("Save", "cmd+s")
            case .quit: .init("Quit", kind: .discrete)
            }
        }
    }

    @Test("definition carries displayName, kind, and defaultShortcuts")
    func definitionFields() {
        let save = SampleAction.save.definition
        #expect(save.displayName == "Save")
        #expect(save.kind == .discrete)
        let expected: Shortcut = "cmd+s"
        #expect(save.defaultShortcuts == [expected])
    }

    @Test("kind defaults to .discrete when no shortcut is given")
    func defaultsToDiscrete() {
        let quit = SampleAction.quit.definition
        #expect(quit.kind == .discrete)
        #expect(quit.defaultShortcuts.isEmpty)
    }

    @Test("raw value is the stable persistence ID")
    func rawValueIsID() {
        #expect(SampleAction.save.rawValue == "save")
    }

    @Test("multi-default same-kind action keeps defaults and kind")
    func multipleDefaultsSameKindAreAccepted() {
        let def = ShortcutActionDefinition(
            "Undo", defaults: [Shortcut("cmd+z"), Shortcut("ctrl+z")]
        )
        #expect(def.kind == .discrete)
        #expect(def.defaultShortcuts.count == 2)
    }

    @Test("all initializer forms retain localized metadata and action policy")
    func paletteMetadataInitializers() {
        let name = LocalizedStringResource("Localized action", locale: Locale(identifier: "de"))
        let description = LocalizedStringResource("Localized description", locale: Locale(identifier: "fr"))
        let keywords = [LocalizedStringResource("Keyword", locale: Locale(identifier: "es"))]
        let shortcut = Shortcut("cmd+pinch-out @0.5")
        let definitions = [
            ShortcutActionDefinition(name, description: description, defaults: [shortcut],
                                     allowsKeyRepeat: false, includeInPalette: false, searchKeywords: keywords),
            ShortcutActionDefinition(name, description: description, kind: .continuous,
                                     allowsKeyRepeat: false, includeInPalette: false, searchKeywords: keywords),
            ShortcutActionDefinition(name, shortcut, description: description,
                                     allowsKeyRepeat: false, includeInPalette: false, searchKeywords: keywords),
        ]
        for (index, definition) in definitions.enumerated() {
            #expect(definition.displayName == name)
            #expect(definition.description == description)
            #expect(definition.kind == .continuous)
            #expect(definition.defaultShortcuts == (index == 1 ? [] : [shortcut]))
            #expect(definition.allowsKeyRepeat == false)
            #expect(definition.includeInPalette == false)
            #expect(definition.searchKeywords == keywords)
        }
    }

    @Test("all initializer forms preserve default palette and repeat policies")
    func paletteMetadataDefaults() {
        let definitions = [
            ShortcutActionDefinition("Action", defaults: ["cmd+s"]),
            ShortcutActionDefinition("Action", kind: .continuous),
            ShortcutActionDefinition("Action", "cmd+s"),
        ]
        for definition in definitions {
            #expect(definition.includeInPalette)
            #expect(definition.searchKeywords == [])
            #expect(definition.allowsKeyRepeat)
            #expect(definition.description == nil)
        }
    }
}

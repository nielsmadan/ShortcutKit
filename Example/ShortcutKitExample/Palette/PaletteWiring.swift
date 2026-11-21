import Combine
import ShortcutKit
import ShortcutKitCommands

@MainActor
final class PaletteWiring: ObservableObject {
    static let shared = PaletteWiring(registry: ContextWiring.shared)

    let palette: CommandPalette
    let panel: CommandPalettePanel
    private let tips = TipsCommandProvider()
    @Published private(set) var customExecutionCount = 0
    @Published private(set) var tipMessage = "No tip selected"
    @Published private(set) var providerRevision = 1
    @Published var duplicateActivation = false
    @Published var appearanceConfiguration = PaletteAppearanceConfiguration() {
        didSet { panel.appearance = appearanceConfiguration.appearance }
    }

    init(registry: ShortcutRegistry) {
        palette = CommandPalette(registry: registry)
        panel = CommandPalettePanel(palette: palette)
        palette.addCommands(sourceID: "example.custom", [Command(
            id: .custom(sourceID: "example.custom", commandID: "increment"),
            displayName: "Increment Palette Counter",
            subtitle: "Updates the counter in the main window",
            keywords: ["custom", "demo"],
            execute: { [weak self] in self?.customExecutionCount += 1 }
        )])
        tips.showTip = { [weak self] message in self?.tipMessage = message }
        palette.addCommandProvider(sourceID: "example.tips", tips)
    }

    func refreshTips() {
        providerRevision += 1
        tips.revision = providerRevision
        palette.invalidateCommands()
    }
}

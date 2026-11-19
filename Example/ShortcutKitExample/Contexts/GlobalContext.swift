import AppKit
import Combine
import ShortcutKit
import ShortcutKitCommands

enum GlobalAction: String, ShortcutAction {
    case openCommandPanel
    case activateAndConfetti

    var definition: ShortcutActionDefinition {
        switch self {
        case .openCommandPanel:
            .init("Open Command Panel", Shortcut("ctrl+opt+cmd+p"), includeInPalette: false)
        case .activateAndConfetti:
            .init("Activate + Confetti", Shortcut("ctrl+opt+cmd+k"))
        }
    }
}

@MainActor
final class GlobalContextModel: ObservableObject {
    let context: ShortcutContext<GlobalAction>

    init() {
        // Global actions can fire without a mounted view, so they bind here.
        context = ShortcutContext<GlobalAction>(global: "global") { action, _ in
            switch action {
            case .openCommandPanel:
                PaletteWiring.shared.panel.show()
            case .activateAndConfetti:
                NSApp.activate(ignoringOtherApps: true)
                ContextWiring.app.confettiTriggerCount += 1
            }
        }
    }
}

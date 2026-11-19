import AppKit
import Combine
import ShortcutKit

enum AppAction: String, ShortcutAction {
    case openCommandPalette
    case toggleLegend
    case closeWindow
    case openSettings
    case fireConfetti
    case openInspector
    case newProject
    case openShortcutCheatsheet
    case toggleDiagnosticsOverlay

    var definition: ShortcutActionDefinition {
        switch self {
        case .openCommandPalette: .init("Command Palette…", Shortcut("cmd+k"), includeInPalette: false)
        case .toggleLegend: .init("Toggle Legend", Shortcut("cmd+opt+l"))
        case .closeWindow: .init("Close Window", Shortcut("cmd+w"))
        case .openSettings: .init("Settings…", Shortcut("cmd+comma"))
        case .fireConfetti: .init("Fire Confetti", Shortcut("cmd+opt+f"))
        case .openInspector: .init("Show Inspector", Shortcut("cmd+i"))
        case .newProject: .init("New Project…", Shortcut("cmd+n"))
        case .openShortcutCheatsheet:
            .init("Open Full Keyboard Shortcut Reference Cheatsheet", Shortcut("cmd+opt+k cmd+r"))
        case .toggleDiagnosticsOverlay:
            .init("Toggle Diagnostics Overlay Showing Frame Timings and Layout Bounds", Shortcut("cmd+opt+k cmd+d"))
        }
    }
}

@MainActor
final class AppContextModel: ObservableObject {
    @Published var legendVisible = true
    @Published var confettiTriggerCount = 0
    @Published var inspectorOpenSignal = 0
    @Published var newProjectSignal = 0
    @Published var openSettingsSignal = 0
    @Published var chordDemoSignal = 0
    let context: ShortcutContext<AppAction>

    init() {
        context = ShortcutContext<AppAction>("app", displayName: "Application")
    }

    func handle(_ action: AppAction, _: ShortcutDispatch) {
        switch action {
        case .openCommandPalette: break
        case .toggleLegend: legendVisible.toggle()
        case .closeWindow: NSApp.keyWindow?.close()
        case .openSettings: openSettingsSignal += 1
        case .fireConfetti: confettiTriggerCount += 1
        case .openInspector: inspectorOpenSignal += 1
        case .newProject: newProjectSignal += 1
        case .openShortcutCheatsheet, .toggleDiagnosticsOverlay: chordDemoSignal += 1
        }
    }
}

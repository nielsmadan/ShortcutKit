import ShortcutKit
import ShortcutKitCommands
import SwiftUI

@main
struct ShortcutKitExampleApp: App {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject private var paletteModel = PaletteWiring.shared
    @ObservedObject private var appModel = ContextWiring.app

    init() {
        ContextWiring.startGlobalActivator()
    }

    var body: some Scene {
        WindowGroup("ShortcutKit Example") {
            RootBridge(appModel: appModel)
        }
        .defaultSize(width: 1200, height: 760)
        .commands {
            CommandMenu("Actions") {
                Button("Command Palette…") { ContextWiring.app.context.dispatch(.openCommandPalette) }
                    .shortcut(.openCommandPalette, in: ContextWiring.app.context)
                Button("Toggle Legend") { ContextWiring.app.context.dispatch(.toggleLegend) }
                    .shortcut(.toggleLegend, in: ContextWiring.app.context)
                Button("Show Inspector") { ContextWiring.app.context.dispatch(.openInspector) }
                    .shortcut(.openInspector, in: ContextWiring.app.context)
                Button("New Project…") { ContextWiring.app.context.dispatch(.newProject) }
                    .shortcut(.newProject, in: ContextWiring.app.context)
                Button("Fire Confetti") { ContextWiring.app.context.dispatch(.fireConfetti) }
                    .shortcut(.fireConfetti, in: ContextWiring.app.context)
            }
            CommandMenu("Palette Demo") {
                Button("Open Floating Panel") { paletteModel.panel.show() }
                Button("Refresh Tips") { paletteModel.refreshTips() }
                Toggle("Duplicate App Activation", isOn: $paletteModel.duplicateActivation)
                Button("Select Context") { ContextWiring.canvas.activeMode = .select }
                Button("Fill Context") { ContextWiring.canvas.activeMode = .fill }
            }
            CommandMenu("Debug") {
                Button("Shortcut Debug…") { openWindow(id: "shortcut-debug") }
            }
        }
        Window("Shortcut Debug", id: "shortcut-debug") {
            DebugWindowView()
        }
        .defaultSize(width: 520, height: 320)
        WindowGroup("Inspector", id: "inspector") {
            InspectorWindowView()
                .environmentObject(ContextWiring.inspector)
        }
        Settings {
            ExampleSettingsView()
        }
    }
}

@MainActor
private struct RootBridge: View {
    @ObservedObject var appModel: AppContextModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        MainWindowView()
            .onChange(of: appModel.inspectorOpenSignal) { _, _ in
                openWindow(id: "inspector")
            }
            .onChange(of: appModel.openSettingsSignal) { _, _ in
                openSettings()
            }
    }
}

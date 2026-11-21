import AppKit
import Combine
@testable import ShortcutKit
@testable import ShortcutKitCommands
import SwiftUI
import Testing

extension CommandAppKitTests {
    @Suite(.serialized)
    @MainActor
    struct CommandSheetIntegrationTests {
        enum Action: String, ShortcutAction {
            case newProject
            var definition: ShortcutActionDefinition {
                .init("New Project", kind: .discrete)
            }
        }

        @MainActor
        final class Model: ObservableObject {
            @Published var showingPalette = false
            @Published var showingReplacement = false
            var pendingReplacement = false
            var events: [String] = []
            let context = ShortcutContext<Action>("sheet.integration")
            let registry: ShortcutRegistry
            let palette: CommandPalette

            init() {
                registry = ShortcutRegistry(contexts: [context])
                palette = CommandPalette(registry: registry)
            }

            func execute(_: Action, _: ShortcutDispatch) {
                events.append("execute")
                pendingReplacement = true
            }

            func didDismiss() {
                events.append("dismiss")
                if pendingReplacement {
                    pendingReplacement = false
                    showingReplacement = true
                }
            }
        }

        @MainActor
        struct Host: View {
            @ObservedObject var model: Model
            var body: some View {
                Text("Underlying content")
                    .frame(width: 640, height: 480)
                    .activeShortcutContext(model.context, dispatch: model.execute)
                    .commandPalette(isPresented: $model.showingPalette, palette: model.palette,
                                    onDismiss: model.didDismiss)
                    .sheet(isPresented: $model.showingReplacement) {
                        Text("Replacement project sheet")
                            .frame(width: 320, height: 200)
                            .onAppear { model.events.append("replacement") }
                    }
            }
        }

        @MainActor
        struct StyledHost: View {
            @ObservedObject var model: Model
            var body: some View {
                Text("Underlying content")
                    .frame(width: 640, height: 480)
                    .commandPalette(isPresented: $model.showingPalette, palette: model.palette)
                    .commandPaletteAppearance(CommandPaletteAppearance(
                        searchFont: CommandPaletteFont(size: 21)
                    ))
            }
        }

        @Test func localExecutionOpensReplacementAfterSwiftUISheetDismissal() async throws {
            _ = NSApplication.shared
            let model = Model()
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: Host(model: model))
            window.makeKeyAndOrderFront(nil)
            defer {
                if let sheet = window.attachedSheet {
                    window.endSheet(sheet)
                }
                window.contentView = nil
                window.orderOut(nil)
                window.close()
            }
            try await waitFor { model.palette.commandList(query: "").items.count == 1 }
            model.showingPalette = true
            try await waitFor { searchField(in: window.attachedSheet?.contentView)?.currentEditor() != nil }
            let sheet = try #require(window.attachedSheet)
            let field = try #require(searchField(in: sheet.contentView))
            let editor = try #require(field.currentEditor())
            #expect(model.palette.commandList(query: "").items.map(\.command.displayName) == ["New Project"])
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: sheet.windowNumber, context: nil, characters: "\r",
                charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36
            ))
            editor.keyDown(with: event)
            try await waitFor { model.events.contains("replacement") }
            #expect(model.events == ["execute", "dismiss", "replacement"])
            #expect(model.showingPalette == false)
            #expect(model.showingReplacement)
            #expect(window.attachedSheet != nil)
            #expect(window.attachedSheet !== sheet)
        }

        @Test func sheetInheritsAppearanceFromEnvironment() async throws {
            _ = NSApplication.shared
            let model = Model()
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: StyledHost(model: model))
            window.makeKeyAndOrderFront(nil)
            defer {
                if let sheet = window.attachedSheet {
                    window.endSheet(sheet)
                }
                window.contentView = nil
                window.orderOut(nil)
                window.close()
            }
            model.showingPalette = true
            try await waitFor { searchField(in: window.attachedSheet?.contentView) != nil }
            let field = try #require(searchField(in: window.attachedSheet?.contentView))
            #expect(field.font?.pointSize == 21)
        }
    }
}

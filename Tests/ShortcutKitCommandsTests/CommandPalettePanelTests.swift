import AppKit
@testable import ShortcutField
@testable import ShortcutKit
@testable import ShortcutKitCommands
import Testing

extension CommandAppKitTests {
    @Suite(.serialized)
    @MainActor
    struct CommandPalettePanelTests {
        @Test func placementPrioritiesAndBounds() {
            let frames = [CGRect(x: -1200, y: -200, width: 1200, height: 800),
                          CGRect(x: 0, y: 0, width: 1000, height: 700)]
            #expect(CommandPanelPlacement.screenIndex(frames: frames, keyWindowIndex: 1,
                                                      pointer: CGPoint(x: -100, y: 0), mainIndex: 0) == 1)
            #expect(CommandPanelPlacement.screenIndex(frames: frames, keyWindowIndex: nil,
                                                      pointer: CGPoint(x: -100, y: 0), mainIndex: 1) == 0)
            #expect(CommandPanelPlacement.screenIndex(frames: frames, keyWindowIndex: nil,
                                                      pointer: CGPoint(x: 9000, y: 0), mainIndex: 1) == 1)
            #expect(CommandPanelPlacement.screenIndex(frames: frames, keyWindowIndex: nil,
                                                      pointer: CGPoint(x: 9000, y: 0), mainIndex: nil) == 0)
            #expect(CommandPanelPlacement.screenIndex(frames: [], keyWindowIndex: nil,
                                                      pointer: .zero, mainIndex: nil) == nil)
            #expect(CommandPanelPlacement.frame(in: frames[0]) == CGRect(x: -880, y: 160, width: 560, height: 400))
            let small = CGRect(x: -100, y: -300, width: 200, height: 100)
            #expect(CommandPanelPlacement.frame(in: small) == small)
        }

        @Test func nativePanelLifecycleAndOwnership() throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let host = CommandPalettePanelHost(palette: palette)
            defer { host.hidePalette(); host.close() }
            host.showPalette()
            #expect(host.isVisible)
            #expect(host.canBecomeKey)
            #expect(host.canBecomeMain == false)
            #expect(host.hidesOnDeactivate == false)
            #expect(host.becomesKeyOnlyIfNeeded == false)
            #expect(host.styleMask.contains(.nonactivatingPanel))
            #expect(host.ignoresMouseEvents == false)
            #expect(host.level == .floating)
            let field = try #require(host.searchField)
            #expect(field.needsPanelToBecomeKey)
            let editor = try #require(field.currentEditor() as? NSTextView)
            #expect(host.firstResponder === editor)
            editor.insertText("query", replacementRange: NSRange(location: 0, length: 0))
            #expect(host.session.query == "query")
            let opening = host.session.generation
            host.showPalette()
            #expect(host.session.generation == opening)
            #expect(host.session.query == "query")
            let dispatcher = ShortcutEventDispatcher.shared
            let registration = UUID()
            var deliveries = 0
            dispatcher.register(id: registration) { _ in deliveries += 1; return .ignored }
            defer { dispatcher.unregister(id: registration) }
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                                      timestamp: 0, windowNumber: host.windowNumber, context: nil,
                                                      characters: "x", charactersIgnoringModifiers: "x",
                                                      isARepeat: false, keyCode: 7))
            _ = dispatcher.handleEvent(event)
            #expect(deliveries == 0)
            host.hidePalette()
            #expect(host.isVisible == false)
            #expect(host.session.isActive == false)
            _ = dispatcher.handleEvent(event)
            #expect(deliveries == 1)
            host.hidePalette()
            host.showPalette()
            #expect(host.session.query == "")
            #expect(field.stringValue == "")
            #expect(host.session.generation != opening)
            _ = dispatcher.handleEvent(event)
            #expect(deliveries == 1)
        }

        @Test func reentrantExecutionAndStaleFocusCheckPreserveReopening() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let host = CommandPalettePanelHost(palette: palette)
            defer { host.hidePalette(); host.close() }
            palette.addCommands(sourceID: "test", [Command(id: .custom(sourceID: "test", commandID: "reopen"),
                                                           displayName: "Reopen")
            { [weak host] in
                host?.hidePalette()
                host?.showPalette()
                }])
            host.showPalette()
            let opening = host.session.generation
            host.scheduleFocusCheck()
            let staleFocusCheck = try #require(host.focusCheck)
            host.session.executeSelected()
            await staleFocusCheck.value
            #expect(host.isVisible)
            #expect(host.session.isActive)
            #expect(host.session.generation != opening)
            #expect(host.session.isExecuting == false)
        }

        @Test func genuineFocusLossHidesPanel() async throws {
            _ = NSApplication.shared
            let host = CommandPalettePanelHost(palette: CommandPalette(registry: ShortcutRegistry(contexts: [])))
            defer { host.hidePalette(); host.close() }
            host.showPalette()
            host.resignKey()
            host.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: host))
            let focusCheck = try #require(host.focusCheck)
            await focusCheck.value
            #expect(host.isVisible == false)
            #expect(host.session.isActive == false)
        }

        @Test func deactivationDefersForCompositionThenEndsTheSession() async throws {
            _ = NSApplication.shared
            let host = CommandPalettePanelHost(palette: CommandPalette(registry: ShortcutRegistry(contexts: [])))
            defer { host.hidePalette(); host.close() }
            host.showPalette()
            let editor = try #require(host.searchField?.currentEditor() as? NSTextView)
            editor.setMarkedText("あ", selectedRange: NSRange(location: 1, length: 0),
                                 replacementRange: NSRange(location: NSNotFound, length: 0))
            NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
            let compositionCheck = try #require(host.focusCheck)
            await compositionCheck.value
            #expect(host.isVisible)
            #expect(host.session.isActive)
            editor.unmarkText()
            NotificationCenter.default.post(name: NSText.didChangeNotification, object: editor)
            let completedCompositionCheck = try #require(host.focusCheck)
            await completedCompositionCheck.value
            #expect(host.isVisible == false)
            #expect(host.session.isActive == false)
        }

        @Test func appearanceRestylesVisiblePanelInPlace() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let panel = CommandPalettePanel(
                palette: palette,
                appearance: CommandPaletteAppearance(searchFont: CommandPaletteFont(size: 19))
            )
            defer { panel.hide() }
            panel.show()
            #expect(panel.isVisible)
            let host = try #require(NSApp.windows.compactMap { $0 as? CommandPalettePanelHost }.first { $0.isVisible })
            defer { host.close() }
            let contentView = try #require(host.contentView)
            let generation = host.session.generation
            host.session.updateQuery("kept")
            let field = try #require(host.searchField)
            for _ in 0 ..< 100 where field.font?.pointSize != 19 {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(field.font?.pointSize == 19)
            panel.appearance = CommandPaletteAppearance(size: .large)
            for _ in 0 ..< 100 where field.font?.pointSize != 18 {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(field.font?.pointSize == 18)
            #expect(host.contentView === contentView)
            #expect(host.session.generation == generation)
            #expect(host.session.isActive)
            #expect(host.session.query == "kept")
        }

        @Test func publicOwnerTeardownClosesItsReusableHost() throws {
            _ = NSApplication.shared
            var panel: CommandPalettePanel? = CommandPalettePanel(
                palette: CommandPalette(registry: ShortcutRegistry(contexts: []))
            )
            panel?.show()
            let host = try #require(NSApp.windows.compactMap { $0 as? CommandPalettePanelHost }.first { $0.isVisible })
            #expect(panel?.isVisible == true)
            panel = nil
            #expect(host.isVisible == false)
            #expect(host.session.isActive == false)
        }
    }
}

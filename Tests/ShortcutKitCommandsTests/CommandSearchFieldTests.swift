import AppKit
@testable import ShortcutField
@testable import ShortcutKit
@testable import ShortcutKitCommands
import Testing

extension CommandAppKitTests {
    @Suite(.serialized)
    @MainActor
    struct CommandSearchFieldTests {
        @MainActor
        final class Fixture {
            let session: CommandPresentationSession
            let coordinator: CommandSearchField.Coordinator
            let field = PaletteSearchField(frame: NSRect(x: 10, y: 10, width: 300, height: 28))
            let window: NSWindow
            var executions = 0

            init(focusImmediately: Bool = true, commandNames: [String] = ["Alpha", "Beta", "Gamma"]) {
                _ = NSApplication.shared
                let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
                session = CommandPresentationSession(palette: palette, onDismiss: {})
                coordinator = CommandSearchField.Coordinator(session: session)
                window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 100),
                                  styleMask: [.titled], backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                palette.addCommands(sourceID: "test", commandNames.map { name in
                    Command(id: .custom(sourceID: "test", commandID: name), displayName: name) { [weak self] in
                        self?.executions += 1
                    }
                })
                session.begin()
                field.installEditor()
                field.commandHandler = { [weak coordinator] event, marked in
                    coordinator?.handle(event: event, hasMarkedText: marked) ?? false
                }
                field.delegate = coordinator
                field.attachmentChanged = { [weak coordinator] field in coordinator?.attach(field) }
                coordinator.update(session: session, field: field)
                window.contentView?.addSubview(field)
                window.makeKeyAndOrderFront(nil)
                if focusImmediately {
                    window.makeFirstResponder(field)
                }
            }

            func close() {
                coordinator.tearDown()
                window.orderOut(nil)
                window.close()
            }

            func send(_ key: UInt16, _ characters: String, modifiers: NSEvent.ModifierFlags = []) throws {
                let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                                                          timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                          characters: characters,
                                                          charactersIgnoringModifiers: characters,
                                                          isARepeat: false, keyCode: key))
                NSApp.sendEvent(event)
            }
        }

        @Test func nativeFieldEditorTypesNavigatesAndExecutes() throws {
            let fixture = Fixture()
            defer { fixture.close() }
            let editor = try #require(fixture.field.currentEditor() as? NSTextView)
            #expect(fixture.window.firstResponder === editor)
            try fixture.send(125, "\u{F701}")
            #expect(fixture.session.selectedID == .custom(sourceID: "test", commandID: "Beta"))
            try fixture.send(126, "\u{F700}", modifiers: .command)
            #expect(fixture.session.selectedID == .custom(sourceID: "test", commandID: "Alpha"))
            try fixture.send(5, "g")
            #expect(fixture.session.query == "g")
            try fixture.send(36, "\r")
            #expect(fixture.executions == 1)
            #expect(fixture.session.isActive == false)
        }

        @Test func nativeEscapeDismissesEmptyAndNonemptyQueries() throws {
            for query in ["", "Alpha"] {
                let fixture = Fixture()
                defer { fixture.close() }
                let editor = try #require(fixture.field.currentEditor() as? NSTextView)
                editor.insertText(query, replacementRange: NSRange(location: 0, length: 0))
                try fixture.send(53, "\u{1B}")
                #expect(fixture.session.isActive == false)
            }
        }

        @Test func deferredFocusPreservesTextAlreadyEntered() async throws {
            let fixture = Fixture()
            defer { fixture.close() }
            let editor = try #require(fixture.field.currentEditor() as? NSTextView)
            editor.insertText("in", replacementRange: NSRange(location: 0, length: 0))
            let focusTask = try #require(fixture.coordinator.focusTask)
            await focusTask.value
            editor.insertText("crement", replacementRange: NSRange(location: NSNotFound, length: 0))
            #expect(fixture.session.query == "increment")
        }

        @Test func nativeEditingAndMarkedTextStayWithAppKit() throws {
            let fixture = Fixture(commandNames: ["cafあ"])
            defer { fixture.close() }
            let editor = try #require(fixture.field.currentEditor() as? NSTextView)
            editor.insertText("café", replacementRange: NSRange(location: 0, length: 0))
            #expect(fixture.session.query == "café")
            try fixture.send(51, "\u{7F}")
            #expect(fixture.session.query == "caf")
            editor.setMarkedText("あ", selectedRange: NSRange(location: 1, length: 0),
                                 replacementRange: NSRange(location: NSNotFound, length: 0))
            #expect(editor.hasMarkedText())
            fixture.session.move(.first)
            #expect(fixture.session.selectedID == .custom(sourceID: "test", commandID: "cafあ"))
            try fixture.send(36, "\r")
            #expect(fixture.session.isActive)
            #expect(fixture.executions == 0)
            editor.unmarkText()
        }

        @Test func deferredFocusAndOwnershipFollowActualSheetWindow() async throws {
            let fixture = Fixture(focusImmediately: false)
            defer { fixture.close() }
            let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 100),
                                 styleMask: [.titled], backing: .buffered, defer: false)
            sheet.isReleasedWhenClosed = false
            defer {
                fixture.window.endSheet(sheet)
                sheet.orderOut(nil)
                sheet.close()
            }
            fixture.field.removeFromSuperview()
            sheet.contentView?.addSubview(fixture.field)
            fixture.window.beginSheet(sheet, completionHandler: nil)
            let focusTask = try #require(fixture.coordinator.focusTask)
            await focusTask.value
            #expect(fixture.field.window === sheet)
            let editor = try #require(fixture.field.currentEditor())
            #expect(sheet.firstResponder === editor)
            let dispatcher = ShortcutEventDispatcher.shared
            let registration = UUID()
            var delivered = 0
            dispatcher.register(id: registration) { _ in
                delivered += 1
                return .ignored
            }
            defer { dispatcher.unregister(id: registration) }
            func deliver(to window: NSWindow) throws {
                let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                                          timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                          characters: "x", charactersIgnoringModifiers: "x",
                                                          isARepeat: false, keyCode: 7))
                _ = dispatcher.handleEvent(event)
            }
            try deliver(to: fixture.window)
            #expect(delivered == 1)
            try deliver(to: sheet)
            #expect(delivered == 1)
            fixture.coordinator.stopKeyboardInput()
            try deliver(to: sheet)
            #expect(delivered == 2)
            fixture.coordinator.focusSearch(fixture.field)
            try deliver(to: sheet)
            #expect(delivered == 2)
            fixture.coordinator.tearDown()
            try deliver(to: sheet)
            #expect(delivered == 3)
        }

        @Test func nativeExactControlNavigationAndModifiedReturn() throws {
            let fixture = Fixture()
            defer { fixture.close() }
            try fixture.send(38, "\n", modifiers: .control)
            #expect(fixture.session.selectedID == .custom(sourceID: "test", commandID: "Beta"))
            try fixture.send(40, "\u{0B}", modifiers: .control)
            #expect(fixture.session.selectedID == .custom(sourceID: "test", commandID: "Alpha"))
            try fixture.send(125, "\u{F701}", modifiers: [.command, .shift])
            #expect(fixture.session.selectedID == .custom(sourceID: "test", commandID: "Alpha"))
            try fixture.send(36, "\r", modifiers: .option)
            #expect(fixture.executions == 0)
            #expect(fixture.session.isActive)
        }

        @Test func oldTeardownDoesNotEndReopenedSession() {
            let fixture = Fixture()
            defer { fixture.close() }
            fixture.session.begin()
            fixture.coordinator.tearDown()
            #expect(fixture.session.isActive)
        }

        @Test func teardownBeforeAttachmentEndsPendingQuery() {
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let scheduler = CommandPresentationSessionTests.Scheduler()
            let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule, onDismiss: {})
            session.begin()
            let coordinator = CommandSearchField.Coordinator(session: session)
            session.updateQuery("pending")
            coordinator.tearDown()
            #expect(scheduler.tickets[0].cancelled)
            #expect(session.isActive == false)
        }
    }
}

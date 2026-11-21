import AppKit
@testable import ShortcutKit
@testable import ShortcutKitCommands
import SwiftUI
import Testing

extension CommandAppKitTests {
    @Suite(.serialized)
    @MainActor
    struct CommandPaletteAppearanceAppKitTests {
        func hostPalette(rootView: some View) -> (NSWindow, NSView) {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 400),
                                  styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let host = NSHostingView(rootView: rootView)
            window.contentView = host
            window.makeKeyAndOrderFront(nil)
            return (window, host)
        }

        func placeholderColor(in field: PaletteSearchField) -> NSColor? {
            field.placeholderAttributedString?
                .attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        }

        @Test func hostedPaletteAppliesAppearanceToSearchField() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let session = CommandPresentationSession(palette: palette, onDismiss: {})
            session.begin()
            defer { session.end(generation: session.generation) }
            let appearance = CommandPaletteAppearance(
                searchFont: CommandPaletteFont(face: .system(weight: .bold), size: 20),
                textColor: .red,
                secondaryTextColor: .orange
            )
            let (window, host) = hostPalette(rootView: CommandPaletteView(session: session)
                .commandPaletteAppearance(appearance))
            defer {
                window.contentView = nil
                window.orderOut(nil)
                window.close()
            }
            try await waitFor { searchField(in: host) != nil }
            let field = try #require(searchField(in: host))
            #expect(field.font == .systemFont(ofSize: 20, weight: .bold))
            #expect(field.textColor == NSColor(.red))
            #expect(placeholderColor(in: field) == NSColor(.orange))
            let placeholderFont = field.placeholderAttributedString?
                .attribute(.font, at: 0, effectiveRange: nil) as? NSFont
            #expect(placeholderFont == .systemFont(ofSize: 20, weight: .bold))
        }

        @Test func hostedPaletteDefaultsMatchBuiltInLook() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let session = CommandPresentationSession(palette: palette, onDismiss: {})
            session.begin()
            defer { session.end(generation: session.generation) }
            let (window, host) = hostPalette(rootView: CommandPaletteView(session: session))
            defer {
                window.contentView = nil
                window.orderOut(nil)
                window.close()
            }
            try await waitFor { searchField(in: host) != nil }
            let field = try #require(searchField(in: host))
            #expect(field.font == .systemFont(ofSize: 16, weight: .regular))
            #expect(placeholderColor(in: field) == .placeholderTextColor)
        }

        @Test func equalStyleDoesNotReapplyStyleToField() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let session = CommandPresentationSession(palette: palette, onDismiss: {})
            session.begin()
            defer { session.end(generation: session.generation) }
            let (window, host) = hostPalette(rootView: CommandPaletteView(session: session))
            defer {
                window.contentView = nil
                window.orderOut(nil)
                window.close()
            }
            try await waitFor { searchField(in: host) != nil }
            let field = try #require(searchField(in: host))
            field.placeholderAttributedString = NSAttributedString(
                string: "Search commands",
                attributes: [.foregroundColor: NSColor.systemPink]
            )
            session.updateQuery("z")
            for _ in 0 ..< 100 where field.stringValue != "z" {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(field.stringValue == "z")
            #expect(placeholderColor(in: field) == .systemPink)
        }

        @Test func markedTextDefersStyleApplicationUntilCompositionEnds() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let panel = CommandPalettePanel(palette: palette)
            defer { panel.hide() }
            panel.show()
            let host = try #require(NSApp.windows.compactMap { $0 as? CommandPalettePanelHost }
                .first { $0.isVisible })
            defer { host.close() }
            try await waitFor { host.searchField?.currentEditor() != nil }
            let field = try #require(host.searchField)
            let editor = try #require(field.currentEditor() as? NSTextView)
            editor.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0),
                                 replacementRange: NSRange(location: NSNotFound, length: 0))
            panel.appearance = CommandPaletteAppearance(searchFont: CommandPaletteFont(size: 22))
            try await Task.sleep(for: .milliseconds(300))
            #expect(field.font?.pointSize == 16)
            editor.unmarkText()
            host.session.updateQuery("x")
            try await waitFor { field.font?.pointSize == 22 }
            #expect(field.font?.pointSize == 22)
        }

        @Test func textColorReachesLiveEditorOnAppearanceChange() async throws {
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            let panel = CommandPalettePanel(
                palette: palette,
                appearance: CommandPaletteAppearance(textColor: .red)
            )
            defer { panel.hide() }
            panel.show()
            let host = try #require(NSApp.windows.compactMap { $0 as? CommandPalettePanelHost }
                .first { $0.isVisible })
            defer { host.close() }
            try await waitFor { host.searchField?.currentEditor() != nil }
            let editor = try #require(host.searchField?.currentEditor() as? NSTextView)
            #expect(editor.textColor == NSColor(.red))
            panel.appearance = CommandPaletteAppearance(textColor: .green)
            try await waitFor { editor.textColor == NSColor(.green) }
            #expect(editor.textColor == NSColor(.green))
            #expect(editor.typingAttributes[.foregroundColor] as? NSColor == NSColor(.green))
        }
    }
}

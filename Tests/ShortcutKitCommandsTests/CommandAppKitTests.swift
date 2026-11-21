import AppKit
@testable import ShortcutKitCommands
import Testing

/// These suites share NSApp's key window and field-editor focus across awaits.
@Suite(.serialized)
struct CommandAppKitTests {}

@MainActor
func searchField(in root: NSView?) -> PaletteSearchField? {
    var pending = root.map { [$0] } ?? []
    while let view = pending.popLast() {
        if let field = view as? PaletteSearchField {
            return field
        }
        pending.append(contentsOf: view.subviews)
    }
    return nil
}

@MainActor
func waitFor(_ condition: @MainActor () -> Bool) async throws {
    for _ in 0 ..< 100 {
        if condition() {
            return
        }
        try await Task.sleep(for: .milliseconds(20))
    }
    #expect(condition())
}

import Foundation
import Testing

struct CommandsLocalizationCoverageTests {
    @Test func catalogueExactlyMatchesCallSites() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let sources = root.appendingPathComponent("Sources/ShortcutKitCommands")
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        let callPattern = try NSRegularExpression(pattern: #"commandString\("([^"]+)"\)"#)
        var calls: Set<String> = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in callPattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let range = try #require(Range(match.range(at: 1), in: text))
                calls.insert(String(text[range]))
            }
        }
        let catalogue = try String(contentsOf: sources.appendingPathComponent("Resources/en.lproj/Localizable.strings"),
                                   encoding: .utf8)
        let entries = try #require(catalogue.propertyList() as? [String: String])
        #expect(calls == ["Search commands", "No commands found", "Command palette", "%lld commands found"])
        #expect(Set(entries.keys) == calls)
    }
}

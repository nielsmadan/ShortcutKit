import ShortcutKit
import ShortcutKitCommands

@MainActor
final class TipsCommandProvider: CommandProvider {
    var revision = 1
    var showTip: @MainActor @Sendable (String) -> Void = { _ in }

    func commands(query: String) -> [Command] {
        let topic = query.isEmpty ? "palette" : query
        let message = "Tip about \(topic), revision \(revision)"
        return [Command(
            id: .custom(sourceID: "example.tips", commandID: "current-topic"),
            displayName: "Tip: \(topic)",
            subtitle: "Provider revision \(revision) — uses the current search query",
            keywords: ["help", "tip", query],
            execute: { [showTip] in showTip(message) }
        )]
    }
}

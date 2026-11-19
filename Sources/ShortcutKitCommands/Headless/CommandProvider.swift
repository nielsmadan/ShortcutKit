import ShortcutKit

@MainActor
public protocol CommandProvider: Sendable {
    func commands(query: String) -> [Command]
}

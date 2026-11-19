import ShortcutField

public struct Command: Sendable, Identifiable {
    public enum ID: Sendable, Hashable {
        case action(ActionRef)
        case custom(sourceID: String, commandID: String)
    }

    public let id: ID
    public let displayName: String
    public let subtitle: String?
    public let keywords: [String]
    public let shortcut: Shortcut?
    public let execute: @MainActor @Sendable () -> Void

    public init(
        id: ID, displayName: String, subtitle: String? = nil,
        keywords: [String] = [], shortcut: Shortcut? = nil,
        execute: @escaping @MainActor @Sendable () -> Void
    ) {
        self.id = id
        self.displayName = displayName
        self.subtitle = subtitle
        self.keywords = keywords
        self.shortcut = shortcut
        self.execute = execute
    }
}

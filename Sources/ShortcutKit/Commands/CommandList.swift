public struct CommandList: Sendable {
    public struct Item: Sendable {
        public let command: Command
        public let score: Int
    }

    public let items: [Item]

    public init(commands: [Command] = []) {
        items = commands.map { Item(command: $0, score: 0) }
    }

    init(items: [Item]) {
        self.items = items
    }

    public func filter(query: String) -> CommandList {
        CommandFilter.filter(self, query: query)
    }
}

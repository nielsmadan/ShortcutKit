import Foundation

enum CommandFilter {
    static func filter(_ list: CommandList, query: String) -> CommandList {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return list }
        let matches = list.items.enumerated().compactMap { index, item -> (Int, CommandList.Item)? in
            let command = item.command
            let fields = [command.displayName] + [command.subtitle].compactMap(\.self) + command.keywords
            guard let score = fields.compactMap({ FuzzyFilter.match(query: trimmed, in: $0)?.score }).max()
            else { return nil }
            return (index, CommandList.Item(command: command, score: score))
        }
        let sorted = matches.sorted {
            $0.1.score == $1.1.score ? $0.0 < $1.0 : $0.1.score > $1.1.score
        }
        return CommandList(items: sorted.map(\.1))
    }
}

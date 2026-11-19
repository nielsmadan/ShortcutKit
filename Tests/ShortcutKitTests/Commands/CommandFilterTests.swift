@testable import ShortcutKit
import Testing

struct CommandFilterTests {
    private func command(_ id: String, name: String, subtitle: String? = nil, keywords: [String] = []) -> Command {
        Command(id: .custom(sourceID: "test", commandID: id), displayName: name,
                subtitle: subtitle, keywords: keywords) {}
    }

    @Test func searchesEveryFieldAndUsesMaximumScore() throws {
        let commands = [
            command("name", name: "Save"),
            command("subtitle", name: "Other", subtitle: "Save"),
            command("keyword", name: "Other", keywords: ["Save"]),
            command("best", name: "Some alternate verbose entry", subtitle: "Save", keywords: ["Save"]),
        ]
        let result = CommandList(commands: commands).filter(query: "save")
        #expect(result.items.map(\.command.id) == commands.map(\.id))
        #expect(try result.items.map(\.score) == Array(
            repeating: #require(FuzzyFilter.match(query: "save", in: "Save")?.score),
            count: 4
        ))
        #expect(CommandList(commands: commands).filter(query: "missing").items.isEmpty)
    }

    @Test func stableTiesAndDescendingScores() {
        let commands = [
            command("z", name: "Zebra", keywords: ["save"]),
            command("weak", name: "Please save"),
            command("a", name: "Apple", keywords: ["save"]),
        ]
        let result = CommandList(commands: commands).filter(query: " \nsave\t")
        #expect(result.items.map(\.command.id) == [commands[0].id, commands[2].id, commands[1].id])
        #expect(result.items[0].score > result.items[2].score)
        #expect(CommandList(commands: commands).filter(query: " \n").items.map(\.command.id) == commands.map(\.id))
        #expect(result.filter(query: "").items.map(\.score) == result.items.map(\.score))
        #expect(result.filter(query: "").items.map(\.command.id) == result.items.map(\.command.id))
    }

    @Test func filteringUsesOnlyCurrentItemsAndHandlesUnicode() {
        let commands = [command("one", name: "Öffnen"), command("two", name: "東京")]
        let source = CommandList(commands: commands)
        #expect(source.filter(query: "ÖF").items.map(\.command.id) == [commands[0].id])
        #expect(source.filter(query: "東京").items.map(\.command.id) == [commands[1].id])
        #expect(source.filter(query: "ÖF").filter(query: "東京").items.isEmpty)
        #expect(source.items.map(\.command.id) == commands.map(\.id))
    }
}

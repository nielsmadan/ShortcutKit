import ShortcutKit
import SwiftUI

struct CommandResultList: View {
    @ObservedObject var session: CommandPresentationSession

    struct ScrollTarget: Equatable {
        let selectedID: Command.ID?
        let orderedIDs: [Command.ID]
    }

    var scrollTarget: ScrollTarget {
        ScrollTarget(selectedID: session.selectedID, orderedIDs: session.list.items.map(\.command.id))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(session.list.items, id: \.command.id) { item in
                        CommandRowView(command: item.command, isSelected: item.command.id == session.selectedID) {
                            session.execute(id: item.command.id)
                        }
                        .id(item.command.id)
                    }
                }
                .padding(8)
            }
            .task(id: scrollTarget) {
                await Task.yield()
                guard !Task.isCancelled, let selection = session.selectedID else { return }
                proxy.scrollTo(selection)
            }
        }
    }
}

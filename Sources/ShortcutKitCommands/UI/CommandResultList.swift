import AppKit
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
                .background(CommandScrollStyle())
            }
            // AppKit supplies the overlay while SwiftUI lays out the full viewport.
            .scrollIndicators(.never, axes: .vertical)
            .task(id: scrollTarget) {
                await Task.yield()
                guard !Task.isCancelled, let selection = session.selectedID else { return }
                proxy.scrollTo(selection)
            }
        }
    }
}

@MainActor
struct CommandScrollStyle: NSViewRepresentable {
    func makeNSView(context _: Context) -> ScrollStyleView {
        ScrollStyleView()
    }

    func updateNSView(_ view: ScrollStyleView, context _: Context) {
        view.scheduleStyle()
    }

    final class ScrollStyleView: NSView {
        private var styleTask: Task<Void, Never>?
        private weak var observedScrollView: NSScrollView?
        private var styleObservation: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleStyle()
        }

        override func viewDidMoveToSuperview() {
            super.viewDidMoveToSuperview()
            scheduleStyle()
        }

        func scheduleStyle() {
            styleTask?.cancel()
            guard window != nil else {
                styleObservation = nil
                observedScrollView = nil
                return
            }
            styleTask = Task { @MainActor [weak self] in
                await Task.yield()
                guard !Task.isCancelled, let self, let scrollView = enclosingScrollView else { return }
                if observedScrollView !== scrollView {
                    observedScrollView = scrollView
                    // SwiftUI can reset the scroller style during presentation.
                    styleObservation = scrollView.observe(\.scrollerStyle) { [weak self] _, _ in
                        Task { @MainActor [weak self] in self?.scheduleStyle() }
                    }
                }
                if scrollView.scrollerStyle != .overlay {
                    scrollView.scrollerStyle = .overlay
                }
                if !scrollView.hasVerticalScroller {
                    scrollView.hasVerticalScroller = true
                }
                scrollView.verticalScroller?.controlSize = .small
                scrollView.reflectScrolledClipView(scrollView.contentView)
            }
        }

        override func hitTest(_: NSPoint) -> NSView? {
            nil
        }
    }
}

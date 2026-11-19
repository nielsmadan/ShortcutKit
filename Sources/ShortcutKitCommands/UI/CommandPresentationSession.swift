import Combine
import Foundation
import ShortcutKit

@MainActor
final class CommandPresentationSession: ObservableObject {
    typealias Schedule = @MainActor (Duration, @escaping @MainActor () -> Void) -> AnyCancellable

    @Published private(set) var query = ""
    @Published private(set) var list = CommandList()
    @Published private(set) var selectedID: Command.ID?
    @Published private(set) var isExecuting = false
    private(set) var generation = UUID()
    private(set) var isActive = false

    private let palette: CommandPalette
    private let onDismiss: @MainActor () -> Void
    private let schedule: Schedule
    private var observation: AnyCancellable?
    private var pendingWork: AnyCancellable?
    private var queryRevision = UUID()
    private var queryNeedsRefresh = false

    convenience init(palette: CommandPalette, onDismiss: @escaping @MainActor () -> Void) {
        self.init(palette: palette, schedule: { delay, action in
            let task = Task { @MainActor in
                do {
                    try await Task.sleep(for: delay)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                action()
            }
            return AnyCancellable { task.cancel() }
        }, onDismiss: onDismiss)
    }

    init(palette: CommandPalette, schedule: @escaping Schedule, onDismiss: @escaping @MainActor () -> Void) {
        self.palette = palette
        self.schedule = schedule
        self.onDismiss = onDismiss
    }

    func begin() {
        end()
        generation = UUID()
        let opening = generation
        isActive = true
        isExecuting = false
        query = ""
        selectedID = nil
        observation = palette.observeChanges { [weak self] in
            guard let self, isActive, generation == opening else { return }
            refresh(resetSelection: queryNeedsRefresh)
        }
        refresh(resetSelection: true)
    }

    func end() {
        end(generation: generation)
    }

    func end(generation opening: UUID) {
        guard generation == opening else { return }
        isActive = false
        observation?.cancel()
        observation = nil
        cancelPendingQuery()
    }

    func dismiss() {
        dismiss(generation: generation)
    }

    func dismiss(generation opening: UUID) {
        guard isActive, generation == opening else { return }
        end(generation: opening)
        guard generation == opening else { return }
        onDismiss()
    }

    func updateQuery(_ query: String) {
        guard isActive, !isExecuting, self.query != query else { return }
        cancelPendingQuery()
        self.query = query
        queryNeedsRefresh = true
        let opening = generation
        let revision = queryRevision
        pendingWork = schedule(.milliseconds(50)) { [weak self] in
            guard let self, isActive, generation == opening,
                  queryRevision == revision else { return }
            refresh(resetSelection: true)
        }
    }

    func select(_ id: Command.ID) {
        guard isActive, !isExecuting, list.items.contains(where: { $0.command.id == id }) else { return }
        selectedID = id
    }

    func move(_ direction: CommandNavigation) {
        guard isActive, !isExecuting else { return }
        if queryNeedsRefresh {
            refresh(resetSelection: true)
        }
        selectedID = direction.selection(in: list.items.map(\.command.id), selectedID: selectedID)
    }

    func executeSelected() {
        guard isActive, !isExecuting else { return }
        refresh(resetSelection: queryNeedsRefresh)
        guard let selectedID else { return }
        executeCurrent(id: selectedID)
    }

    func execute(id: Command.ID) {
        guard isActive, !isExecuting else { return }
        refresh(resetSelection: queryNeedsRefresh)
        executeCurrent(id: id)
    }

    private func executeCurrent(id: Command.ID) {
        guard let command = list.items.first(where: { $0.command.id == id })?.command else { return }
        let opening = generation
        isExecuting = true
        command.execute()
        dismiss(generation: opening)
    }

    private func refresh(resetSelection: Bool) {
        cancelPendingQuery()
        list = palette.commandList(query: query)
        if resetSelection || !list.items.contains(where: { $0.command.id == selectedID }) {
            selectedID = list.items.first?.command.id
        }
    }

    private func cancelPendingQuery() {
        queryRevision = UUID()
        queryNeedsRefresh = false
        pendingWork?.cancel()
        pendingWork = nil
    }
}

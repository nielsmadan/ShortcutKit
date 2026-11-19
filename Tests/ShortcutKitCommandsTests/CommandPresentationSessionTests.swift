import AppKit
import Combine
import Foundation
@testable import ShortcutKit
@testable import ShortcutKitCommands
import Testing

@MainActor
struct CommandPresentationSessionTests {
    @MainActor
    final class Scheduler {
        final class Ticket {
            var cancelled = false
        }

        var actions: [@MainActor () -> Void] = []
        var tickets: [Ticket] = []
        var delays: [Duration] = []

        func schedule(_ delay: Duration, action: @escaping @MainActor () -> Void) -> AnyCancellable {
            let ticket = Ticket()
            tickets.append(ticket)
            actions.append(action)
            delays.append(delay)
            return AnyCancellable { ticket.cancelled = true }
        }
    }

    final class Provider: CommandProvider {
        var values: [Command] = []
        var calls = 0
        func commands(query _: String) -> [Command] {
            calls += 1
            return values
        }
    }

    func command(_ name: String, execute: @escaping @MainActor @Sendable () -> Void = {}) -> Command {
        Command(id: .custom(sourceID: "test", commandID: name), displayName: name, execute: execute)
    }

    func fixture(_ commands: [Command]) -> (CommandPalette, Provider, Scheduler) {
        let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
        let provider = Provider()
        provider.values = commands
        palette.addCommandProvider(sourceID: "test", provider)
        return (palette, provider, Scheduler())
    }

    @Test func navigationWrapsAndHandlesMissingSelection() {
        let ids = [command("Alpha").id, command("Beta").id, command("Gamma").id]
        #expect(CommandNavigation.previous.selection(in: ids, selectedID: ids[0]) == ids[2])
        #expect(CommandNavigation.next.selection(in: ids, selectedID: ids[2]) == ids[0])
        #expect(CommandNavigation.first.selection(in: ids, selectedID: ids[2]) == ids[0])
        #expect(CommandNavigation.last.selection(in: ids, selectedID: ids[0]) == ids[2])
        #expect(CommandNavigation.next.selection(in: ids, selectedID: command("gone").id) == ids[0])
        #expect(CommandNavigation.previous.selection(in: ids, selectedID: nil) == ids[2])
        for direction in [CommandNavigation.previous, .next, .first, .last] {
            #expect(direction.selection(in: [], selectedID: ids[0]) == nil)
            #expect(direction.selection(in: [ids[0]], selectedID: ids[0]) == ids[0])
        }
    }

    @Test func typingDebouncesAndRefreshPreservesIdentityButQueryResets() {
        let alpha = command("Alpha")
        let beta = command("Beta")
        let (palette, provider, scheduler) = fixture([alpha, beta])
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {}
        session.begin()
        session.move(.last)
        provider.values = [alpha, Command(id: beta.id, displayName: "Beta new") {}]
        palette.invalidateCommands()
        #expect(session.selectedID == beta.id)
        #expect(session.list.items.last?.command.displayName == "Beta new")
        session.updateQuery("Al")
        session.updateQuery("a")
        #expect(scheduler.tickets[0].cancelled)
        #expect(provider.calls == 2)
        scheduler.actions[0]()
        #expect(provider.calls == 2)
        scheduler.actions[1]()
        #expect(provider.calls == 3)
        #expect(scheduler.delays == [.milliseconds(50), .milliseconds(50)])
        #expect(session.selectedID == alpha.id)
        provider.values = [beta]
        palette.invalidateCommands()
        #expect(session.selectedID == beta.id)
        provider.values = []
        palette.invalidateCommands()
        #expect(session.selectedID == nil)
    }

    @Test func resultScrollTargetChangesWhenRefreshMovesSelectedRow() {
        let selected = command("Zulu")
        let (palette, provider, scheduler) = fixture([selected])
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {}
        session.begin()
        let view = CommandResultList(session: session)
        let original = view.scrollTarget
        provider.values = (0 ..< 50).map { command("Alpha \($0)") } + [selected]
        palette.invalidateCommands()
        let refreshed = view.scrollTarget
        #expect(refreshed.selectedID == selected.id)
        #expect(refreshed.orderedIDs.last == selected.id)
        #expect(refreshed.orderedIDs.count == 51)
        #expect(refreshed != original)
    }

    @Test func enterFlushesCurrentQueryAndUsesFreshClosure() {
        var events: [String] = []
        let alpha = command("Alpha") { events.append("old") }
        let beta = command("Beta") { events.append("beta") }
        let (palette, provider, scheduler) = fixture([alpha, beta])
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {
            events.append("dismiss")
        }
        session.begin()
        session.updateQuery("Beta")
        provider.values = [alpha, Command(id: beta.id, displayName: "Beta") { events.append("fresh") }]
        session.executeSelected()
        session.executeSelected()
        session.execute(id: beta.id)
        scheduler.actions[0]()
        #expect(events == ["fresh", "dismiss"])
        #expect(session.list.items.map(\.command.id) == [beta.id])
        #expect(scheduler.tickets[0].cancelled)
        #expect(provider.calls == 2)
    }

    @Test func clickRejectsRemovedRowAndQueryMismatch() {
        var calls = 0
        let alpha = command("Alpha") { calls += 1 }
        let beta = command("Beta") { calls += 1 }
        let (palette, provider, scheduler) = fixture([alpha, beta])
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) { calls += 100 }
        session.begin()
        provider.values = [beta]
        session.execute(id: alpha.id)
        #expect(calls == 0)
        #expect(session.isActive)
        provider.values = [alpha, beta]
        session.updateQuery("Alpha")
        session.execute(id: beta.id)
        #expect(calls == 0)
        session.execute(id: alpha.id)
        #expect(calls == 101)
    }

    @Test func refreshDuringTypingUsesNewQueryAndCancelsPendingWork() {
        let alpha = command("Alpha")
        let beta = command("Beta")
        let (palette, provider, scheduler) = fixture([alpha, beta])
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {}
        session.begin()
        session.updateQuery("Beta")
        palette.invalidateCommands()
        #expect(session.selectedID == beta.id)
        #expect(scheduler.tickets[0].cancelled)
        scheduler.actions[0]()
        #expect(provider.calls == 2)
    }

    @Test func reopenRejectsOldWorkAndGenerationCleanup() {
        let (palette, provider, scheduler) = fixture([command("Alpha"), command("Beta")])
        var dismissals = 0
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) { dismissals += 1 }
        session.begin()
        let old = session.generation
        session.updateQuery("Beta")
        session.end()
        palette.invalidateCommands()
        #expect(provider.calls == 1)
        session.begin()
        session.updateQuery("Alpha")
        session.end(generation: old)
        session.dismiss(generation: old)
        scheduler.actions[0]()
        #expect(provider.calls == 2)
        #expect(session.isActive)
        #expect(session.query == "Alpha")
        scheduler.actions[1]()
        #expect(session.list.items.map(\.command.displayName) == ["Alpha"])
        #expect(dismissals == 0)
        session.dismiss()
        session.dismiss()
        #expect(dismissals == 1)
    }

    @Test func synchronousReopenSurvivesOldExecutionAndRepeatedEntry() {
        let (palette, provider, scheduler) = fixture([])
        var events: [String] = []
        let session = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {
            events.append("dismiss")
        }
        provider.values = [command("Open") { [weak session] in
            guard let session else { return }
            events.append("execute")
            #expect(session.isExecuting)
            session.executeSelected()
            session.execute(id: command("Open").id)
            session.end()
            session.begin()
            session.updateQuery("Open")
        }]
        session.begin()
        let old = session.generation
        session.executeSelected()
        #expect(events == ["execute"])
        #expect(session.generation != old)
        #expect(session.isActive)
        #expect(!session.isExecuting)
        #expect(!scheduler.tickets[0].cancelled)
        scheduler.actions[0]()
        #expect(session.selectedID == command("Open").id)
        let calls = provider.calls
        palette.invalidateCommands()
        #expect(provider.calls == calls + 1)
    }

    @Test func sessionsObserveAndEndIndependentlyAndRelease() {
        let (palette, provider, scheduler) = fixture([command("Alpha")])
        var first: CommandPresentationSession? = CommandPresentationSession(
            palette: palette, schedule: scheduler.schedule, onDismiss: {}
        )
        weak let weakFirst = first
        let second = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {}
        first?.begin()
        second.begin()
        first?.updateQuery("Alpha")
        first = nil
        #expect(weakFirst == nil)
        #expect(scheduler.tickets[0].cancelled)
        palette.invalidateCommands()
        scheduler.actions[0]()
        #expect(provider.calls == 3)
        #expect(second.isActive)
    }

    @Test func executionCanOpenSeparatePresentationBeforeOriginalDismisses() {
        let (palette, provider, scheduler) = fixture([])
        var events: [String] = []
        let second = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {
            events.append("second dismissed")
        }
        let first = CommandPresentationSession(palette: palette, schedule: scheduler.schedule) {
            events.append("first dismissed")
        }
        provider.values = [command("Open") {
            events.append("execute")
            second.begin()
            second.updateQuery("Open")
        }]
        first.begin()
        first.executeSelected()
        #expect(events == ["execute", "first dismissed"])
        #expect(!first.isActive)
        #expect(second.isActive)
        #expect(!scheduler.tickets[0].cancelled)
        scheduler.actions[0]()
        #expect(second.selectedID == command("Open").id)
        let calls = provider.calls
        palette.invalidateCommands()
        #expect(provider.calls == calls + 1)
    }

    enum Action: String, ShortcutAction {
        case save
        var definition: ShortcutActionDefinition {
            .init("Save", kind: .discrete)
        }
    }

    @Test func registryDispatchPrecedesDismissalAndRemovalRejectsStaleAction() {
        let context = ShortcutContext<Action>("editor")
        let registry = ShortcutRegistry(contexts: [context])
        let activation = UUID()
        var events: [String] = []
        context.__setActiveHandler({ _, _ in events.append("execute") }, for: activation)
        registry.activateContext(id: "editor", activationID: activation)
        let palette = CommandPalette(registry: registry)
        let session = CommandPresentationSession(palette: palette) {
            events.append("dismiss")
            registry.deactivateContext(activationID: activation)
        }
        session.begin()
        session.executeSelected()
        #expect(events == ["execute", "dismiss"])
        context.__setActiveHandler({ _, _ in events.append("stale") }, for: activation)
        registry.activateContext(id: "editor", activationID: activation)
        session.begin()
        registry.deactivateContext(activationID: activation)
        session.execute(id: .action(ActionRef(contextID: "editor", actionID: "save")))
        #expect(events == ["execute", "dismiss"])
        #expect(session.isActive)
    }
}

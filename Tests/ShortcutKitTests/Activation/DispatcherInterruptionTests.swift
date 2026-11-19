import AppKit
import Carbon.HIToolbox
@testable import ShortcutField
@testable import ShortcutKit
import Testing

private enum InterruptedAction: String, ShortcutAction {
    case sequence, scroll
    var definition: ShortcutActionDefinition {
        switch self {
        case .sequence: .init("Sequence", "cmd+k cmd+o")
        case .scroll: .init("Scroll", .continuous(ContinuousShortcut(
                kind: .scroll(direction: .up), modifiers: [], sensitivity: 0
            )))
        }
    }
}

@MainActor
@Suite(.serialized)
struct DispatcherInterruptionTests {
    private func window() -> NSWindow {
        NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: 200, height: 100),
                 styleMask: [.titled], backing: .buffered, defer: false)
    }

    private func key(_ code: Int, in window: NSWindow) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                         timestamp: 0, windowNumber: window.windowNumber, context: nil,
                         characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(code))!
    }

    private func scroll(_ phase: CGScrollPhase) -> NSEvent {
        let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                            wheel1: 10, wheel2: 0, wheel3: 0)!
        event.flags = []
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase.rawValue))
        return NSEvent(cgEvent: event)!
    }

    @Test("dispatcher ownership cancels registry prefixes and queued continuous delivery")
    func registryCancellation() throws {
        let context = ShortcutContext<InterruptedAction>("interruption")
        let defaults = try #require(UserDefaults(suiteName: "InterruptionTests.\(UUID())"))
        let registry = ShortcutRegistry(contexts: [context], store: UserDefaultsStore(defaults: defaults))
        let activation = UUID()
        var actions: [InterruptedAction] = []
        context.__setActiveHandler({ action, _ in actions.append(action) }, for: activation)
        context.__activate(activationID: activation)
        defer { context.__deactivate(activationID: activation) }
        let dispatcher = ShortcutEventDispatcher.shared
        let host = window()
        let other = window()
        _ = dispatcher.handleEvent(key(kVK_ANSI_K, in: host))
        let token = dispatcher.acquireKeyboardOwnership(for: host)
        #expect(dispatcher.handleEvent(key(kVK_ANSI_O, in: host)) != nil)
        token.release()
        #expect(dispatcher.handleEvent(key(kVK_ANSI_O, in: host)) != nil)
        #expect(actions.isEmpty)
        #expect(dispatcher.handleEvent(scroll(.began)) == nil)
        let next = dispatcher.acquireKeyboardOwnership(for: host)
        registry.coalescer.__flush()
        #expect(actions.isEmpty)
        next.release()
        #expect(dispatcher.handleEvent(scroll(.changed)) == nil)
        registry.coalescer.__flush()
        #expect(actions.isEmpty)
        #expect(dispatcher.handleEvent(scroll(.began)) == nil)
        registry.coalescer.__flush()
        #expect(actions == [.scroll])
        let owned = dispatcher.acquireKeyboardOwnership(for: host)
        defer { owned.release() }
        _ = dispatcher.handleEvent(key(kVK_ANSI_K, in: other))
        #expect(dispatcher.handleEvent(key(kVK_ANSI_O, in: other)) == nil)
        registry.dispatch(contextID: context.id, actionID: InterruptedAction.sequence.rawValue)
        #expect(actions == [.scroll, .sequence, .sequence])
    }

    @Test("reentrant router interruption preserves an outer claimed gesture", arguments: [false, true])
    func preservesGestureTail(continuous: Bool) throws {
        let dispatcher = ShortcutEventDispatcher()
        let router = RegistryEventRouter(dispatcher: dispatcher)
        let context = ShortcutContext<InterruptedAction>("tail")
        let outer = ContextMatcher(context: context, activationID: UUID())
        let host = window()
        var token: ShortcutKeyboardOwnership?
        router.push(outer)
        #expect(dispatcher.handleEvent(scroll(.began)) == nil)
        let inner = FakeContextMatcher("opener") { _ in
            token = dispatcher.acquireKeyboardOwnership(for: host)
            return continuous ? .continuousFired(magnitude: 1) : .fired
        }
        let outerID = try #require(outer.activationID)
        let innerID = try #require(inner.activationID)
        router.push(inner)
        defer {
            token?.release()
            router.remove(activationID: outerID)
            router.remove(activationID: innerID)
        }
        #expect(dispatcher.handleEvent(scroll(.changed)) == nil)
        router.remove(activationID: innerID)
        token?.release()
        #expect(outer.handle(scroll(.changed)).result == .advanced(consumeEvent: true))
        #expect(outer.handle(scroll(.began)).result == .continuousFired(magnitude: 10))
    }
}

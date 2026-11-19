import AppKit
@testable import ShortcutKitGlobal
import Testing

@Suite(.serialized)
@MainActor
struct RunLoopLocalEventMonitorTests {
    private func event(_ key: UInt16) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: 0, context: nil, characters: "a", charactersIgnoringModifiers: "a",
            isARepeat: false, keyCode: key
        ))
    }

    @Test func unhandledEventsAreRestoredInOrderAfterEachEventIsHandledOnce() throws {
        let events = try [event(0), event(1), event(2)]
        var queue = events
        var handled: [UInt16] = []
        var reads = 0
        let monitor = RunLoopLocalEventMonitor(matching: .keyDown, mode: .eventTracking) { event in
            handled.append(event.keyCode)
            return event.keyCode == 1 ? nil : event
        }

        monitor.drain(nextEvent: {
            reads += 1
            guard reads <= 4, !queue.isEmpty else { return nil }
            return queue.removeFirst()
        }, repost: { queue.insert($0, at: 0) })

        #expect(handled == [0, 1, 2])
        #expect(queue.map(\.keyCode) == [0, 2])
    }

    @Test func nestedDrainLeavesEventsForTheOuterPass() throws {
        var queue = try [event(0), event(1)]
        var handled: [UInt16] = []
        let monitor = RunLoopLocalEventMonitor(matching: .keyDown, mode: .eventTracking) { event in
            handled.append(event.keyCode)
            return event
        }
        var nestedReads = 0
        monitor.drain(nextEvent: {
            monitor.drain(nextEvent: {
                nestedReads += 1
                return nil
            }, repost: { _ in })
            return queue.isEmpty ? nil : queue.removeFirst()
        }, repost: { queue.insert($0, at: 0) })

        #expect(handled == [0, 1])
        #expect(queue.map(\.keyCode) == [0, 1])
        #expect(nestedReads == 0)
    }
}

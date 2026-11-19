import AppKit
@testable import ShortcutKitCommands
import Testing

struct CommandKeyboardNavTests {
    @Test func physicalKeysMapExactly() {
        let cases: [(UInt16, NSEvent.ModifierFlags, CommandKeyboardAction)] = [
            (126, [], .navigate(.previous)), (125, [], .navigate(.next)),
            (40, .control, .navigate(.previous)), (38, .control, .navigate(.next)),
            (126, .command, .navigate(.first)), (125, .command, .navigate(.last)),
            (36, [], .execute), (76, [], .execute), (53, [], .dismiss),
        ]
        for (key, modifiers, expected) in cases {
            #expect(CommandKeyboardAction.decode(keyCode: key, modifiers: modifiers,
                                                 hasMarkedText: false) == expected)
            #expect(CommandKeyboardAction.decode(keyCode: key, modifiers: modifiers,
                                                 hasMarkedText: true) == nil)
            for extra in [NSEvent.ModifierFlags.shift, .option, .command, .control] where !modifiers.contains(extra) {
                let combined = modifiers.union(extra)
                if key == 126 || key == 125, combined == .command {
                    continue
                }
                #expect(CommandKeyboardAction.decode(keyCode: key, modifiers: combined,
                                                     hasMarkedText: false) == nil)
            }
        }
    }

    @Test func nativeEditingAndTabStayUnhandled() {
        for key: UInt16 in [48, 0, 51, 123, 124, 115, 119] {
            for modifiers: NSEvent.ModifierFlags in [[], .shift, .command, .option, .control] {
                #expect(CommandKeyboardAction.decode(keyCode: key, modifiers: modifiers, hasMarkedText: false) == nil)
            }
        }
        #expect(CommandKeyboardAction.decode(keyCode: 125, modifiers: [.function, .numericPad, .capsLock],
                                             hasMarkedText: false) == .navigate(.next))
        #expect(CommandKeyboardAction.decode(keyCode: 36, modifiers: .help, hasMarkedText: false) == nil)
        #expect(CommandKeyboardAction.decode(keyCode: 36, modifiers: [],
                                             hasMarkedText: false, isRepeat: true) == .consume)
        #expect(CommandKeyboardAction.decode(keyCode: 53, modifiers: [],
                                             hasMarkedText: false, isRepeat: true) == .consume)
    }

    @Test func eventDecoderUsesPhysicalKeyNotCharacters() throws {
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .control,
                                                  timestamp: 0, windowNumber: 0, context: nil, characters: "x",
                                                  charactersIgnoringModifiers: "x", isARepeat: false, keyCode: 38))
        #expect(CommandKeyboardAction.decode(event: event, hasMarkedText: false) == .navigate(.next))
        #expect(CommandKeyboardAction.decode(event: event, hasMarkedText: true) == nil)
        let release = try #require(NSEvent.keyEvent(with: .keyUp, location: .zero, modifierFlags: [],
                                                    timestamp: 0, windowNumber: 0, context: nil, characters: "\r",
                                                    charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
        #expect(CommandKeyboardAction.decode(event: release, hasMarkedText: false) == nil)
    }
}

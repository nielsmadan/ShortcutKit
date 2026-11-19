import AppKit
import ShortcutKit

enum CommandNavigation: Equatable {
    case previous, next, first, last

    func selection(in ids: [Command.ID], selectedID: Command.ID?) -> Command.ID? {
        guard !ids.isEmpty else { return nil }
        let index = selectedID.flatMap { ids.firstIndex(of: $0) }
        switch self {
        case .first: return ids.first
        case .last: return ids.last
        case .next: return ids[index.map { ($0 + 1) % ids.count } ?? 0]
        case .previous: return ids[index.map { ($0 + ids.count - 1) % ids.count } ?? (ids.count - 1)]
        }
    }
}

enum CommandKeyboardAction: Equatable {
    case navigate(CommandNavigation)
    case execute
    case dismiss
    case consume

    static func decode(event: NSEvent, hasMarkedText: Bool) -> Self? {
        guard event.type == .keyDown else { return nil }
        return decode(keyCode: event.keyCode, modifiers: event.modifierFlags,
                      hasMarkedText: hasMarkedText, isRepeat: event.isARepeat)
    }

    static func decode(keyCode: UInt16, modifiers: NSEvent.ModifierFlags,
                       hasMarkedText: Bool, isRepeat: Bool = false) -> Self?
    {
        guard !hasMarkedText else { return nil }
        let modifiers = modifiers.intersection(.deviceIndependentFlagsMask)
            .subtracting([.capsLock, .numericPad, .function])
        switch (keyCode, modifiers) {
        case (126, []), (40, .control): return .navigate(.previous)
        case (125, []), (38, .control): return .navigate(.next)
        case (126, .command): return .navigate(.first)
        case (125, .command): return .navigate(.last)
        case (36, []), (76, []): return isRepeat ? .consume : .execute
        case (53, []): return isRepeat ? .consume : .dismiss
        default: return nil
        }
    }
}

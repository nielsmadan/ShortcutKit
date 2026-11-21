import AppKit
import ShortcutField
import SwiftUI

struct CommandSearchFieldStyle: Equatable {
    let font: NSFont
    let textColor: Color?
    let placeholderColor: Color?
}

@MainActor
struct CommandSearchField: NSViewRepresentable {
    @ObservedObject var session: CommandPresentationSession
    var style: CommandSearchFieldStyle
    var focusChanged: (Bool) -> Void = { _ in }

    func makeCoordinator() -> Coordinator {
        Coordinator(session: session, focusChanged: focusChanged)
    }

    func makeNSView(context: Context) -> PaletteSearchField {
        let field = PaletteSearchField()
        field.installEditor()
        field.placeholderString = commandString("Search commands")
        field.setAccessibilityLabel(commandString("Search commands"))
        field.sendsSearchStringImmediately = true
        field.sendsWholeSearchString = false
        field.delegate = context.coordinator
        field.commandHandler = { [weak coordinator = context.coordinator] event, marked in
            coordinator?.handle(event: event, hasMarkedText: marked) ?? false
        }
        field.attachmentChanged = { [weak coordinator = context.coordinator] field in
            coordinator?.attach(field)
        }
        field.stopInput = { [weak coordinator = context.coordinator] in
            coordinator?.stopKeyboardInput()
        }
        field.focusInput = { [weak coordinator = context.coordinator] field in
            coordinator?.focusSearch(field)
        }
        applyStyle(to: field)
        context.coordinator.appliedStyle = style
        return field
    }

    func updateNSView(_ field: PaletteSearchField, context: Context) {
        context.coordinator.focusChanged = focusChanged
        context.coordinator.update(session: session, field: field)
        let hasMarkedText = (field.currentEditor() as? NSTextView)?.hasMarkedText() ?? false
        if style != context.coordinator.appliedStyle, !hasMarkedText {
            applyStyle(to: field)
            context.coordinator.appliedStyle = style
        }
        if field.stringValue != session.query, !hasMarkedText {
            field.stringValue = session.query
        }
    }

    private func applyStyle(to field: PaletteSearchField) {
        field.font = style.font
        let color = style.textColor.map(NSColor.init) ?? .controlTextColor
        field.textColor = color
        if let editor = field.currentEditor() as? NSTextView {
            editor.font = style.font
            editor.textColor = color
            editor.typingAttributes[.foregroundColor] = color
        }
        field.placeholderAttributedString = NSAttributedString(
            string: commandString("Search commands"),
            attributes: [.font: style.font,
                         .foregroundColor: style.placeholderColor.map(NSColor.init) ?? .placeholderTextColor]
        )
    }

    static func dismantleNSView(_ field: PaletteSearchField, coordinator: Coordinator) {
        field.attachmentChanged = nil
        field.stopInput = nil
        field.focusInput = nil
        field.commandHandler = nil
        field.delegate = nil
        coordinator.tearDown()
    }

    @MainActor
    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var focusChanged: (Bool) -> Void
        var appliedStyle: CommandSearchFieldStyle?
        private var session: CommandPresentationSession
        private var generation: UUID
        private weak var window: NSWindow?
        private var ownership: ShortcutKeyboardOwnership?
        private(set) var focusTask: Task<Void, Never>?
        private var isTornDown = false

        init(session: CommandPresentationSession, focusChanged: @escaping (Bool) -> Void = { _ in }) {
            self.session = session
            self.focusChanged = focusChanged
            generation = session.generation
        }

        func update(session: CommandPresentationSession, field: PaletteSearchField) {
            if self.session !== session || generation != session.generation {
                release()
                self.session = session
                generation = session.generation
            }
            attach(field)
        }

        func attach(_ field: PaletteSearchField) {
            guard !isTornDown, session.isActive, generation == session.generation else {
                release()
                return
            }
            guard window !== field.window else { return }
            release()
            guard let attached = field.window else { return }
            window = attached
            ownership = ShortcutEventDispatcher.shared.acquireKeyboardOwnership(for: attached)
            let opening = generation
            focusTask = Task { @MainActor [weak self, weak field, weak attached] in
                await Task.yield()
                guard let self, let field, let attached, !Task.isCancelled,
                      !isTornDown, session.isActive, session.generation == opening,
                      window === attached, field.window === attached else { return }
                if let editor = field.currentEditor(), attached.firstResponder === editor {
                    return
                }
                attached.makeFirstResponder(field)
            }
        }

        func tearDown() {
            isTornDown = true
            release()
            session.end(generation: generation)
        }

        func stopKeyboardInput() {
            release()
        }

        func focusSearch(_ field: PaletteSearchField) {
            update(session: session, field: field)
            guard !isTornDown, session.isActive, generation == session.generation else { return }
            focusTask?.cancel()
            focusTask = nil
            field.window?.makeFirstResponder(field)
        }

        private func release() {
            focusTask?.cancel()
            focusTask = nil
            ownership?.release()
            ownership = nil
            window = nil
        }

        func controlTextDidChange(_ notification: Notification) {
            guard !isTornDown, generation == session.generation,
                  let field = notification.object as? NSSearchField else { return }
            session.updateQuery(field.stringValue)
        }

        func controlTextDidBeginEditing(_: Notification) {
            focusChanged(true)
        }

        func controlTextDidEndEditing(_: Notification) {
            focusChanged(false)
        }

        func control(_: NSControl, textView _: NSTextView, doCommandBy _: Selector) -> Bool {
            false
        }

        func handle(event: NSEvent, hasMarkedText: Bool) -> Bool {
            guard !isTornDown, session.isActive, generation == session.generation,
                  let action = CommandKeyboardAction.decode(event: event, hasMarkedText: hasMarkedText)
            else { return false }
            switch action {
            case let .navigate(direction): session.move(direction)
            case .execute: session.executeSelected()
            case .dismiss: session.dismiss(generation: generation)
            case .consume: break
            }
            return true
        }
    }
}

@MainActor
final class PaletteSearchField: NSSearchField {
    var commandHandler: ((NSEvent, Bool) -> Bool)?
    var attachmentChanged: ((PaletteSearchField) -> Void)?

    func installEditor() {
        cell = PaletteSearchCell(textCell: "")
        (cell as? NSSearchFieldCell)?.searchButtonCell = nil
        isEditable = true
        isSelectable = true
        isBezeled = false
        drawsBackground = false
        focusRingType = .none
        (cell as? PaletteSearchCell)?.editor.handleCommand = { [weak self] event, marked in
            self?.commandHandler?(event, marked) ?? false
        }
    }

    var stopInput: (() -> Void)?
    var focusInput: ((PaletteSearchField) -> Void)?

    func stopKeyboardInput() {
        stopInput?()
    }

    func focusSearch() {
        focusInput?(self)
    }

    override var needsPanelToBecomeKey: Bool {
        true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        attachmentChanged?(self)
    }
}

@MainActor
private final class PaletteSearchCell: NSSearchFieldCell {
    let editor = PaletteFieldEditor()

    override func fieldEditor(for _: NSView) -> NSTextView? {
        editor.isFieldEditor = true
        return editor
    }
}

@MainActor
private final class PaletteFieldEditor: NSTextView {
    var handleCommand: ((NSEvent, Bool) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if handleCommand?(event, hasMarkedText()) == true {
            return
        }
        super.keyDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, handleCommand?(event, hasMarkedText()) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

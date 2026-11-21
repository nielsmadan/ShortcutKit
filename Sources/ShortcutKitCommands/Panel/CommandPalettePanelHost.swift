import AppKit
import SwiftUI

@MainActor
struct CommandPalettePanelRoot: View {
    let session: CommandPresentationSession
    var appearance: CommandPaletteAppearance

    var body: some View {
        CommandPaletteView(session: session)
            .environment(\.commandPaletteAppearance, appearance)
    }
}

@MainActor
final class CommandPalettePanelHost: NSPanel, NSWindowDelegate {
    private let palette: CommandPalette
    private(set) lazy var session = CommandPresentationSession(palette: palette) { [weak self] in
        self?.hidePalette()
    }

    var paletteAppearance: CommandPaletteAppearance {
        didSet {
            guard paletteAppearance != oldValue else { return }
            hostingView?.rootView = CommandPalettePanelRoot(session: session, appearance: paletteAppearance)
        }
    }

    private var hostingView: NSHostingView<CommandPalettePanelRoot>? {
        contentView as? NSHostingView<CommandPalettePanelRoot>
    }

    private weak var previousWindow: NSWindow?
    private weak var previousResponder: NSResponder?
    private(set) var focusCheck: Task<Void, Never>?
    private var awaitingComposition = false
    private var applicationDeactivated = false

    init(palette: CommandPalette, appearance: CommandPaletteAppearance = .default) {
        self.palette = palette
        paletteAppearance = appearance
        super.init(contentRect: .zero, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        delegate = self
        contentView = NSHostingView(rootView: CommandPalettePanelRoot(session: session, appearance: appearance))
    }

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }

    var searchField: PaletteSearchField? {
        func find(in view: NSView) -> PaletteSearchField? {
            if let field = view as? PaletteSearchField {
                return field
            }
            return view.subviews.lazy.compactMap { find(in: $0) }.first
        }
        return contentView.flatMap { find(in: $0) }
    }

    func showPalette() {
        if isVisible, session.isActive {
            searchField?.focusSearch()
            makeKeyAndOrderFront(nil)
            return
        }
        let screens = NSScreen.screens
        let keyWindow = NSApp.keyWindow
        guard let index = CommandPanelPlacement.screenIndex(
            frames: screens.map(\.frame), keyWindowIndex: screens.firstIndex { $0 === keyWindow?.screen },
            pointer: NSEvent.mouseLocation, mainIndex: screens.firstIndex { $0 === NSScreen.main }
        ) else { return }
        previousWindow = keyWindow === self ? nil : keyWindow
        previousResponder = previousWindow?.firstResponder
        session.begin()
        awaitingComposition = false
        applicationDeactivated = false
        setFrame(CommandPanelPlacement.frame(in: screens[index].visibleFrame), display: false)
        contentView?.layoutSubtreeIfNeeded()
        searchField?.stringValue = session.query
        searchField?.focusSearch()
        observeFocus()
        makeKeyAndOrderFront(nil)
        searchField?.focusSearch()
    }

    func hidePalette() {
        focusCheck?.cancel()
        focusCheck = nil
        NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: NSApp)
        NotificationCenter.default.removeObserver(self, name: NSText.didChangeNotification, object: nil)
        awaitingComposition = false
        applicationDeactivated = false
        session.end()
        searchField?.stopKeyboardInput()
        let restoreWindow = previousWindow
        let restoreResponder = previousResponder
        previousWindow = nil
        previousResponder = nil
        let wasKey = isKeyWindow
        orderOut(nil)
        guard wasKey, NSApp.isActive, let restoreWindow, restoreWindow.isVisible,
              restoreWindow.canBecomeKey else { return }
        restoreWindow.makeKey()
        if let view = restoreResponder as? NSView, view.window === restoreWindow {
            restoreWindow.makeFirstResponder(view)
        }
    }

    func windowWillClose(_: Notification) {
        hidePalette()
    }

    func windowDidResignKey(_: Notification) {
        scheduleFocusCheck()
    }

    func windowDidBecomeKey(_: Notification) {
        applicationDeactivated = false
        awaitingComposition = false
        focusCheck?.cancel()
        focusCheck = nil
    }

    private func observeFocus() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(applicationResigned),
                           name: NSApplication.didResignActiveNotification, object: NSApp)
        center.addObserver(self, selector: #selector(compositionChanged),
                           name: NSText.didChangeNotification, object: nil)
    }

    @objc private func applicationResigned(_: Notification) {
        applicationDeactivated = true
        scheduleFocusCheck()
    }

    @objc private func compositionChanged(_: Notification) {
        if awaitingComposition {
            scheduleFocusCheck()
        }
    }

    func scheduleFocusCheck() {
        let opening = session.generation
        focusCheck?.cancel()
        focusCheck = Task { @MainActor [weak self] in
            await Task.yield()
            guard let self, !Task.isCancelled, session.isActive,
                  session.generation == opening, !isKeyWindow || applicationDeactivated else { return }
            if (searchField?.currentEditor() as? NSTextView)?.hasMarkedText() == true {
                awaitingComposition = true
                return
            }
            hidePalette()
        }
    }
}

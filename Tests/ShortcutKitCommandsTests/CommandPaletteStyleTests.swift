import AppKit
@testable import ShortcutKit
@testable import ShortcutKitCommands
import SwiftUI
import Testing

extension CommandAppKitTests {
    @Suite(.serialized)
    @MainActor
    struct CommandPaletteStyleTests {
        @Test(arguments: [CommandPaletteAppearance.default, CommandPaletteAppearance(size: .large)])
        func hostedResultsFillViewportWithOverlayScrollers(appearance: CommandPaletteAppearance) async throws {
            let defaults = UserDefaults.standard
            let arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
            defaults.setVolatileDomain(arguments.merging(["AppleShowScrollBars": "Always"]) { _, new in new },
                                       forName: UserDefaults.argumentDomain)
            defer { defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain) }
            _ = NSApplication.shared
            let palette = CommandPalette(registry: ShortcutRegistry(contexts: []))
            palette.addCommands(sourceID: "test", (0 ..< 30).map { index in
                Command(id: .custom(sourceID: "test", commandID: "\(index)"), displayName: "Command \(index)") {}
            })
            let session = CommandPresentationSession(palette: palette, onDismiss: {})
            session.begin()
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 400),
                                  styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer {
                session.end(generation: session.generation)
                window.orderOut(nil)
                window.close()
            }
            let host = NSHostingView(rootView: CommandPaletteView(session: session)
                .commandPaletteAppearance(appearance))
            window.contentView = host
            window.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .milliseconds(100))
            var views: [NSView] = [host]
            var descendants: [NSView] = []
            while let view = views.popLast() {
                descendants.append(view)
                views.append(contentsOf: view.subviews)
            }
            let scrollView = try #require(descendants.compactMap { $0 as? NSScrollView }.first,
                                          "View hierarchy: \(descendants.map { String(describing: type(of: $0)) })")
            let content = try #require(descendants.compactMap { $0 as? CommandScrollStyle.ScrollStyleView }.first)
            func checkLayout() async throws {
                for _ in 0 ..< 100 {
                    try await Task.sleep(for: .milliseconds(20))
                    if scrollView.scrollerStyle == .overlay,
                       abs(content.frame.width - host.bounds.width) < 1,
                       abs(scrollView.contentSize.width - host.bounds.width) < 1
                    {
                        break
                    }
                }
                try await Task.sleep(for: .milliseconds(100))
                #expect(scrollView.scrollerStyle == .overlay)
                #expect(scrollView.hasVerticalScroller)
                #expect(abs(scrollView.contentSize.width - host.bounds.width) < 1)
                #expect(abs(content.frame.width - host.bounds.width) < 1,
                        "Rows: \(content.frame), viewport: \(scrollView.contentSize), host: \(host.bounds)")
            }
            try await checkLayout()
            let scroller = try #require(scrollView.verticalScroller)
            #expect(scroller.isEnabled)
            #expect(scroller.knobProportion > 0 && scroller.knobProportion < 1,
                    "Initial knob: \(scroller.knobProportion), enabled: \(scroller.isEnabled), hidden: \(scroller.isHidden)")
            let wheelEvent = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                                                  wheelCount: 1, wheel1: -100, wheel2: 0, wheel3: 0))
            try scrollView.scrollWheel(with: #require(NSEvent(cgEvent: wheelEvent)))
            try await Task.sleep(for: .milliseconds(100))
            #expect(scrollView.contentView.bounds.origin.y > 0)
            #expect(scroller.doubleValue > 0)
            scrollView.scrollerStyle = .legacy
            try await checkLayout()
            for width: CGFloat in [420, 600] {
                window.setContentSize(NSSize(width: width, height: 400))
                try await checkLayout()
            }
            for query in ["Command 29", ""] {
                session.updateQuery(query)
                let expectedCount = query.isEmpty ? 30 : 1
                for _ in 0 ..< 100 {
                    if session.list.items.count == expectedCount {
                        break
                    }
                    try await Task.sleep(for: .milliseconds(20))
                }
                #expect(session.list.items.count == expectedCount)
                try await checkLayout()
            }
        }
    }
}

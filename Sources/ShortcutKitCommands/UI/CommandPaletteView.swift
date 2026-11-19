import AppKit
import SwiftUI

@MainActor
struct CommandPaletteView: View {
    @ObservedObject var session: CommandPresentationSession

    var body: some View {
        VStack(spacing: 0) {
            CommandSearchField(session: session).frame(height: 28).padding(12)
            Divider()
            if session.list.items.isEmpty {
                Text(commandString("No commands found"))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            } else {
                CommandResultList(session: session)
            }
        }
        .frame(minWidth: 280, idealWidth: 560, maxWidth: 640, minHeight: 180, idealHeight: 400, maxHeight: 480)
        .accessibilityLabel(commandString("Command palette"))
        .onChange(of: session.list.items.map(\.command.id)) { ids in
            guard session.isActive else { return }
            let announcement = ids.isEmpty
                ? commandString("No commands found")
                : String.localizedStringWithFormat(commandString("%lld commands found"), ids.count)
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
                .announcement: announcement,
                .priority: NSAccessibilityPriorityLevel.medium.rawValue,
            ])
        }
    }
}

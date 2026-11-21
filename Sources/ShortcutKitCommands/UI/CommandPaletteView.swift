import AppKit
import SwiftUI

@MainActor
struct CommandPaletteView: View {
    @ObservedObject var session: CommandPresentationSession
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var searchIsFocused = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                CommandSearchField(session: session) { searchIsFocused = $0 }
            }
            .frame(height: 24)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.primary.opacity(searchIsFocused ? 0.06 : 0.03), in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(.primary.opacity(searchIsFocused ? 0.3 : 0.12),
                                  lineWidth: contrast == .increased ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .padding(12)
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

import AppKit
import SwiftUI

@MainActor
struct CommandPaletteView: View {
    @ObservedObject var session: CommandPresentationSession
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.commandPaletteAppearance) private var appearance
    @State private var searchIsFocused = false

    var body: some View {
        let metrics = appearance.metrics
        let searchFont = appearance.searchNSFont
        VStack(spacing: 0) {
            HStack(spacing: metrics.iconSpacing) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: appearance.searchIconPointSize))
                    .foregroundStyle(appearance.secondaryForeground)
                    .accessibilityHidden(true)
                CommandSearchField(session: session,
                                   style: CommandSearchFieldStyle(
                                       font: searchFont,
                                       textColor: appearance.textColor,
                                       placeholderColor: appearance.secondaryTextColor
                                   )) { searchIsFocused = $0 }
            }
            .frame(height: max(metrics.searchMinHeight,
                               ceil(searchFont.ascender - searchFont.descender + searchFont.leading)))
            .padding(.horizontal, metrics.searchHorizontalPadding)
            .padding(.vertical, metrics.searchVerticalPadding)
            .background(appearance.searchChrome(opacity: searchIsFocused ? 0.06 : 0.03),
                        in: RoundedRectangle(cornerRadius: metrics.searchCornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: metrics.searchCornerRadius)
                    .strokeBorder(appearance.searchChrome(opacity: searchIsFocused ? 0.3 : 0.12),
                                  lineWidth: contrast == .increased ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .padding(metrics.outerPadding)
            Divider()
            if session.list.items.isEmpty {
                Text(commandString("No commands found"))
                    .font(Font(appearance.titleNSFont))
                    .foregroundStyle(appearance.secondaryForeground)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            } else {
                CommandResultList(session: session)
            }
        }
        .frame(minWidth: 280, idealWidth: 560, maxWidth: 640, minHeight: 180, idealHeight: 400, maxHeight: 480)
        .background(appearance.backgroundColor ?? .clear)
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

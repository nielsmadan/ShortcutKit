import ShortcutKit
import SwiftUI

struct CommandRowView: View {
    @Environment(\.colorSchemeContrast) private var contrast
    let command: Command
    let isSelected: Bool
    let execute: () -> Void

    var body: some View {
        Button(action: execute) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(command.displayName).font(.body)
                    if let subtitle = command.subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                if let shortcut = command.shortcut {
                    Text(shortcut.displayString).font(.callout.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(isSelected ? Color.accentColor.opacity(0.18) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                if isSelected, contrast == .increased {
                    RoundedRectangle(cornerRadius: 6).stroke(Color.primary, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

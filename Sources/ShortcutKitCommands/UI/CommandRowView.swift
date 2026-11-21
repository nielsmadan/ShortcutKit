import ShortcutField
import ShortcutKit
import SwiftUI

struct CommandRowView: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.commandPaletteAppearance) private var appearance
    let command: Command
    let fonts: CommandRowFonts
    let isSelected: Bool
    let execute: () -> Void

    var body: some View {
        let metrics = appearance.metrics
        Button(action: execute) {
            HStack(spacing: metrics.rowContentSpacing) {
                VStack(alignment: .leading, spacing: metrics.rowTextSpacing) {
                    Text(command.displayName)
                        .font(fonts.title)
                        .foregroundStyle(appearance.textForeground)
                    if let subtitle = command.subtitle {
                        Text(subtitle)
                            .font(fonts.subtitle)
                            .foregroundStyle(appearance.secondaryForeground)
                    }
                }
                Spacer(minLength: metrics.rowSpacerMinLength)
                if let shortcut = command.shortcut {
                    Group {
                        if let style = appearance.shortcutStyle {
                            ShortcutLabel(shortcut, style: style)
                        } else {
                            Text(shortcut.displayString)
                        }
                    }
                    .font(fonts.shortcut)
                    .foregroundStyle(appearance.secondaryForeground)
                }
            }
            .padding(metrics.rowPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(isSelected ? appearance.selectionFill : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: metrics.rowCornerRadius))
            .overlay {
                if isSelected, contrast == .increased {
                    RoundedRectangle(cornerRadius: metrics.rowCornerRadius)
                        .stroke(appearance.textColor ?? Color.primary, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

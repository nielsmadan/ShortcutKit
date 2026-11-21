import ShortcutKit
import ShortcutKitCommands
import SwiftUI

struct PaletteAppearanceConfiguration {
    enum FontChoice: String, CaseIterable, Identifiable {
        case system, avenirNext, georgia, monospaced
        var id: String {
            rawValue
        }

        var label: String {
            switch self {
            case .system: "System"
            case .avenirNext: "Avenir Next"
            case .georgia: "Georgia"
            case .monospaced: "Monospaced"
            }
        }

        var font: CommandPaletteFont {
            switch self {
            case .system: .default
            case .avenirNext: CommandPaletteFont(face: .named("Avenir Next"))
            case .georgia: CommandPaletteFont(face: .named("Georgia"))
            case .monospaced: CommandPaletteFont(face: .monospacedSystem())
            }
        }
    }

    enum ShortcutStyleChoice: String, CaseIterable, Identifiable {
        case displayString, compact, text
        var id: String {
            rawValue
        }

        var label: String {
            switch self {
            case .displayString: "Display string"
            case .compact: "Compact"
            case .text: "Text"
            }
        }

        var style: ShortcutLabelStyle? {
            switch self {
            case .displayString: nil
            case .compact: .compact
            case .text: .text
            }
        }
    }

    var size: CommandPaletteSize = .medium
    var fontChoice: FontChoice = .system
    var shortcutStyleChoice: ShortcutStyleChoice = .displayString
    var overridesTextColor = false
    var textColor = Color.white
    var overridesSecondaryTextColor = false
    var secondaryTextColor = Color.white.opacity(0.7)
    var overridesSelectionColor = false
    var selectionColor = Color.orange.opacity(0.4)
    var overridesBackgroundColor = false
    var backgroundColor = Color.black

    var appearance: CommandPaletteAppearance {
        let font = fontChoice.font
        return CommandPaletteAppearance(
            size: size,
            searchFont: font,
            titleFont: font,
            subtitleFont: font,
            shortcutStyle: shortcutStyleChoice.style,
            textColor: overridesTextColor ? textColor : nil,
            secondaryTextColor: overridesSecondaryTextColor ? secondaryTextColor : nil,
            selectionColor: overridesSelectionColor ? selectionColor : nil,
            backgroundColor: overridesBackgroundColor ? backgroundColor : nil
        )
    }
}

@MainActor
struct PaletteAppearanceControls: View {
    @Binding var configuration: PaletteAppearanceConfiguration

    var body: some View {
        GroupBox("Appearance") {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Size", selection: $configuration.size) {
                    Text("S").tag(CommandPaletteSize.small)
                    Text("M").tag(CommandPaletteSize.medium)
                    Text("L").tag(CommandPaletteSize.large)
                    Text("XL").tag(CommandPaletteSize.extraLarge)
                }
                .pickerStyle(.segmented)
                Picker("Font", selection: $configuration.fontChoice) {
                    ForEach(PaletteAppearanceConfiguration.FontChoice.allCases) { Text($0.label).tag($0) }
                }
                Picker("Shortcut", selection: $configuration.shortcutStyleChoice) {
                    ForEach(PaletteAppearanceConfiguration.ShortcutStyleChoice.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Override text color", isOn: $configuration.overridesTextColor)
                if configuration.overridesTextColor {
                    ColorPicker("Text color", selection: $configuration.textColor, supportsOpacity: true)
                }
                Toggle("Override secondary color", isOn: $configuration.overridesSecondaryTextColor)
                if configuration.overridesSecondaryTextColor {
                    ColorPicker("Secondary color", selection: $configuration.secondaryTextColor,
                                supportsOpacity: true)
                }
                Toggle("Override selection color", isOn: $configuration.overridesSelectionColor)
                if configuration.overridesSelectionColor {
                    ColorPicker("Selection color", selection: $configuration.selectionColor,
                                supportsOpacity: true)
                }
                Toggle("Override background", isOn: $configuration.overridesBackgroundColor)
                if configuration.overridesBackgroundColor {
                    ColorPicker("Background color", selection: $configuration.backgroundColor,
                                supportsOpacity: true)
                }
                Button("Reset Appearance") { configuration = PaletteAppearanceConfiguration() }
                Text("Applies to the sheet and the floating panel; the open panel restyles live.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

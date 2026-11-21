import AppKit
import ShortcutField
import SwiftUI

/// Overall scale for the command palette's fonts, spacing, and chrome.
/// The sheet's frame bounds and the panel's 560×400 window are fixed;
/// the size scales the content inside them.
public enum CommandPaletteSize: Sendable, Hashable, CaseIterable {
    case small
    case medium
    case large
    case extraLarge

    var metrics: CommandPaletteMetrics {
        switch self {
        case .small: CommandPaletteMetrics(
                searchFont: 14,
                titleFont: 11,
                subtitleFont: 9,
                shortcutFont: 10,
                rowPadding: 9,
                rowTextSpacing: 3,
                rowSpacing: 2,
                rowContentSpacing: 10,
                rowSpacerMinLength: 7,
                rowCornerRadius: 5,
                searchHorizontalPadding: 10,
                searchVerticalPadding: 8,
                searchCornerRadius: 9,
                searchMinHeight: 20,
                iconSpacing: 7,
                outerPadding: 10,
                listPadding: 7
            )
        case .medium: CommandPaletteMetrics(
                searchFont: 16,
                titleFont: 13,
                subtitleFont: 10,
                shortcutFont: 12,
                rowPadding: 10,
                rowTextSpacing: 3,
                rowSpacing: 2,
                rowContentSpacing: 12,
                rowSpacerMinLength: 8,
                rowCornerRadius: 6,
                searchHorizontalPadding: 12,
                searchVerticalPadding: 9,
                searchCornerRadius: 10,
                searchMinHeight: 24,
                iconSpacing: 8,
                outerPadding: 12,
                listPadding: 8
            )
        case .large: CommandPaletteMetrics(
                searchFont: 18,
                titleFont: 15,
                subtitleFont: 12,
                shortcutFont: 14,
                rowPadding: 12,
                rowTextSpacing: 3,
                rowSpacing: 2,
                rowContentSpacing: 14,
                rowSpacerMinLength: 9,
                rowCornerRadius: 7,
                searchHorizontalPadding: 14,
                searchVerticalPadding: 10,
                searchCornerRadius: 12,
                searchMinHeight: 28,
                iconSpacing: 9,
                outerPadding: 14,
                listPadding: 9
            )
        case .extraLarge: CommandPaletteMetrics(
                searchFont: 21,
                titleFont: 17,
                subtitleFont: 13,
                shortcutFont: 15,
                rowPadding: 13,
                rowTextSpacing: 4,
                rowSpacing: 3,
                rowContentSpacing: 16,
                rowSpacerMinLength: 10,
                rowCornerRadius: 8,
                searchHorizontalPadding: 16,
                searchVerticalPadding: 12,
                searchCornerRadius: 13,
                searchMinHeight: 31,
                iconSpacing: 10,
                outerPadding: 16,
                listPadding: 10
            )
        }
    }
}

struct CommandPaletteMetrics: Sendable, Hashable {
    let searchFont: CGFloat
    let titleFont: CGFloat
    let subtitleFont: CGFloat
    let shortcutFont: CGFloat
    let rowPadding: CGFloat
    let rowTextSpacing: CGFloat
    let rowSpacing: CGFloat
    let rowContentSpacing: CGFloat
    let rowSpacerMinLength: CGFloat
    let rowCornerRadius: CGFloat
    let searchHorizontalPadding: CGFloat
    let searchVerticalPadding: CGFloat
    let searchCornerRadius: CGFloat
    let searchMinHeight: CGFloat
    let iconSpacing: CGFloat
    let outerPadding: CGFloat
    let listPadding: CGFloat
}

/// One font slot in the command palette.
///
/// `nil` fields inherit the slot's built-in value, so options can be overridden independently:
/// ```swift
/// CommandPaletteFont(face: .named("Avenir Next"))
/// ```
public struct CommandPaletteFont: Sendable, Hashable {
    /// Typeface used by the slot.
    public enum Face: Sendable, Hashable {
        /// The proportional system font.
        case system(weight: NSFont.Weight = .regular)
        /// The system monospace font; shortcut glyphs align between rows.
        case monospacedSystem(weight: NSFont.Weight = .regular)
        /// A PostScript or family name. Missing fonts fall back to the slot default.
        case named(String)
    }

    /// `nil` (the default) keeps the slot's built-in face — the system font for the
    /// search, title, and subtitle slots, the monospaced system font for the shortcut slot.
    public var face: Face?

    /// Point size. `nil` inherits ``CommandPaletteSize``; invalid values are stored as `nil`.
    public var size: CGFloat? {
        get { rawSize }
        set { rawSize = Self.sanitized(newValue) }
    }

    private var rawSize: CGFloat?

    public init(face: Face? = nil, size: CGFloat? = nil) {
        self.face = face
        rawSize = Self.sanitized(size)
    }

    private static func sanitized(_ size: CGFloat?) -> CGFloat? {
        guard let size, size.isFinite, size > 0 else { return nil }
        return size
    }

    /// The built-in font for this slot.
    public static let `default` = CommandPaletteFont()
}

extension CommandPaletteFont {
    enum Slot {
        case proportional
        case monospaced

        func builtIn(size: CGFloat) -> NSFont {
            switch self {
            case .proportional:
                .systemFont(ofSize: size, weight: .regular)
            case .monospaced:
                .monospacedSystemFont(ofSize: size, weight: .regular)
            }
        }
    }

    func nsFont(slot: Slot, defaultSize: CGFloat) -> NSFont {
        let points = size ?? defaultSize
        guard let face else { return slot.builtIn(size: points) }
        switch face {
        case let .system(weight):
            return .systemFont(ofSize: points, weight: weight)
        case let .monospacedSystem(weight):
            return .monospacedSystemFont(ofSize: points, weight: weight)
        case let .named(name):
            return NSFont(name: name, size: points) ?? slot.builtIn(size: points)
        }
    }
}

/// Fonts and colors for the command palette.
///
/// Fields inherit the built-in appearance. The palette does not use Dynamic Type;
/// resize it with ``CommandPaletteAppearance/size`` or ``CommandPaletteFont/size``.
public struct CommandPaletteAppearance: Sendable, Hashable {
    /// Overall font, padding, and corner scale. Default `.medium`.
    /// The palette's frame bounds and the panel window are fixed; this scales content within them.
    public var size: CommandPaletteSize
    /// Search field font.
    public var searchFont: CommandPaletteFont
    /// Command name font. Pairs with ``textColor``.
    public var titleFont: CommandPaletteFont
    /// Subtitle font.
    public var subtitleFont: CommandPaletteFont
    /// Shortcut font, the monospaced system font by default — the palette's
    /// previous look, not the legend's Menlo.
    public var shortcutFont: CommandPaletteFont
    /// Shortcut rendering style. `nil` renders the shortcut's display string;
    /// set it to render a ShortcutField `ShortcutLabel` instead.
    /// Unlike `LegendOptions.shortcutStyle`, `nil` keeps the palette's plain
    /// display string rather than `.compact`.
    public var shortcutStyle: ShortcutLabelStyle?
    /// Search text and command name color. `nil` preserves the built-in style.
    public var textColor: Color?
    /// Subtitle, shortcut, search icon, placeholder, and empty-state color.
    /// `nil` preserves the built-in hierarchical style.
    public var secondaryTextColor: Color?
    /// Selected-row fill. `nil` uses the accent color at low opacity.
    public var selectionColor: Color?
    /// Palette background. `nil` keeps the sheet or window default.
    /// Pair a custom background with ``textColor`` and ``secondaryTextColor``;
    /// unset colors keep following the color scheme.
    public var backgroundColor: Color?

    public init(
        size: CommandPaletteSize = .medium,
        searchFont: CommandPaletteFont = .default,
        titleFont: CommandPaletteFont = .default,
        subtitleFont: CommandPaletteFont = .default,
        shortcutFont: CommandPaletteFont = .default,
        shortcutStyle: ShortcutLabelStyle? = nil,
        textColor: Color? = nil,
        secondaryTextColor: Color? = nil,
        selectionColor: Color? = nil,
        backgroundColor: Color? = nil
    ) {
        self.size = size
        self.searchFont = searchFont
        self.titleFont = titleFont
        self.subtitleFont = subtitleFont
        self.shortcutFont = shortcutFont
        self.shortcutStyle = shortcutStyle
        self.textColor = textColor
        self.secondaryTextColor = secondaryTextColor
        self.selectionColor = selectionColor
        self.backgroundColor = backgroundColor
    }

    public static let `default` = CommandPaletteAppearance()
}

extension CommandPaletteAppearance {
    var metrics: CommandPaletteMetrics {
        size.metrics
    }

    var searchNSFont: NSFont {
        searchFont.nsFont(slot: .proportional, defaultSize: metrics.searchFont)
    }

    var titleNSFont: NSFont {
        titleFont.nsFont(slot: .proportional, defaultSize: metrics.titleFont)
    }

    var subtitleNSFont: NSFont {
        subtitleFont.nsFont(slot: .proportional, defaultSize: metrics.subtitleFont)
    }

    var shortcutNSFont: NSFont {
        shortcutFont.nsFont(slot: .monospaced, defaultSize: metrics.shortcutFont)
    }

    /// 13/16 keeps the default icon at the body size it previously inherited.
    var searchIconPointSize: CGFloat {
        (searchNSFont.pointSize * 13 / 16).rounded()
    }

    func searchChrome(opacity: Double) -> AnyShapeStyle {
        textColor.map { AnyShapeStyle($0.opacity(opacity)) }
            ?? AnyShapeStyle(.primary.opacity(opacity))
    }
}

extension CommandPaletteAppearance {
    // Reuse the boxed defaults so SwiftUI sees stable style identities across renders.
    static let defaultTextForeground = AnyShapeStyle(.primary)
    static let defaultSecondaryForeground = AnyShapeStyle(.secondary)

    var textForeground: AnyShapeStyle {
        textColor.map(AnyShapeStyle.init) ?? Self.defaultTextForeground
    }

    var secondaryForeground: AnyShapeStyle {
        secondaryTextColor.map(AnyShapeStyle.init) ?? Self.defaultSecondaryForeground
    }

    var selectionFill: Color {
        selectionColor ?? Color.accentColor.opacity(0.18)
    }
}

extension EnvironmentValues {
    @Entry var commandPaletteAppearance: CommandPaletteAppearance = .default
}

public extension View {
    /// Applies an appearance to command palette sheets presented in this hierarchy.
    /// Has no effect on ``CommandPalettePanel``; set its ``CommandPalettePanel/appearance`` instead.
    func commandPaletteAppearance(_ appearance: CommandPaletteAppearance) -> some View {
        environment(\.commandPaletteAppearance, appearance)
    }
}

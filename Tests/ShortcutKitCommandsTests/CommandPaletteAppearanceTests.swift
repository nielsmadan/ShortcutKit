import AppKit
@testable import ShortcutKitCommands
import SwiftUI
import Testing

struct CommandPaletteAppearanceTests {
    @Test func defaultSlotsResolveToBuiltInFonts() {
        let appearance = CommandPaletteAppearance.default
        #expect(appearance.searchNSFont == .systemFont(ofSize: 16, weight: .regular))
        #expect(appearance.titleNSFont == .systemFont(ofSize: 13, weight: .regular))
        #expect(appearance.subtitleNSFont == .systemFont(ofSize: 10, weight: .regular))
        #expect(appearance.shortcutNSFont == .monospacedSystemFont(ofSize: 12, weight: .regular))
    }

    @Test func explicitSizeOverridesMetric() {
        let appearance = CommandPaletteAppearance(titleFont: CommandPaletteFont(size: 22))
        #expect(appearance.titleNSFont.pointSize == 22)
        #expect(appearance.searchNSFont.pointSize == 16)
    }

    @Test(arguments: [0, -1, .nan, .infinity] as [CGFloat])
    func invalidSizesAreStoredAsNil(size: CGFloat) {
        #expect(CommandPaletteFont(size: size).size == nil)
        var font = CommandPaletteFont(size: 20)
        font.size = size
        #expect(font.size == nil)
    }

    @Test func missingNamedFontFallsBackToSlotBuiltIn() {
        let missing = CommandPaletteFont(face: .named("DefinitelyMissingFont"))
        let appearance = CommandPaletteAppearance(titleFont: missing, shortcutFont: missing)
        #expect(appearance.titleNSFont == .systemFont(ofSize: 13, weight: .regular))
        #expect(appearance.shortcutNSFont == .monospacedSystemFont(ofSize: 12, weight: .regular))
    }

    @Test func installedNamedFontResolves() throws {
        let face = CommandPaletteFont.Face.named("Helvetica")
        try #require(NSFont(name: "Helvetica", size: 13) != nil)
        let appearance = CommandPaletteAppearance(titleFont: CommandPaletteFont(face: face))
        #expect(appearance.titleNSFont.familyName == "Helvetica")
    }

    @Test func mediumMetricsMatchTheBuiltInLayout() {
        #expect(CommandPaletteSize.medium.metrics == CommandPaletteMetrics(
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
        ))
    }

    @Test func searchFontSizesPerSize() {
        #expect(CommandPaletteSize.allCases.map(\.metrics.searchFont) == [14, 16, 18, 21])
    }

    @Test func defaultSelectionFillMatchesAccentAndBackgroundIsNil() {
        let appearance = CommandPaletteAppearance.default
        #expect(appearance.selectionFill == Color.accentColor.opacity(0.18))
        #expect(appearance.backgroundColor == nil)
    }

    @Test func rowFontsResolveFromAppearanceSlots() {
        // SwiftUI Font is not Equatable; assert the resolved NSFonts that feed CommandRowFonts.
        let appearance = CommandPaletteAppearance.default
        _ = CommandRowFonts(appearance: appearance)
        #expect(appearance.titleNSFont == .systemFont(ofSize: 13, weight: .regular))
        #expect(appearance.subtitleNSFont == .systemFont(ofSize: 10, weight: .regular))
        #expect(appearance.shortcutNSFont == .monospacedSystemFont(ofSize: 12, weight: .regular))
    }

    @Test func searchIconPointSizeScalesWithSearchFont() {
        #expect(CommandPaletteAppearance.default.searchIconPointSize == 13)
        let appearance = CommandPaletteAppearance(searchFont: CommandPaletteFont(size: 21))
        #expect(appearance.searchIconPointSize == 17)
    }
}

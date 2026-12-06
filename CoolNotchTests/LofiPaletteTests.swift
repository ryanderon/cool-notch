import Testing
@testable import CoolNotch

@MainActor
struct LofiPaletteTests {
    /// WCAG AA for normal text.
    private let minimumTextContrast = 4.5

    @Test func whiteOnBlackIsMaximumContrast() {
        let ratio = PaletteColor(hex: 0xFFFFFF).contrastRatio(against: PaletteColor(hex: 0x000000))
        #expect(abs(ratio - 21) < 0.01)
    }

    @Test func contrastIsSymmetric() {
        let text = PaletteColor(hex: 0xE6EEF0)
        let surface = PaletteColor(hex: 0x18222A)
        #expect(text.contrastRatio(against: surface) == surface.contrastRatio(against: text))
    }

    @Test(arguments: LofiPaletteName.allCases)
    func textIsReadableOnEverySurface(name: LofiPaletteName) {
        let palette = LofiPalette.named(name)
        for surface in [palette.ink, palette.surface, palette.raised] {
            #expect(palette.text.contrastRatio(against: surface) >= minimumTextContrast)
            #expect(palette.muted.contrastRatio(against: surface) >= minimumTextContrast)
        }
    }

    @Test(arguments: LofiPaletteName.allCases)
    func inkIsReadableOnAccentAndSignalFills(name: LofiPaletteName) {
        let palette = LofiPalette.named(name)
        #expect(palette.ink.contrastRatio(against: palette.accent) >= minimumTextContrast)
        #expect(palette.ink.contrastRatio(against: palette.signal) >= minimumTextContrast)
    }

    @Test(arguments: LofiPaletteName.allCases)
    func accentStandsOutFromThePanel(name: LofiPaletteName) {
        let palette = LofiPalette.named(name)
        #expect(palette.accent.contrastRatio(against: palette.surface) >= 3)
    }

    @Test(arguments: LofiPaletteName.allCases)
    func chartColorsStandOutFromThePanel(name: LofiPaletteName) {
        let palette = LofiPalette.named(name)
        #expect(palette.positive.contrastRatio(against: palette.surface) >= 3)
        #expect(palette.energy.contrastRatio(against: palette.surface) >= 3)
    }
}

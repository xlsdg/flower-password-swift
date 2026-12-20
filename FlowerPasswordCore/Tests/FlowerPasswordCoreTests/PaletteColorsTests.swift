import Testing

@testable import FlowerPasswordCore

@Suite("PaletteColors")
struct PaletteColorsTests {
    private static let normalText = 4.5
    private static let largeText = 3.0

    @Test("normal text and button labels meet 4.5:1 against their backgrounds")
    func normalTextContrast() {
        for palette in [PaletteColors.light, PaletteColors.dark] {
            #expect(ContrastRatio.between(palette.textSecondary, palette.windowTint) >= Self.normalText)
            #expect(ContrastRatio.between(palette.inputText, palette.inputBackground) >= Self.normalText)
            #expect(ContrastRatio.between(palette.buttonText, palette.buttonPrimary) >= Self.normalText)
            #expect(ContrastRatio.between(palette.buttonText, palette.buttonPrimaryHover) >= Self.normalText)
            #expect(ContrastRatio.between(palette.link, palette.windowTint) >= Self.normalText)
        }
    }

    @Test("the brand title meets the large-text 3:1 threshold")
    func largeTextContrast() {
        for palette in [PaletteColors.light, PaletteColors.dark] {
            #expect(ContrastRatio.between(palette.textPrimary, palette.windowTint) >= Self.largeText)
        }
    }
}

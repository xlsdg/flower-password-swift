import AppKit

import FlowerPasswordCore

/// AppKit view of the contrast-checked color values in `PaletteColors`.
struct Palette {
    let windowTint: NSColor
    let textPrimary: NSColor
    let textSecondary: NSColor
    let border: NSColor
    let inputBackground: NSColor
    let inputText: NSColor
    let buttonPrimary: NSColor
    let buttonPrimaryHover: NSColor
    let buttonText: NSColor
    let link: NSColor

    static func resolve(for appearance: NSAppearance) -> Palette {
        let colors =
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? PaletteColors.dark : PaletteColors.light
        return Palette(
            windowTint: NSColor(hex: colors.windowTint, opacity: colors.windowTintOpacity),
            textPrimary: NSColor(hex: colors.textPrimary),
            textSecondary: NSColor(hex: colors.textSecondary),
            border: NSColor(hex: colors.border),
            inputBackground: NSColor(hex: colors.inputBackground),
            inputText: NSColor(hex: colors.inputText),
            buttonPrimary: NSColor(hex: colors.buttonPrimary),
            buttonPrimaryHover: NSColor(hex: colors.buttonPrimaryHover),
            buttonText: NSColor(hex: colors.buttonText),
            link: NSColor(hex: colors.link)
        )
    }
}

extension NSColor {
    convenience init(hex: UInt32, opacity: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: opacity
        )
    }
}

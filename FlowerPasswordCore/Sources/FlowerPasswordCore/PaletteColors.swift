import Foundation

/// sRGB hex colors for the panel in each appearance. Kept apart from AppKit
/// so `PaletteColorsTests` can pin the WCAG contrast contract.
public struct PaletteColors: Sendable, Equatable {
    public let windowTint: UInt32
    public let windowTintOpacity: Double
    /// The 22pt bold brand title; large text, 3:1 threshold.
    public let textPrimary: UInt32
    public let textSecondary: UInt32
    public let border: UInt32
    public let inputBackground: UInt32
    public let inputText: UInt32
    /// Background of the 12pt button labels; needs 4.5:1 against `buttonText`.
    public let buttonPrimary: UInt32
    public let buttonPrimaryHover: UInt32
    public let buttonText: UInt32
    /// 12pt link text; needs 4.5:1 against the opaque window tint.
    public let link: UInt32

    public static let light = PaletteColors(
        windowTint: 0xFFFFFF,
        windowTintOpacity: 0.72,
        textPrimary: 0x168BC3,
        textSecondary: 0x666666,
        border: 0xCCCCCC,
        inputBackground: 0xFFFFFF,
        inputText: 0x333333,
        buttonPrimary: 0x057AB2,
        buttonPrimaryHover: 0x036B9E,
        buttonText: 0xFFFFFF,
        link: 0x057AB2
    )

    public static let dark = PaletteColors(
        windowTint: 0x1E1E1E,
        windowTintOpacity: 0.72,
        textPrimary: 0x4DB8E8,
        textSecondary: 0xAAAAAA,
        border: 0x444444,
        inputBackground: 0x2D2D2D,
        inputText: 0xE0E0E0,
        buttonPrimary: 0x4DB8E8,
        buttonPrimaryHover: 0x3A9FD1,
        buttonText: 0x1E1E1E,
        link: 0x4DB8E8
    )
}

/// WCAG 2 relative luminance and contrast ratio for 0xRRGGBB sRGB colors.
public enum ContrastRatio {
    public static func luminance(of hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let value = Double((hex >> shift) & 0xFF) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }

    public static func between(_ first: UInt32, _ second: UInt32) -> Double {
        let a = luminance(of: first)
        let b = luminance(of: second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

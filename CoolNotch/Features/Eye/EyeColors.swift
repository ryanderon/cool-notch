import CoreGraphics

/// Which palette role colors the parts of an eye that carry color: the whole Pill eye and a cat's iris.
/// The raw values are the names saved before the eyes followed the palette.
enum EyeTint: String, CaseIterable, Identifiable {
    case accent = "mint"
    case text = "white"

    var id: Self { self }

    var title: String {
        switch self {
        case .accent: "Accent"
        case .text: "Paper"
        }
    }

    func color(in palette: LofiPalette) -> PaletteColor {
        switch self {
        case .accent: palette.accent
        case .text: palette.text
        }
    }
}

/// Every color an eye is drawn with, taken from the active lofi palette so the eyes change with it.
struct EyeColors: Equatable {
    /// The eyeball.
    let sclera: PaletteColor
    let pupil: PaletteColor
    /// The glint on a pupil.
    let highlight: PaletteColor
    /// The thin edge along the top lid.
    let rim: PaletteColor
    let tint: PaletteColor

    init(palette: LofiPalette, tint: EyeTint) {
        sclera = palette.text
        pupil = palette.ink
        highlight = palette.text
        rim = palette.line
        self.tint = tint.color(in: palette)
    }
}

enum EyeColor {
    /// The hardware notch's pure black, not a palette color: lids are the notch closing over the eye, and
    /// previews in Settings show the companions on the same black they live on.
    static let notchBlack = CGColor(gray: 0, alpha: 1)

    static func layerColor(_ color: PaletteColor, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: alpha)
    }
}

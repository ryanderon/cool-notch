import Foundation

/// A color as plain sRGB components, so contrast is testable without a display.
struct PaletteColor: Equatable {
    let red: Double
    let green: Double
    let blue: Double

    init(hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    /// WCAG 2 relative luminance.
    var relativeLuminance: Double {
        0.2126 * Self.linearized(red) + 0.7152 * Self.linearized(green) + 0.0722 * Self.linearized(blue)
    }

    func contrastRatio(against other: PaletteColor) -> Double {
        let lighter = max(relativeLuminance, other.relativeLuminance)
        let darker = min(relativeLuminance, other.relativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private static func linearized(_ component: Double) -> Double {
        component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
    }
}

enum LofiPaletteName: String, CaseIterable, Identifiable {
    case frost
    case lateNight
    case rainyWindow
    case midnightTape
    case duskCafe
    case sakuraStatic

    var id: Self { self }

    var title: String {
        switch self {
        case .frost: "Frost"
        case .lateNight: "Late night"
        case .rainyWindow: "Rainy window"
        case .midnightTape: "Midnight tape"
        case .duskCafe: "Dusk cafe"
        case .sakuraStatic: "Sakura static"
        }
    }
}

/// Every palette has the same roles, so a view never picks a raw color.
/// `ink` is the panel floor (the top of the panel stays pure black to merge with the hardware notch),
/// `accent` marks what to act on, `signal` is reserved for states that need attention, and `positive` and
/// `energy` color healthy readings and power the way a dashboard does (a CPU chart, a battery fill).
struct LofiPalette: Equatable {
    let ink: PaletteColor
    let surface: PaletteColor
    let raised: PaletteColor
    let line: PaletteColor
    let text: PaletteColor
    let muted: PaletteColor
    let accent: PaletteColor
    let signal: PaletteColor
    let positive: PaletteColor
    let energy: PaletteColor

    static func named(_ name: LofiPaletteName) -> LofiPalette {
        switch name {
        case .frost: frost
        case .lateNight: lateNight
        case .rainyWindow: rainyWindow
        case .midnightTape: midnightTape
        case .duskCafe: duskCafe
        case .sakuraStatic: sakuraStatic
        }
    }

    /// CoolNotch's own look and the default: blue-black night, breath-on-glass greys, and a freeze blue
    /// accent. The one warm color is `signal`, so a state that needs attention is the only thing that
    /// does not look cold.
    private static let frost = LofiPalette(
        ink: PaletteColor(hex: 0x070B10), surface: PaletteColor(hex: 0x111820),
        raised: PaletteColor(hex: 0x1B2530), line: PaletteColor(hex: 0x2A3847),
        text: PaletteColor(hex: 0xEAF4FB), muted: PaletteColor(hex: 0x93A7BA),
        accent: PaletteColor(hex: 0x86D6FF), signal: PaletteColor(hex: 0xFF8FA3),
        positive: PaletteColor(hex: 0x7FE6C8), energy: PaletteColor(hex: 0xF2DFA0)
    )

    /// Neutral near-black with a warm amber accent.
    private static let lateNight = LofiPalette(
        ink: PaletteColor(hex: 0x0A0A0C), surface: PaletteColor(hex: 0x18181B),
        raised: PaletteColor(hex: 0x26262A), line: PaletteColor(hex: 0x38383D),
        text: PaletteColor(hex: 0xFFFFFF), muted: PaletteColor(hex: 0xA3A3AB),
        accent: PaletteColor(hex: 0xF5A94E), signal: PaletteColor(hex: 0xFF7A6B),
        positive: PaletteColor(hex: 0x7FE3A4), energy: PaletteColor(hex: 0xF4CB55)
    )

    /// Wet slate and faded teal with a mint accent.
    private static let rainyWindow = LofiPalette(
        ink: PaletteColor(hex: 0x0E1418), surface: PaletteColor(hex: 0x18222A),
        raised: PaletteColor(hex: 0x223039), line: PaletteColor(hex: 0x2E3F4A),
        text: PaletteColor(hex: 0xE6EEF0), muted: PaletteColor(hex: 0x9DB0B8),
        accent: PaletteColor(hex: 0x8FE3C4), signal: PaletteColor(hex: 0xF2B880),
        positive: PaletteColor(hex: 0xA5E89B), energy: PaletteColor(hex: 0xF2D27E)
    )

    private static let midnightTape = LofiPalette(
        ink: PaletteColor(hex: 0x100F1A), surface: PaletteColor(hex: 0x1B1A2B),
        raised: PaletteColor(hex: 0x26243A), line: PaletteColor(hex: 0x34314D),
        text: PaletteColor(hex: 0xF2E9DC), muted: PaletteColor(hex: 0xA9A3B8),
        accent: PaletteColor(hex: 0xF5B08A), signal: PaletteColor(hex: 0xF2D27E),
        positive: PaletteColor(hex: 0x9FE0B0), energy: PaletteColor(hex: 0xF2D27E)
    )

    private static let duskCafe = LofiPalette(
        ink: PaletteColor(hex: 0x15100C), surface: PaletteColor(hex: 0x221A14),
        raised: PaletteColor(hex: 0x30251C), line: PaletteColor(hex: 0x433428),
        text: PaletteColor(hex: 0xF3E7D3), muted: PaletteColor(hex: 0xB8A68E),
        accent: PaletteColor(hex: 0xE8935A), signal: PaletteColor(hex: 0xF0CD7A),
        positive: PaletteColor(hex: 0xB5D68A), energy: PaletteColor(hex: 0xF0CD7A)
    )

    private static let sakuraStatic = LofiPalette(
        ink: PaletteColor(hex: 0x150E14), surface: PaletteColor(hex: 0x221823),
        raised: PaletteColor(hex: 0x302231), line: PaletteColor(hex: 0x443145),
        text: PaletteColor(hex: 0xF4E6EA), muted: PaletteColor(hex: 0xB9A3B1),
        accent: PaletteColor(hex: 0xF0A6BE), signal: PaletteColor(hex: 0xF2D9A0),
        positive: PaletteColor(hex: 0xA8E0B8), energy: PaletteColor(hex: 0xF2D9A0)
    )
}

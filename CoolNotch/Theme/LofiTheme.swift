import SwiftUI

extension PaletteColor {
    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: 1) }
}

struct LofiTheme: Equatable {
    let palette: LofiPalette
    let showsGrain: Bool

    var ink: Color { palette.ink.color }
    /// A card or inset well.
    var surface: Color { palette.surface.color.opacity(0.55) }
    /// A control at rest.
    var raised: Color { palette.text.color.opacity(0.1) }
    /// A control under the pointer.
    var hover: Color { palette.text.color.opacity(0.17) }
    /// Hairlines, dividers, and a pressed control.
    var line: Color { palette.text.color.opacity(0.13) }
    var text: Color { palette.text.color }
    var muted: Color { palette.muted.color }
    var accent: Color { palette.accent.color }
    /// The tinted fill behind an accent-colored label ("Start Timer", "Add a task").
    var accentWash: Color { palette.accent.color.opacity(0.2) }
    var signal: Color { palette.signal.color }
    var positive: Color { palette.positive.color }
    var energy: Color { palette.energy.color }
    /// Text and icons drawn on top of a solid accent or signal fill.
    var onAccent: Color { palette.ink.color }

    static let fallback = LofiTheme(palette: .named(.frost), showsGrain: true)
}

extension EnvironmentValues {
    @Entry var lofi = LofiTheme.fallback
}

enum LofiFont {
    static func label(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight)
    }

    /// Times, percentages, and counts.
    static func counter(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }

    /// Code-like text only: a tool name, a file path.
    static func code(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// Three radii: a control, a card, and artwork. Generous, because the panel itself is a soft shape.
enum LofiMetric {
    static let controlRadius: CGFloat = 9
    static let cardRadius: CGFloat = 18
    static let artworkRadius: CGFloat = 14
    /// Inner padding of a widget card.
    static let cardInset: CGFloat = 10
    static let gap: CGFloat = 6
}

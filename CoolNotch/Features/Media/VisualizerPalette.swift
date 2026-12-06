import AppKit

/// Two-stop gradients for the visualizer. The equalizer spreads them across its row; the other effects
/// run them bottom to top.
enum VisualizerPalette {
    /// Used when "color effects from artwork" is off or no artwork is loaded yet. The equalizer is plain
    /// text color, like the capsules it is modelled on; the denser effects rise from the theme's quiet
    /// tone to its accent so their rows stay readable.
    static func colors(for palette: LofiPalette, effect: MediaEffect) -> [CGColor] {
        let stops = switch effect {
        case .equalizer: [palette.text, palette.text]
        case .peakBars, .ledMatrix: [palette.muted, palette.accent]
        }
        return stops.map { CGColor(srgbRed: $0.red, green: $0.green, blue: $0.blue, alpha: 1) }
    }

    /// A gradient built around the artwork's color: a deeper, hue-shifted base rising to a light tint,
    /// so even a gray cover produces a visible, lively gradient.
    static func colors(around artworkColor: CGColor) -> [CGColor] {
        guard let color = NSColor(cgColor: artworkColor)?.usingColorSpace(.sRGB) else {
            return [artworkColor, artworkColor]
        }
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)
        let vivid = max(saturation, 0.45)
        let base = NSColor(hue: (hue + 0.92).truncatingRemainder(dividingBy: 1), saturation: min(vivid * 1.15, 1),
                           brightness: 0.85, alpha: 1)
        let highlight = NSColor(hue: hue, saturation: vivid * 0.55, brightness: 1, alpha: 1)
        return [base.cgColor, highlight.cgColor]
    }

    /// A color between `start` and `end` in sRGB; `fraction` 0 is `start`, 1 is `end`.
    static func mix(_ start: CGColor, _ end: CGColor, fraction: CGFloat) -> CGColor {
        guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB),
              let from = start.converted(to: sRGB, intent: .defaultIntent, options: nil)?.components,
              let to = end.converted(to: sRGB, intent: .defaultIntent, options: nil)?.components,
              from.count == 4, to.count == 4 else { return start }
        let mixed = zip(from, to).map { $0 + ($1 - $0) * fraction }
        return CGColor(srgbRed: mixed[0], green: mixed[1], blue: mixed[2], alpha: mixed[3])
    }
}

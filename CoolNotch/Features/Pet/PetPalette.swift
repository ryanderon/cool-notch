import CoreGraphics

struct PetRGB: Equatable, Hashable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    init(hex: UInt32) {
        red = UInt8((hex >> 16) & 0xFF)
        green = UInt8((hex >> 8) & 0xFF)
        blue = UInt8(hex & 0xFF)
    }

    init(_ color: PaletteColor) {
        red = UInt8((color.red * 255).rounded())
        green = UInt8((color.green * 255).rounded())
        blue = UInt8((color.blue * 255).rounded())
    }

    private init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var cgColor: CGColor {
        CGColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }

    func distanceSquared(red otherRed: Int, green otherGreen: Int, blue otherBlue: Int) -> Int {
        let deltaRed = Int(red) - otherRed
        let deltaGreen = Int(green) - otherGreen
        let deltaBlue = Int(blue) - otherBlue
        return deltaRed * deltaRed + deltaGreen * deltaGreen + deltaBlue * deltaBlue
    }

    /// `fraction` 0 keeps this color, 1 gives `other`.
    func mixed(with other: PetRGB, fraction: Double) -> PetRGB {
        func mix(_ start: UInt8, _ end: UInt8) -> UInt8 {
            UInt8((Double(start) + (Double(end) - Double(start)) * fraction).rounded())
        }
        return PetRGB(red: mix(red, other.red), green: mix(green, other.green), blue: mix(blue, other.blue))
    }
}

/// Colors for one species under one lofi palette. Fur keeps its own art colors; everything the pet holds,
/// wears for the app, or thinks (bowl, ball, umbrella, headphones, marks, rain) takes the palette's roles,
/// so the pet changes with the theme. Every drawn pixel snaps to one of `swatches`.
struct PetPalette {
    static let inkRGB = PetRGB(hex: 0x1A1A1F)
    static let blushRGB = PetRGB(hex: 0xFF8C9E)
    static let heartRGB = PetRGB(hex: 0xFF5C78)
    static let foodRGB = PetRGB(hex: 0xB9773A)
    static let whiteRGB = PetRGB(hex: 0xFFFFFF)
    static let goldRGB = PetRGB(hex: 0xFFC83D)
    /// The mouse's pupils and their glint, written as face pixels only.
    static let pupilRGB = PetRGB(hex: 0x000000)
    static let glintRGB = PetRGB(hex: 0x6B6B78)

    static let ink = inkRGB.cgColor
    static let heart = heartRGB.cgColor
    static let food = foodRGB.cgColor
    static let white = whiteRGB.cgColor

    let bodyRGB: PetRGB
    let accentRGB: PetRGB
    let bellyRGB: PetRGB
    let innerRGB: PetRGB
    /// The one-pixel outline around the silhouette.
    let lineRGB: PetRGB

    /// The palette's accent: the bowl, the umbrella, headphone cups, thoughts, and music notes.
    let themeAccentRGB: PetRGB
    /// The palette's signal: the ball, and the mark above a worried pet.
    let themeSignalRGB: PetRGB
    /// The palette's text color: sleep marks, the startled mark, the headphone band.
    let themeTextRGB: PetRGB
    /// The palette's muted color stands in for water: tears, sweat, and rain.
    let themeWaterRGB: PetRGB

    init(_ species: PetType, lofi: LofiPalette) {
        themeAccentRGB = PetRGB(lofi.accent)
        themeSignalRGB = PetRGB(lofi.signal)
        themeTextRGB = PetRGB(lofi.text)
        themeWaterRGB = PetRGB(lofi.muted)
        let colors = Self.furColors(of: species, accent: themeAccentRGB)
        bodyRGB = colors[0]
        accentRGB = colors[1]
        bellyRGB = colors[2]
        innerRGB = colors[3]
        lineRGB = colors[4]
    }

    /// Body, accent, belly, inner, outline. The blob is made of the palette's accent, and the dark mouse is
    /// outlined in it so it stays visible on the black notch.
    private static func furColors(of species: PetType, accent: PetRGB) -> [PetRGB] {
        let black = PetRGB(hex: 0x000000)
        let hexes: [UInt32]
        switch species {
        case .cat: hexes = [0xFAA145, 0xD97329, 0xFDD7AE, 0xFF9FB0, 0x6E3510]
        case .dog: hexes = [0xCC9E6E, 0x855C3D, 0xF1E1CD, 0x855C3D, 0x3F2716]
        case .bunny: hexes = [0xECE6F3, 0xC3B3DE, 0xFFFFFF, 0xFF9FB0, 0x5E4E7E]
        case .duck: hexes = [0xFFD35C, 0xF28C28, 0xFFEDB3, 0xE8B038, 0x7E4A0E]
        case .blob:
            let shade = accent.mixed(with: black, fraction: 0.24)
            let belly = accent.mixed(with: whiteRGB, fraction: 0.55)
            return [accent, shade, belly, shade, accent.mixed(with: black, fraction: 0.62)]
        case .mouse:
            return [PetRGB(hex: 0x2A2A31), PetRGB(hex: 0xFFB3C1), PetRGB(hex: 0x3C3C46), PetRGB(hex: 0xFF9FB0), accent]
        }
        return hexes.map { PetRGB(hex: $0) }
    }

    var body: CGColor { bodyRGB.cgColor }
    var accent: CGColor { accentRGB.cgColor }
    var belly: CGColor { bellyRGB.cgColor }
    var inner: CGColor { innerRGB.cgColor }
    var themeAccent: CGColor { themeAccentRGB.cgColor }
    var themeSignal: CGColor { themeSignalRGB.cgColor }
    var themeText: CGColor { themeTextRGB.cgColor }
    var themeWater: CGColor { themeWaterRGB.cgColor }

    /// What the pixel pass may snap a drawn pixel to. The palette's colors join only when a prop is in the
    /// frame, so the edges of plain fur never shift toward a theme color and a pet at rest looks the same
    /// under every palette.
    func swatches(for pose: PetPose) -> [PetRGB] {
        let art = [bodyRGB, accentRGB, bellyRGB, innerRGB, Self.inkRGB, Self.blushRGB, Self.heartRGB, Self.foodRGB,
                   Self.whiteRGB, Self.goldRGB]
        return pose.props.isEmpty ? art : art + [themeAccentRGB, themeSignalRGB, themeTextRGB, themeWaterRGB]
    }
}

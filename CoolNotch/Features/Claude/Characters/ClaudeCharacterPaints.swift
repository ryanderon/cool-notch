import Foundation

/// The colors one character is drawn with under one lofi palette. Every color comes from the palette's
/// roles, so a character restyles with the theme like everything else in the notch. `signal` is never a
/// coat: it stays reserved for the mark of a character that needs the user.
struct ClaudeCharacterPaints: Equatable {
    let coat: PetRGB
    /// The one-pixel outline, a deep shade of the coat.
    let line: PetRGB
    let blush: PetRGB
    /// Pupils and the edge around what a character holds.
    let ink: PetRGB
    /// Glints, the antenna tip, the cap, and anything paper-white.
    let light: PetRGB
    let quiet: PetRGB
    let screen: PetRGB
    let accent: PetRGB
    let signal: PetRGB
    let positive: PetRGB
    let energy: PetRGB

    init(coat: ClaudeCharacterLook.Coat, palette: LofiPalette) {
        ink = PetRGB(palette.ink)
        light = PetRGB(palette.text)
        quiet = PetRGB(palette.muted)
        screen = PetRGB(palette.raised)
        accent = PetRGB(palette.accent)
        signal = PetRGB(palette.signal)
        positive = PetRGB(palette.positive)
        energy = PetRGB(palette.energy)
        self.coat = switch coat {
        case .accent: accent
        case .positive: positive
        case .energy: energy
        case .glacier: accent.mixed(with: positive, fraction: 0.5)
        case .mist: accent.mixed(with: light, fraction: 0.55)
        case .meadow: positive.mixed(with: energy, fraction: 0.5)
        }
        line = self.coat.mixed(with: ink, fraction: 0.62)
        blush = self.coat.mixed(with: light, fraction: 0.5)
    }
}

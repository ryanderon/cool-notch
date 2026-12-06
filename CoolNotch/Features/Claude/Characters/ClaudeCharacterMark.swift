import Foundation

/// What is drawn around a character to say what it is doing: a tool in its hand, or a sign beside its head.
enum ClaudeCharacterMark: Equatable {
    case tool(ClaudeToolKind, isSecondBeat: Bool)
    case alert
    case question
    case check
    case sleep

    func pixels(paints: ClaudeCharacterPaints) -> [PetPixelRect] {
        switch self {
        case .tool(let kind, let isSecondBeat):
            Self.tool(kind, isSecondBeat: isSecondBeat, paints: paints)
        case .alert:
            Self.dots([(1, 3), (1, 4), (1, 5), (1, 7)], color: paints.signal)
        case .question:
            Self.dots([(0, 3), (1, 2), (2, 3), (2, 4), (1, 5), (1, 7)], color: paints.accent)
        case .check:
            Self.dots([(0, 3), (1, 4), (2, 3), (3, 2)], color: paints.positive)
        case .sleep:
            Self.dots([(12, 1), (13, 1), (14, 1), (13, 2), (12, 3), (13, 3), (14, 3)], color: paints.quiet)
        }
    }

    /// Held at the lower right, clear of the eyes, with a dark edge so it reads against any coat.
    /// The two beats alternate with the bob, which is all the motion a working character has.
    private static func tool(_ kind: ClaudeToolKind, isSecondBeat: Bool, paints: ClaudeCharacterPaints) -> [PetPixelRect] {
        switch kind {
        case .thinking:
            return dots(isSecondBeat ? [(12, 3), (14, 2)] : [(12, 3)], color: paints.quiet)
        case .terminal:
            let screen = [PetPixelRect(x: 12, y: 11, width: 4, height: 3, color: paints.screen)]
            let prompt = dots([(13, 12)], color: paints.accent)
            let cursor = isSecondBeat ? dots([(14, 12)], color: paints.light) : []
            return screen.outlined(with: paints.ink) + prompt + cursor
        case .writing:
            let shift = isSecondBeat ? 1 : 0
            let shaft = dots([(15 - shift, 9), (14 - shift, 10), (13 - shift, 11)], color: paints.energy)
            return (shaft + dots([(12 - shift, 12)], color: paints.light)).outlined(with: paints.ink)
        case .reading:
            let lift = isSecondBeat ? 1 : 0
            let ring = dots([(14, 10 - lift), (13, 11 - lift), (15, 11 - lift), (14, 12 - lift)], color: paints.light)
            return (ring + dots([(12, 13 - lift)], color: paints.energy)).outlined(with: paints.ink)
        case .web:
            let globe = [PetPixelRect(x: 12, y: 10, width: 3, height: 3, color: paints.accent)]
            let line = isSecondBeat
                ? PetPixelRect(x: 12, y: 11, width: 3, height: 1, color: paints.light)
                : PetPixelRect(x: 13, y: 10, width: 1, height: 3, color: paints.light)
            return globe.outlined(with: paints.ink) + [line]
        case .delegating:
            return spark(isSecondBeat: isSecondBeat, color: paints.energy).outlined(with: paints.ink)
        case .other:
            return spark(isSecondBeat: isSecondBeat, color: paints.light).outlined(with: paints.ink)
        }
    }

    /// A plus that turns into a cross: something is being set in motion.
    private static func spark(isSecondBeat: Bool, color: PetRGB) -> [PetPixelRect] {
        isSecondBeat
            ? dots([(12, 10), (14, 10), (13, 11), (12, 12), (14, 12)], color: color)
            : dots([(13, 10), (12, 11), (13, 11), (14, 11), (13, 12)], color: color)
    }

    private static func dots(_ points: [(Int, Int)], color: PetRGB) -> [PetPixelRect] {
        points.map { PetPixelRect(x: $0.0, y: $0.1, width: 1, height: 1, color: color) }
    }
}

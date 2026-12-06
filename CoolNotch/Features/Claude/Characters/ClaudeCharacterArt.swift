import Foundation

/// Draws an agent as 16 x 16 pixel art (original art): a round little body with two eyes, a crest that
/// tells agents apart, and whatever it is holding or signalling. Pure: a look, a pose, and a palette go
/// in and frames come out, so the art is testable and nothing is drawn per frame on screen.
enum ClaudeCharacterArt {
    static let side = 16
    /// Slow on purpose: a working agent bobs twice a second.
    static let framesPerSecond = 4.0
    /// Eight frames, so a working agent blinks once every two seconds instead of on every bob.
    private static let workingFrameCount = 8

    static func frames(for look: ClaudeCharacterLook, pose: ClaudeCharacterPose, palette: LofiPalette) -> [PetPixelGrid] {
        let paints = ClaudeCharacterPaints(coat: look.coat, palette: palette)
        return steps(of: pose).map { grid(look: look, step: $0, paints: paints) }
    }

    /// One frame of a pose, before any color: how the body sits and what is drawn around it.
    struct Step: Equatable {
        enum Eyes {
            case open
            /// A low line: asleep, or a blink.
            case shut
            /// Two carets: smiling.
            case happy
        }

        enum Arm {
            case raised
            case waving
        }

        var isDipped = false
        var eyes = Eyes.open
        var arm: Arm?
        var isSmiling = false
        var mark: ClaudeCharacterMark?
    }

    static func steps(of pose: ClaudeCharacterPose) -> [Step] {
        switch pose {
        case .resting:
            [Step(eyes: .shut, mark: .sleep)]
        case .working(let kind):
            (0..<workingFrameCount).map { index in
                Step(isDipped: index.isMultiple(of: 2) == false, eyes: index == 6 ? .shut : .open,
                     mark: .tool(kind, isSecondBeat: index.isMultiple(of: 2) == false))
            }
        case .asking:
            [Step(arm: .raised, mark: .alert), Step(arm: .waving, mark: .alert)]
        case .waiting:
            [Step(mark: .question)]
        case .done:
            [Step(eyes: .happy, isSmiling: true, mark: .check)]
        }
    }

    private static func grid(look: ClaudeCharacterLook, step: Step, paints: ClaudeCharacterPaints) -> PetPixelGrid {
        let dip = step.isDipped ? 1 : 0
        var grid = PetPixelGrid(width: side, height: side, pixels: Array(repeating: nil, count: side * side))
        grid.paint(silhouette(crest: look.crest, arm: step.arm, dip: dip, coat: paints.coat))
        grid.outline(with: paints.line)
        grid.paint(face(of: step, dip: dip, paints: paints))
        grid.paint(crestDetails(look.crest, dip: dip, paints: paints))
        if let mark = step.mark {
            grid.paint(mark.pixels(paints: paints))
        }
        return grid
    }

    /// Everything that is coat-colored. The outline is grown around it afterwards, so a crest or a raised
    /// arm gets its edge for free. A dipped body sinks one pixel onto its legs, which reads as a squash.
    private static func silhouette(
        crest: ClaudeCharacterLook.Crest,
        arm: Step.Arm?,
        dip: Int,
        coat: PetRGB
    ) -> [PetPixelRect] {
        var rects = [
            PetPixelRect(x: 5, y: 5 + dip, width: 6, height: 1, color: coat),
            PetPixelRect(x: 4, y: 6 + dip, width: 8, height: 7, color: coat),
            PetPixelRect(x: 5, y: 13, width: 2, height: 1, color: coat),
            PetPixelRect(x: 9, y: 13, width: 2, height: 1, color: coat)
        ]
        switch crest {
        case .ears:
            rects.append(PetPixelRect(x: 4, y: 4 + dip, width: 2, height: 1, color: coat))
            rects.append(PetPixelRect(x: 10, y: 4 + dip, width: 2, height: 1, color: coat))
        case .tuft:
            rects.append(PetPixelRect(x: 7, y: 4 + dip, width: 2, height: 1, color: coat))
            rects.append(PetPixelRect(x: 8, y: 3 + dip, width: 1, height: 1, color: coat))
        case .antenna, .cap, .bare:
            break
        }
        switch arm {
        case .raised?:
            rects.append(PetPixelRect(x: 12, y: 8, width: 1, height: 1, color: coat))
            rects.append(PetPixelRect(x: 13, y: 6, width: 1, height: 2, color: coat))
        case .waving?:
            rects.append(PetPixelRect(x: 12, y: 8, width: 1, height: 1, color: coat))
            rects.append(PetPixelRect(x: 13, y: 7, width: 1, height: 1, color: coat))
            rects.append(PetPixelRect(x: 14, y: 6, width: 1, height: 1, color: coat))
        case nil:
            break
        }
        return rects
    }

    private static func face(of step: Step, dip: Int, paints: ClaudeCharacterPaints) -> [PetPixelRect] {
        var rects = [
            PetPixelRect(x: 4, y: 10 + dip, width: 1, height: 1, color: paints.blush),
            PetPixelRect(x: 11, y: 10 + dip, width: 1, height: 1, color: paints.blush)
        ]
        for eyeX in [5, 9] {
            switch step.eyes {
            case .open:
                rects.append(PetPixelRect(x: eyeX, y: 8 + dip, width: 2, height: 2, color: paints.ink))
                rects.append(PetPixelRect(x: eyeX, y: 8 + dip, width: 1, height: 1, color: paints.light))
            case .shut:
                rects.append(PetPixelRect(x: eyeX, y: 9 + dip, width: 2, height: 1, color: paints.ink))
            case .happy:
                // A caret three pixels wide, reaching toward the cheek: "^ ^".
                let left = eyeX == 5 ? 4 : 9
                rects.append(PetPixelRect(x: left, y: 9 + dip, width: 1, height: 1, color: paints.ink))
                rects.append(PetPixelRect(x: left + 1, y: 8 + dip, width: 1, height: 1, color: paints.ink))
                rects.append(PetPixelRect(x: left + 2, y: 9 + dip, width: 1, height: 1, color: paints.ink))
            }
        }
        if step.isSmiling {
            rects.append(PetPixelRect(x: 7, y: 10 + dip, width: 2, height: 1, color: paints.ink))
        }
        return rects
    }

    /// Crest parts that are not coat-colored, painted over the finished outline.
    private static func crestDetails(
        _ crest: ClaudeCharacterLook.Crest,
        dip: Int,
        paints: ClaudeCharacterPaints
    ) -> [PetPixelRect] {
        switch crest {
        case .antenna:
            [
                PetPixelRect(x: 8, y: 3 + dip, width: 1, height: 1, color: paints.line),
                PetPixelRect(x: 8, y: 2 + dip, width: 1, height: 1, color: paints.light)
            ]
        case .cap:
            [
                PetPixelRect(x: 5, y: 5 + dip, width: 6, height: 1, color: paints.light),
                PetPixelRect(x: 4, y: 6 + dip, width: 10, height: 1, color: paints.light)
            ]
        case .ears, .tuft, .bare:
            []
        }
    }
}

import Foundation

enum EyeCurves {
    /// How much a sleeping Pill eye dims.
    static let asleepDimming: CGFloat = 0.55

    /// Close over 70 ms, hold 30 ms, open over 110 ms.
    static func blink(_ time: CGFloat, startingAt start: CGFloat) -> CGFloat {
        let elapsed = time - start
        if elapsed < 0 { return 0 }
        if elapsed < 0.07 { return elapsed / 0.07 }
        if elapsed < 0.1 { return 1 }
        if elapsed < 0.21 { return 1 - (elapsed - 0.1) / 0.11 }
        return 0
    }

    /// Smoothstep from 0 at `start` to 1 at `end`.
    static func segment(_ time: CGFloat, from start: CGFloat, to end: CGFloat) -> CGFloat {
        let progress = min(max((time - start) / (end - start), 0), 1)
        return progress * progress * (3 - 2 * progress)
    }

    static func fraction(_ value: CGFloat) -> CGFloat {
        value - value.rounded(.down)
    }
}

/// Samples an expression into evenly spaced frames for a Core Animation keyframe animation, so the render
/// server plays it without per-frame main-thread work.
enum EyeTimeline {
    static let framesPerSecond: Double = 30
    static let blendDuration: TimeInterval = 0.15

    static func frameCount(of expression: EyeExpression) -> Int {
        Int((expression.duration * framesPerSecond).rounded(.up)) + 1
    }

    static func frames(of expression: EyeExpression, side: EyeSide, resting: EyeAppearance) -> [EyeAppearance] {
        (0..<frameCount(of: expression)).map { index in
            let time = Double(index) / framesPerSecond
            let look = expression.appearance(at: time, side: side, resting: resting)
            let fadeIn = expression.blendsIn ? time / blendDuration : 1
            let fadeOut = expression.blendsOut ? (expression.duration - time) / blendDuration : 1
            let fraction = min(max(min(fadeIn, fadeOut), 0), 1)
            return fraction < 1 ? resting.blended(toward: look, fraction: CGFloat(fraction)) : look
        }
    }

    /// Length of the animation that plays `frames(of:)` at the sampling rate.
    static func animationDuration(of expression: EyeExpression) -> TimeInterval {
        Double(frameCount(of: expression) - 1) / framesPerSecond
    }
}

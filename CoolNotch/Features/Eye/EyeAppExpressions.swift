import Foundation

/// Reactions to what the app and the Mac are doing, in the same y-down units as the other expressions.
extension EyeExpression {
    /// Three darts left and right that die down, with the eyes held wide and the pupils small.
    static func worried(at time: CGFloat) -> EyeAppearance {
        let dart = sin(time / 0.45 * 2 * .pi) * (1 - EyeCurves.segment(time, from: 1.2, to: 1.8))
        return EyeAppearance(gazeX: 0.8 * dart, gazeY: -0.1, scale: 1.1, pupilScale: 0.7, roundness: 0.6)
    }

    /// Heavy lids and two slow blinks: the battery is running low.
    static func tired(at time: CGFloat) -> EyeAppearance {
        let slowBlink = max(EyeCurves.blink(time / 2.5, startingAt: 0.4), EyeCurves.blink(time / 2.5, startingAt: 1.0))
        let lid = max(0.6, slowBlink)
        return EyeAppearance(gazeY: 0.45, lid: lid, stretchY: 0.96, brightness: 1 - 0.35 * lid)
    }
}

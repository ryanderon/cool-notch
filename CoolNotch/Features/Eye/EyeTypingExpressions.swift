import Foundation

/// The typing reactions, in the same y-down units as the other expressions.
extension EyeExpression {
    /// Loops seamlessly every 1.2 s: the sweep is one full sine period.
    static func focused(at time: CGFloat) -> EyeAppearance {
        EyeAppearance(
            gazeX: 0.45 * sin(time / 1.2 * 2 * .pi), gazeY: 0.45,
            lid: 0.38, lowerLid: 0.12, stretchY: 0.96
        )
    }

    /// The two pupils circle in opposite directions and wind down at the end.
    static func dizzy(at time: CGFloat, side: EyeSide) -> EyeAppearance {
        let direction: CGFloat = side == .left ? 1 : -1
        let radius = 0.85 * (1 - EyeCurves.segment(time, from: 1.8, to: 2.4))
        let angle = time * 2.5 * 2 * .pi * direction
        let wobble = 0.05 * sin(time * 10) * radius
        return EyeAppearance(
            gazeX: cos(angle) * radius, gazeY: sin(angle) * radius * 0.8,
            lid: 0.1, stretchX: 1 + wobble, stretchY: 1 - wobble
        )
    }

    /// One eye narrowed, the other wide with a raised lid, both glancing sideways.
    static func skeptical(side: EyeSide) -> EyeAppearance {
        side == .left
            ? EyeAppearance(gazeX: 0.55, gazeY: 0.1, lid: 0.52, lowerLid: 0.18)
            : EyeAppearance(gazeX: 0.55, gazeY: -0.1, lid: 0.08, scale: 1.06)
    }

    /// Down and back up once, with a blink at the bottom.
    static func nod(_ resting: EyeAppearance, at time: CGFloat) -> EyeAppearance {
        var look = resting
        look.bob = 0.14 * sin(.pi * min(time / 0.6, 1))
        look.lid = max(resting.lid, EyeCurves.blink(time, startingAt: 0.18))
        return look
    }

    static func pleased(at time: CGFloat) -> EyeAppearance {
        EyeAppearance(gazeY: -0.15, lid: 0.05, lowerLid: 0.5, scale: 1 + 0.05 * sin(time / 1.2 * 2 * .pi))
    }

    static func glanceDown() -> EyeAppearance {
        EyeAppearance(gazeX: 0.5, gazeY: 0.9, lid: 0.12)
    }

    /// A quick look away, then the lids close; the covered look is held until the password field is left.
    static func coveringEyes(at time: CGFloat) -> EyeAppearance {
        EyeAppearance.covered.blended(
            toward: EyeAppearance(gazeX: -0.6, gazeY: 0.3, lid: 0.2),
            fraction: 1 - EyeCurves.segment(time, from: 0.2, to: 0.6)
        )
    }
}

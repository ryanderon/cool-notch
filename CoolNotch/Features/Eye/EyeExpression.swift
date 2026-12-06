import Foundation

enum EyeSide {
    case left
    case right
}

/// How one eye looks at one moment. Values follow the design reference: y points down, gaze is -1…1 of the
/// style's maximum offset, and `bob` is in units of the eye diameter (negative is up). Renderers flip y.
struct EyeAppearance: Equatable {
    var gazeX: CGFloat = 0
    var gazeY: CGFloat = 0
    /// Top-lid coverage, 0 (open) to 1 (closed).
    var lid: CGFloat = 0
    /// Bottom-lid coverage, used for happy and music.
    var lowerLid: CGFloat = 0
    var scale: CGFloat = 1
    var stretchX: CGFloat = 1
    var stretchY: CGFloat = 1
    var bob: CGFloat = 0
    var pupilScale: CGFloat = 1
    /// Pill only: 0 is a capsule, 1 is nearly a circle.
    var roundness: CGFloat = 0
    /// Pill only: the per-eye beat level while the eyes pulse to music; nil otherwise.
    var beat: CGFloat?
    /// Pill only: a flat top edge, for bored.
    var isFlatTop = false
    /// Pill only: `>` `<` chevrons, for poke.
    var showsChevrons = false
    var brightness: CGFloat = 1

    /// Closed and dimmed, looking slightly down: where the sleepy expression ends.
    static let asleep = EyeAppearance(gazeY: 0.55, lid: 1, brightness: 1 - EyeCurves.asleepDimming)

    /// Closed and turned away while a password is being typed: "I'm not looking."
    static let covered = EyeAppearance(gazeX: -0.6, gazeY: 0.3, lid: 1, lowerLid: 0.3, brightness: 0.35)

    /// Continuous values are interpolated; on/off shapes switch halfway.
    func blended(toward target: EyeAppearance, fraction: CGFloat) -> EyeAppearance {
        func mix(_ start: CGFloat, _ end: CGFloat) -> CGFloat { start + (end - start) * fraction }
        let discrete = fraction < 0.5 ? self : target
        return EyeAppearance(
            gazeX: mix(gazeX, target.gazeX), gazeY: mix(gazeY, target.gazeY),
            lid: mix(lid, target.lid), lowerLid: mix(lowerLid, target.lowerLid),
            scale: mix(scale, target.scale), stretchX: mix(stretchX, target.stretchX),
            stretchY: mix(stretchY, target.stretchY), bob: mix(bob, target.bob),
            pupilScale: mix(pupilScale, target.pupilScale), roundness: mix(roundness, target.roundness),
            beat: discrete.beat, isFlatTop: discrete.isFlatTop, showsChevrons: discrete.showsChevrons,
            brightness: mix(brightness, target.brightness)
        )
    }
}

/// A short performance played over the resting look (cursor following). Pure functions of time, ported from
/// the design reference so both eye styles share one timing.
enum EyeExpression: Equatable {
    case blink
    case doubleBlink
    /// Lids lifting after the eyes were asleep.
    case wake
    case sleepy
    case happy
    case surprised
    case music
    case poke
    case bored
    /// Heavy lids and slow blinks: the battery is running low.
    case tired
    /// Typing fast: narrowed eyes sweeping left and right, as if reading along. Loops while the sprint lasts.
    case focused
    /// After a long typing sprint: pupils spinning in opposite directions.
    case dizzy
    /// After a run of backspaces: one brow up, one eye narrowed.
    case skeptical
    /// Enter: a quick approving nod.
    case nod
    /// Save: a short, satisfied smile.
    case pleased
    /// Copy or paste: a glance down toward the nook's clipboard.
    case glanceDown
    /// A password field is focused: the eyes look away and close until it isn't.
    case coverEyes
    /// Something needs the user (Claude asks for permission, a timer ended): wide eyes darting side to side.
    case worried

    var duration: TimeInterval {
        switch self {
        case .blink: 0.21
        case .doubleBlink: 0.49
        case .wake: 0.25
        case .sleepy: 4.6
        case .happy: 3.2
        case .surprised: 2.4
        case .music: 2
        case .poke: 2.2
        case .bored: 5.2
        case .tired: 3.4
        case .focused: 1.2
        case .dizzy: 2.4
        case .skeptical: 1.8
        case .nod: 0.6
        case .pleased: 1.2
        case .glanceDown: 0.9
        case .coverEyes: 0.6
        case .worried: 1.8
        }
    }

    var isBlink: Bool { self == .blink || self == .doubleBlink }

    /// Music loops for as long as it plays; everything else plays once and returns to the resting look.
    var repeats: Bool { self == .music || self == .focused }

    /// Expressions that start away from the resting look fade in from it.
    var blendsIn: Bool {
        switch self {
        case .blink, .doubleBlink, .wake, .music, .focused, .nod: false
        case .sleepy, .happy, .surprised, .poke, .bored, .tired, .dizzy, .skeptical, .pleased, .glanceDown, .coverEyes,
             .worried: true
        }
    }

    /// Sleepy ends on the asleep look, which becomes the new resting look, so it needs no fade out.
    var blendsOut: Bool { blendsIn && self != .sleepy && self != .coverEyes }

    func appearance(at time: TimeInterval, side: EyeSide, resting: EyeAppearance) -> EyeAppearance {
        let time = CGFloat(time)
        switch self {
        case .blink: return Self.blinking(resting, lid: EyeCurves.blink(time, startingAt: 0))
        case .doubleBlink:
            let lid = max(EyeCurves.blink(time, startingAt: 0), EyeCurves.blink(time, startingAt: 0.28))
            return Self.blinking(resting, lid: lid)
        case .wake: return Self.waking(resting, at: time)
        case .sleepy: return Self.sleepy(at: time)
        case .happy: return Self.happy(at: time)
        case .surprised: return Self.surprised(at: time)
        case .music: return Self.music(at: time, side: side)
        case .poke: return Self.poke(at: time)
        case .bored: return Self.bored(at: time)
        case .tired: return Self.tired(at: time)
        case .focused: return Self.focused(at: time)
        case .dizzy: return Self.dizzy(at: time, side: side)
        case .skeptical: return Self.skeptical(side: side)
        case .nod: return Self.nod(resting, at: time)
        case .pleased: return Self.pleased(at: time)
        case .glanceDown: return Self.glanceDown()
        case .coverEyes: return Self.coveringEyes(at: time)
        case .worried: return Self.worried(at: time)
        }
    }

    private static func blinking(_ resting: EyeAppearance, lid: CGFloat) -> EyeAppearance {
        var look = resting
        look.lid = max(resting.lid, lid)
        return look
    }

    private static func waking(_ resting: EyeAppearance, at time: CGFloat) -> EyeAppearance {
        EyeAppearance.asleep.blended(toward: resting, fraction: EyeCurves.segment(time, from: 0, to: 0.25))
    }

    /// Nodding off: lids sink, jolt back up once, then close for good.
    private static func sleepy(at time: CGFloat) -> EyeAppearance {
        let lid: CGFloat = if time < 2.6 {
            0.45 + 0.4 * EyeCurves.segment(time, from: 0, to: 2.6)
        } else if time < 2.8 {
            0.85 - 0.5 * EyeCurves.segment(time, from: 2.6, to: 2.8)
        } else {
            0.35 + 0.65 * EyeCurves.segment(time, from: 2.8, to: 4.2)
        }
        var look = EyeAppearance(gazeY: 0.55 * lid, lid: lid, brightness: 1 - EyeCurves.asleepDimming * lid)
        if lid > 0.95 {
            look.stretchY = 1 + 0.03 * sin(time * 2.5)
        }
        return look
    }

    private static func happy(at time: CGFloat) -> EyeAppearance {
        EyeAppearance(
            gazeY: -0.2, lid: 0.04, lowerLid: 0.56,
            scale: 1 + 0.04 * sin(time / 1.6 * 2 * .pi),
            bob: -0.05 * abs(sin(time / 0.8 * .pi))
        )
    }

    private static func surprised(at time: CGFloat) -> EyeAppearance {
        let amount: CGFloat = if time < 0.12 {
            1.22 * EyeCurves.segment(time, from: 0, to: 0.12)
        } else if time < 0.3 {
            1.22 - 0.22 * EyeCurves.segment(time, from: 0.12, to: 0.3)
        } else if time < 1.7 {
            1
        } else {
            1 - EyeCurves.segment(time, from: 1.7, to: 2.1)
        }
        let clamped = min(max(amount, 0), 1)
        return EyeAppearance(gazeY: -0.15 * amount, scale: 1 + 0.18 * amount, pupilScale: 1 - 0.45 * clamped, roundness: clamped)
    }

    /// A pulse on every beat at 120 BPM and a glance every two beats; the right eye pulses half a beat later.
    private static func music(at time: CGFloat, side: EyeSide) -> EyeAppearance {
        let beats = time / 0.5
        let pulse = pow(1 - EyeCurves.fraction(beats), 3)
        let offset: CGFloat = side == .left ? 0 : 0.5
        return EyeAppearance(
            gazeX: 0.7 * sin(time * .pi), lid: 0.18, lowerLid: 0.2 * pulse,
            stretchX: 1 + 0.04 * pulse, stretchY: 1 - 0.06 * pulse, bob: -0.09 * pulse,
            beat: pow(1 - EyeCurves.fraction(beats + offset), 2)
        )
    }

    /// Squash, then a damped spring; the pupil spins out and settles.
    private static func poke(at time: CGFloat) -> EyeAppearance {
        let settle = max(0, time - 0.06)
        let amplitude = time < 0.06 ? time / 0.06 : exp(-6 * settle) * cos(16 * settle)
        let spin = time < 0.06 ? 0 : exp(-2.5 * settle)
        return EyeAppearance(
            gazeX: cos(settle * 14) * spin, gazeY: sin(settle * 14) * spin * 0.8,
            stretchX: 1 + 0.2 * amplitude, stretchY: 1 - 0.45 * amplitude,
            showsChevrons: time < 1
        )
    }

    /// Half-closed eyes looking left, then right, then back, with a blink at the end.
    private static func bored(at time: CGFloat) -> EyeAppearance {
        let gaze: CGFloat = if time < 0.3 {
            0
        } else if time < 0.7 {
            -EyeCurves.segment(time, from: 0.3, to: 0.7)
        } else if time < 2.1 {
            -1
        } else if time < 2.6 {
            -1 + 2 * EyeCurves.segment(time, from: 2.1, to: 2.6)
        } else if time < 4 {
            1
        } else {
            1 - EyeCurves.segment(time, from: 4, to: 4.4)
        }
        return EyeAppearance(
            gazeX: gaze, gazeY: 0.2 * abs(gaze),
            lid: max(0.42, EyeCurves.blink(time, startingAt: 4.6)),
            isFlatTop: true
        )
    }
}

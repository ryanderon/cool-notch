import Foundation

/// How one capsule of the equalizer moves. It breathes around `rest` with two overlapping swings: a slow
/// one and a quick ripple on top. Heights are fractions of the bar's travel (0 is a dot, 1 is full height).
struct EqualizerBar: Equatable {
    let rest: Double
    let swing: Double
    let swingPeriod: TimeInterval
    let ripple: Double
    let ripplePeriod: TimeInterval

    var lowest: Double { rest - swing - ripple }
    var highest: Double { rest + swing + ripple }
}

/// The timing table behind the default media effect. No two bars share a period, and inside a bar the
/// two periods do not divide each other, so neighbours drift in and out of step instead of marching.
enum EqualizerRhythm {
    static let bars = [
        EqualizerBar(rest: 0.50, swing: 0.30, swingPeriod: 0.86, ripple: 0.14, ripplePeriod: 0.37),
        EqualizerBar(rest: 0.58, swing: 0.28, swingPeriod: 0.62, ripple: 0.12, ripplePeriod: 0.29),
        EqualizerBar(rest: 0.42, swing: 0.26, swingPeriod: 0.74, ripple: 0.14, ripplePeriod: 0.43),
        EqualizerBar(rest: 0.52, swing: 0.30, swingPeriod: 0.58, ripple: 0.12, ripplePeriod: 0.33),
        EqualizerBar(rest: 0.40, swing: 0.24, swingPeriod: 0.92, ripple: 0.14, ripplePeriod: 0.41),
        EqualizerBar(rest: 0.48, swing: 0.28, swingPeriod: 0.68, ripple: 0.12, ripplePeriod: 0.31)
    ]

    /// Neighbours start in opposite directions, so the row never rises as one block when playback resumes.
    static func startsRising(barAt index: Int) -> Bool {
        index.isMultiple(of: 2)
    }

    /// One full swing as offsets from the resting height. It starts and ends on zero, so the loop can be
    /// laid over a bar at rest without a jump and repeats seamlessly.
    static func swingOffsets(amplitude: Double, startsRising: Bool) -> [Double] {
        let first = startsRising ? amplitude : -amplitude
        return [0, first, 0, -first, 0]
    }
}

/// What a visualizer should be doing right now.
enum VisualizerPose: Equatable {
    /// Music plays and the user can see the notch: the loop runs.
    case looping
    /// Music plays with Reduce Motion on: a fixed pose that still reads as playing.
    case still
    /// Paused, or nobody can see it: nothing runs.
    case resting

    struct Conditions: Equatable {
        let isPlaying: Bool
        let isVisibleToUser: Bool
        let reducesMotion: Bool
    }

    init(_ conditions: Conditions) {
        if !conditions.isPlaying || !conditions.isVisibleToUser {
            self = .resting
        } else {
            self = conditions.reducesMotion ? .still : .looping
        }
    }
}

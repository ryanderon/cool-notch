import CoreGraphics
import Foundation

/// Poses for the moments the pet shares with the rest of the app: Claude working, Claude waiting, a session
/// finishing, music, and rain in the nook. The notch is up and to the left of the pet's wing, so that is
/// where it looks.
extension PetMotion {
    private static let towardNotch = CGVector(dx: -glanceReach, dy: -glanceReach)

    /// Sitting still with its eyes on the notch; a thought grows one bubble at a time, then starts over.
    static func watch(at time: CGFloat) -> PetPose {
        var pose = breathing(at: time)
        pose.look = towardNotch
        pose.ear = -0.1
        let bubbles = Int((modulo(time, 2.4) / 0.6).rounded(.down))
        if bubbles > 0 {
            pose.overlays = [.thoughtTrail(count: bubbles)]
        }
        return pose
    }

    /// Hunched, wide-eyed, shivering for a moment, with a mark that blinks and a drop of sweat.
    static func worried(at time: CGFloat) -> PetPose {
        let progress = modulo(time, 1.6) / 1.6
        var pose = PetPose(stretchX: 1.03, stretchY: 0.95, ear: 0.35, tail: -0.5, eyes: .wide, mouth: .frown,
                           look: CGVector(dx: -glanceReach, dy: 0), blush: 0)
        let frame = Int((time * PetAnimation.framesPerSecond).rounded())
        if progress < 0.3 && !frame.isMultiple(of: 2) {
            pose.x += 1
        }
        pose.overlays = [.sweat(fall: progress)]
        if progress < 0.65 {
            pose.overlays.append(.worryMark)
        }
        return pose
    }

    /// One hop per half second: up with an open smile, down with a small squash.
    static func cheer(at time: CGFloat) -> PetPose {
        let hop = modulo(time, 0.5) / 0.5
        let height = hop < 0.7 ? sin(.pi * hop / 0.7) : 0
        let squash = hop < 0.7 ? 0 : sin(.pi * (hop - 0.7) / 0.3)
        var pose = PetPose(dy: -5 * height, eyes: .happy, mouth: height > 0.5 ? .open : .smile, blush: 1)
        pose.stretchY = 1 + 0.06 * height - 0.08 * squash
        pose.stretchX = 1 - 0.04 * height + 0.05 * squash
        pose.ear = -0.2 * height
        pose.wing = -0.6 * height
        pose.tail = 0.5 * sin(hop * 2 * .pi)
        return pose
    }

    /// A nod on every beat at 120 BPM, swaying to the other side each time; a note drifts up once a second.
    static func groove(at time: CGFloat) -> PetPose {
        let beats = time / 0.5
        let pulse = pow(1 - (beats - beats.rounded(.down)), 2)
        let sway: CGFloat = Int(beats.rounded(.down)).isMultiple(of: 2) ? 1 : -1
        var pose = PetPose(rotation: 0.07 * sway * pulse, stretchX: 1 + 0.04 * pulse, stretchY: 1 - 0.07 * pulse)
        pose.eyes = .happy
        pose.ear = 0.12 * pulse
        pose.tail = 0.4 * sin(time * 2 * .pi)
        pose.overlays = [.headphones]
        let rise = modulo(time, 1)
        if rise < 0.75 {
            pose.overlays.append(.musicNote(rise: rise / 0.75))
        }
        return pose
    }

    /// Idle breathing with content eyes under an umbrella; three falls of rain fit one breath. The ears
    /// relax outward, which also keeps a bunny's from poking through the dome.
    static func rainyIdle(at time: CGFloat) -> PetPose {
        var pose = breathing(at: time)
        pose.eyes = .happy
        pose.ear += 0.4
        pose.props = [.umbrella]
        pose.overlays = [.rain(phase: modulo(time, 0.8) / 0.8)]
        return pose
    }
}

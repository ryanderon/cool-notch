import CoreGraphics
import Foundation

/// Keyframes for each pet animation, ported from the design reference. Canvas coordinates are y-down.
enum PetMotion {
    static let center = PetSpriteRenderer.canvasSize / 2
    static let ground = PetSpriteRenderer.groundY

    /// The face is whole pixels: a look this far moves both eyes exactly one pixel, where a shorter one moved
    /// only the eye that happened to sit nearer a pixel edge.
    static let glanceReach = 1 / PetFaceDrawing.lookTravel

    /// Breathing, a blink every 4.8 s, and a glance forward every 9.6 s.
    static func idle(at time: CGFloat) -> PetPose {
        var pose = breathing(at: time)
        let glance = modulo(time, 9.6)
        if glance > 6 && glance < 7.5 {
            pose.look = CGVector(dx: glanceReach, dy: 0)
        }
        return pose
    }

    /// One 0.4 s step cycle in place; the notch moves the sprite itself.
    static func walk(at time: CGFloat, species: PetType) -> PetPose {
        let phase = time / 0.4 * 2 * .pi
        var pose = PetPose()
        pose.dy = -1.1 * abs(sin(phase))
        pose.rotation = 0.07 * sin(phase)
        pose.steps = [1.6 * cos(phase), -1.6 * cos(phase)]
        pose.lifts = [max(0, sin(phase)) * 1.3, max(0, -sin(phase)) * 1.3]
        pose.tail = 0.35 * sin(phase)
        pose.ear = 0.1 * sin(phase * 2)
        pose.wing = 0.25 * sin(phase * 2)
        if species == .blob {
            pose.stretchY = 1 + 0.07 * sin(phase * 2)
            pose.stretchX = 1 - 0.05 * sin(phase * 2)
            pose.dy = -1.6 * abs(sin(phase))
            pose.rotation = 0.04 * sin(phase)
        }
        return pose
    }

    /// Facing a bowl, dipping in to eat; crumbs hop out while it chews.
    static func eat(at time: CGFloat) -> PetPose {
        let progress = modulo(time, 0.9) / 0.9
        let dip: CGFloat = progress < 0.35 ? segment(progress, 0, 0.35) : progress < 0.7 ? 1 : 1 - segment(progress, 0.7, 1)
        var pose = PetPose(x: center + 5, isFacingLeft: true)
        pose.rotation = 0.24 * dip
        pose.dy = 0.6 * dip
        pose.eyes = .happy
        let isChewOpen = !Int((time / 0.11).rounded(.down)).isMultiple(of: 2)
        pose.mouth = dip > 0.7 && isChewOpen ? .open : .smile
        pose.tail = 0.4 * sin(time * 9)
        pose.ear = -0.08 * dip
        let bowlX = pose.x - 13
        pose.props = [.bowl(CGPoint(x: bowlX, y: ground))]
        if progress > 0.45 && progress < 0.85 {
            let hop = (progress - 0.45) / 0.4
            pose.props.append(.crumb(CGPoint(x: bowlX + 1 - 3 * hop, y: 24 - 5 * sin(hop * .pi))))
            pose.props.append(.crumb(CGPoint(x: bowlX + 2 + 2.5 * hop, y: 24 - 3.5 * sin(hop * .pi))))
        }
        return pose
    }

    /// A happy wiggle with two hearts rising in turn.
    static func love(at time: CGFloat, bodyHeight: CGFloat) -> PetPose {
        let progress = modulo(time, 1.4) / 1.4
        let wiggle = sin(progress * 4 * .pi) * (progress < 0.5 ? 1 : 0.35)
        var pose = PetPose(stretchX: 1 - 0.035 * wiggle, stretchY: 1 + 0.06 * wiggle, eyes: .happy, blush: 1)
        pose.rotation = 0.07 * sin(progress * 2 * .pi)
        pose.ear = 0.18 * sin(progress * 4 * .pi)
        pose.tail = 0.5 * sin(time * 6)
        for index in 0..<2 {
            let rise = modulo(time + CGFloat(index) * 0.7, 1.4) / 1.4
            guard rise < 0.85 else { continue }
            let point = CGPoint(
                x: center + (index == 0 ? 8 : -8) + 1.5 * sin(rise * 2 * .pi),
                y: ground - bodyHeight - 2 - 10 * rise
            )
            pose.props.append(.heart(point, scale: 0.55 + 0.45 * segment(rise, 0, 0.25)))
        }
        return pose
    }

    /// Slumped, ears down, with a tear rolling to the ground.
    static func sad(at time: CGFloat, bodyHeight: CGFloat) -> PetPose {
        let phase = time / 3.2 * 2 * .pi
        var pose = PetPose(stretchX: 1.03, stretchY: 0.92 + 0.012 * sin(phase), ear: 0.5, tail: -0.7,
                           eyes: .sad, mouth: .frown, look: CGVector(dx: 0, dy: 0.6), blush: 0.25)
        pose.rotation = 0.03 * sin(phase * 0.5)
        let progress = modulo(time, 3.2) / 3.2
        if progress > 0.2 && progress < 0.8 {
            let fall = (progress - 0.2) / 0.6
            let start = ground - bodyHeight * 0.92 * 0.58 + 2
            let point = CGPoint(x: center - 4.4, y: start + (ground - start) * fall * fall)
            pose.props.append(.tear(point, opacity: 1 - segment(fall, 0.8, 1)))
        }
        return pose
    }

    /// Crouch, jump to head a bouncing ball, and land with a squash.
    static func play(at time: CGFloat, bodyHeight: CGFloat) -> PetPose {
        let progress = modulo(time, 1.1) / 1.1
        let jump = min(max((progress - 0.25) / 0.4, 0), 1)
        let isAirborne = progress > 0.25 && progress < 0.65
        var pose = PetPose(eyes: isAirborne ? .wide : .happy, look: CGVector(dx: 0, dy: -1))
        pose.dy = isAirborne ? -6 * sin(.pi * jump) : 0
        if isAirborne {
            pose.stretchY = 1 + 0.07 * sin(.pi * jump)
            pose.stretchX = 1 - 0.04 * sin(.pi * jump)
        } else {
            let crouch = progress < 0.25 ? segment(progress, 0.08, 0.25)
                : progress < 0.68 ? (progress - 0.65) / 0.03 : 1 - segment(progress, 0.68, 0.85)
            pose.stretchY = 1 - 0.1 * crouch
            pose.stretchX = 1 + 0.06 * crouch
        }
        pose.tail = 0.6 * sin(time * 10)
        pose.ear = isAirborne ? -0.2 : 0.1
        pose.wing = isAirborne ? -0.6 * sin(.pi * jump) : 0
        let headTop = ground + pose.dy - bodyHeight * pose.stretchY
        pose.props = [.ball(CGPoint(x: center + 0.5, y: headTop - 2.6 - 8 * abs(cos(.pi * (progress + 0.05)))))]
        return pose
    }

    /// Moods that were not redesigned keep their earlier poses, drawn through the pixel pipeline.
    static func classic(_ animation: PetAnimation, at time: CGFloat, bodyHeight: CGFloat) -> PetPose {
        let head = CGPoint(x: center + 9, y: ground - bodyHeight - 1)
        switch animation {
        case .hungry:
            return PetPose(eyes: .sad, mouth: .open, props: [.bowl(CGPoint(x: 5, y: ground))])
        case .sleep:
            return PetPose(stretchY: 0.92, eyes: .closed, props: [.sleepMarks(CGPoint(x: head.x - 1, y: head.y - 1))])
        default:
            let isUp = Int((time * 8).rounded(.down)).isMultiple(of: 2)
            return PetPose(dy: isUp ? -3 : -1, eyes: .wide, props: [.alert(head)])
        }
    }

    static func breathing(at time: CGFloat) -> PetPose {
        let phase = time / 2.4 * 2 * .pi
        var pose = PetPose(stretchX: 1 - 0.018 * sin(phase), stretchY: 1 + 0.035 * sin(phase))
        pose.ear = 0.1 * sin(phase + 0.8)
        pose.tail = 0.25 * sin(phase * 0.5)
        let blink = modulo(time, 4.8)
        if blink > 3.9 && blink < 4.06 {
            pose.eyes = .closed
        }
        return pose
    }

    static func modulo(_ value: CGFloat, _ period: CGFloat) -> CGFloat {
        let remainder = value.truncatingRemainder(dividingBy: period)
        return remainder < 0 ? remainder + period : remainder
    }

    /// Smoothstep from 0 at `start` to 1 at `end`.
    static func segment(_ value: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let progress = min(max((value - start) / (end - start), 0), 1)
        return progress * progress * (3 - 2 * progress)
    }
}

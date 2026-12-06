import CoreGraphics
import Foundation

/// What the pet notices in the app around it. Each case lasts exactly as long as its cause.
enum PetAttention: Equatable {
    case none
    /// A Claude Code session is working.
    case watchingClaude
    /// A Claude Code session is waiting for permission.
    case worriedForClaude
}

/// The part of the pet's world that is not its own stats.
struct PetSurroundings: Equatable {
    var attention = PetAttention.none
    var isMusicPlaying = false
    /// Rain is running down the open nook, right where the pet's card is.
    var isRaining = false
}

/// The pet's animations. Each is a pure function of time, sampled at 12 fps into pre-rendered frames.
/// They play only while the notch is visible to the user; every other moment shows a single still frame.
enum PetAnimation: Hashable {
    case idle
    case walk
    case play
    case hungry
    case sad
    case sleep
    /// Headphones on, nodding to the beat while music plays.
    case groove
    case eat
    case love
    case startled
    /// Sitting still and looking up at the notch while Claude works.
    case watch
    /// Claude is waiting for permission.
    case worried
    /// Hops when a Claude session finishes.
    case cheer
    /// Idle under an umbrella while it rains in the nook.
    case rainyIdle

    /// Reactions come first because they are short. A sleeping pet stays asleep and a runaway stays away;
    /// worry about Claude outranks the pet's own needs, and its needs outrank quietly watching.
    static func current(
        mood: PetMood, reaction: PetReaction?, surroundings: PetSurroundings = PetSurroundings()
    ) -> PetAnimation? {
        if let reaction { return animation(for: reaction) }
        switch mood {
        case .ranAway: return nil
        case .sleeping: return .sleep
        case .hungry, .sad, .happy, .content, .dancing: break
        }
        if surroundings.attention == .worriedForClaude { return .worried }
        return awakeAnimation(mood: mood, surroundings: surroundings)
    }

    private static func awakeAnimation(mood: PetMood, surroundings: PetSurroundings) -> PetAnimation {
        if mood == .hungry { return .hungry }
        if mood == .sad { return .sad }
        if surroundings.attention == .watchingClaude { return .watch }
        if mood == .dancing { return .groove }
        return surroundings.isRaining ? .rainyIdle : .idle
    }

    private static func animation(for reaction: PetReaction) -> PetAnimation {
        switch reaction {
        case .eating: .eat
        case .petted: .love
        case .startled: .startled
        case .leveledUp: .play
        case .cheering: .cheer
        }
    }

    /// The power budget's maximum for the pet.
    static let framesPerSecond = 12.0

    /// Idle spans a full glance cycle (9.6 s) so its blinks and glances are part of the loop. The loops
    /// with something falling or counting (rain, thoughts) last a whole number of those cycles.
    var frameCount: Int {
        switch self {
        case .idle: 115
        case .walk: 5
        case .play: 13
        case .hungry, .sleep: 1
        case .sad: 38
        case .groove: 12
        case .eat: 11
        case .love: 17
        case .startled: 3
        case .watch, .rainyIdle: 29
        case .worried: 19
        case .cheer: 6
        }
    }

    func pose(at time: TimeInterval, species: PetType) -> PetPose {
        let time = CGFloat(time)
        let height = PetBody.size(of: species).height
        switch self {
        case .idle: return PetMotion.idle(at: time)
        case .walk: return PetMotion.walk(at: time, species: species)
        case .play: return PetMotion.play(at: time, bodyHeight: height)
        case .sad: return PetMotion.sad(at: time, bodyHeight: height)
        case .eat: return PetMotion.eat(at: time)
        case .love: return PetMotion.love(at: time, bodyHeight: height)
        case .groove: return PetMotion.groove(at: time)
        case .watch: return PetMotion.watch(at: time)
        case .worried: return PetMotion.worried(at: time)
        case .cheer: return PetMotion.cheer(at: time)
        case .rainyIdle: return PetMotion.rainyIdle(at: time)
        case .hungry, .sleep, .startled: return PetMotion.classic(self, at: time, bodyHeight: height)
        }
    }
}

struct PetPose: Equatable {
    enum Eyes: Equatable {
        case open
        case closed
        case sad
        case happy
        case wide
    }

    enum Mouth: Equatable {
        case smile
        case open
        case frown
    }

    /// Canvas x of the body's bottom-center; the pet stands on `PetSpriteRenderer.groundY`.
    var x = PetSpriteRenderer.canvasSize / 2
    /// Vertical offset in canvas points, y-down (negative is up).
    var dy: CGFloat = 0
    var rotation: CGFloat = 0
    var stretchX: CGFloat = 1
    var stretchY: CGFloat = 1
    var isFacingLeft = false
    /// Sideways step and lift of the left and right foot.
    var steps: [CGFloat] = [0, 0]
    var lifts: [CGFloat] = [0, 0]
    var ear: CGFloat = 0
    var tail: CGFloat = 0
    var wing: CGFloat = 0
    var eyes = Eyes.open
    var mouth = Mouth.smile
    var look = CGVector.zero
    var blush: CGFloat = 0.8
    var props: [PetProp] = []
    var overlays: [PetOverlay] = []
    /// What the pet wears; set by the sprite sheet, not by the animation.
    var accessory: PetAccessory?
}

/// Little things drawn around the pet, in canvas coordinates (y-down). They go through the pixel pass with
/// the body, so they get the same outline.
enum PetProp: Equatable {
    case bowl(CGPoint)
    case crumb(CGPoint)
    case heart(CGPoint, scale: CGFloat)
    case ball(CGPoint)
    case tear(CGPoint, opacity: CGFloat)
    case sleepMarks(CGPoint)
    case alert(CGPoint)
    /// Held over the head; its handle disappears behind the body.
    case umbrella

    var isBehindBody: Bool { self == .umbrella }
}

/// Small marks written pixel by pixel on top of the finished sprite, in the palette's colors. They skip the
/// pixel pass, so a one-pixel raindrop stays one pixel instead of growing an outline.
enum PetOverlay: Equatable {
    /// One to three bubbles rising toward the notch, like a thought.
    case thoughtTrail(count: Int)
    case worryMark
    /// 0 is just above the pet's shoulder, 1 is the top of the canvas.
    case musicNote(rise: CGFloat)
    /// 0…1 through one fall from the umbrella's rim to the ground.
    case rain(phase: CGFloat)
    /// 0…1 down the pet's temple.
    case sweat(fall: CGFloat)
    case headphones
}

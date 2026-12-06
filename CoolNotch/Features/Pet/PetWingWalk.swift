import AppKit
import SwiftUI

/// Where and when the pet strolls between the two wings of the closed notch. The cycle: rest in the right
/// wing, walk to the left one, rest, walk back. Pure, so the schedule can be tested.
struct PetWalkRoute: Equatable {
    static let restFrames = 27
    static let walkFrames = 72
    static let cycleFrames = 2 * (restFrames + walkFrames)
    static let inset: CGFloat = 2

    let size: CGSize
    let wingWidth: CGFloat

    var spriteSize: CGFloat { size.height - 2 * Self.inset }
    var rightX: CGFloat { size.width - wingWidth / 2 }
    var leftX: CGFloat { wingWidth / 2 }
    /// Sprite center in layer coordinates (y-up), 2 pt below the top edge.
    var y: CGFloat { size.height - Self.inset - spriteSize / 2 }

    /// The pet is hidden while it passes behind the physical notch.
    var wingRects: [CGRect] {
        [CGRect(x: 0, y: 0, width: wingWidth, height: size.height),
         CGRect(x: size.width - wingWidth, y: 0, width: wingWidth, height: size.height)]
    }

    var duration: CFTimeInterval { Double(Self.cycleFrames) / PetAnimation.framesPerSecond }

    var positionValues: [CGFloat] { [rightX, rightX, leftX, leftX, rightX] }

    var positionKeyTimes: [NSNumber] {
        let marks = [0, Self.restFrames, Self.restFrames + Self.walkFrames, 2 * Self.restFrames + Self.walkFrames, Self.cycleFrames]
        return marks.map { NSNumber(value: Double($0) / Double(Self.cycleFrames)) }
    }

    /// Rest frames while standing, walk frames while moving, one per 1/12 s of the cycle.
    static func frameSequence<Frame>(rest: [Frame], walk: [Frame]) -> [Frame] {
        guard !rest.isEmpty, !walk.isEmpty else { return [] }
        let resting = (0..<restFrames).map { rest[$0 % rest.count] }
        let walking = (0..<walkFrames).map { walk[$0 % walk.count] }
        return resting + walking + resting + walking
    }
}

/// Closed notch with Pet on and Eye off: one sprite layer spanning the notch, clipped to the two wings.
/// Position, frames, and facing are three animations played by the render server; they exist only while
/// the notch is visible to the user and are removed otherwise.
struct PetWingWalk: NSViewRepresentable {
    let sprites: PetSpriteSheet
    let accessory: PetAccessory?
    let wingWidth: CGFloat
    let isAnimating: Bool

    func makeNSView(context: Context) -> PetWingWalkView {
        PetWingWalkView()
    }

    func updateNSView(_ view: PetWingWalkView, context: Context) {
        view.show(PetWingWalkView.Configuration(sprites: sprites, accessory: accessory, wingWidth: wingWidth, isAnimating: isAnimating))
    }
}

final class PetWingWalkView: NSView {
    private static let facingValues = [CATransform3DMakeScale(-1, 1, 1), CATransform3DIdentity].map(NSValue.init(caTransform3D:))

    struct Configuration: Equatable {
        let sprites: PetSpriteSheet
        let accessory: PetAccessory?
        let wingWidth: CGFloat
        let isAnimating: Bool

        static func == (lhs: Configuration, rhs: Configuration) -> Bool {
            lhs.sprites === rhs.sprites && lhs.accessory == rhs.accessory
                && lhs.wingWidth == rhs.wingWidth && lhs.isAnimating == rhs.isAnimating
        }

        func frames(for animation: PetAnimation) -> [CGImage] {
            sprites.frames(for: animation, wearing: accessory)
        }
    }

    private let clip = CALayer()
    private let sprite = CALayer()
    private var configuration: Configuration?
    private var shownRoute: PetWalkRoute?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        sprite.contentsGravity = .resizeAspect
        sprite.magnificationFilter = .nearest
        clip.mask = CALayer()
        clip.addSublayer(sprite)
        layer?.addSublayer(clip)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func show(_ newConfiguration: Configuration) {
        guard newConfiguration != configuration else { return }
        configuration = newConfiguration
        shownRoute = nil
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard let configuration else { return }
        let route = PetWalkRoute(size: bounds.size, wingWidth: configuration.wingWidth)
        guard route != shownRoute, bounds.width > 2 * configuration.wingWidth else { return }
        shownRoute = route
        place(for: route, restFrame: configuration.frames(for: .idle).first)
        if configuration.isAnimating {
            startWalking(route, configuration: configuration)
        }
    }

    private func place(for route: PetWalkRoute, restFrame: CGImage?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        clip.frame = bounds
        clip.mask?.frame = bounds
        clip.mask?.sublayers = route.wingRects.map { rect in
            let wing = CALayer()
            wing.frame = rect
            wing.backgroundColor = CGColor(gray: 0, alpha: 1)
            return wing
        }
        sprite.removeAllAnimations()
        sprite.bounds = CGRect(x: 0, y: 0, width: route.spriteSize, height: route.spriteSize)
        sprite.position = CGPoint(x: route.rightX, y: route.y)
        sprite.transform = CATransform3DIdentity
        sprite.contents = restFrame
        CATransaction.commit()
    }

    private func startWalking(_ route: PetWalkRoute, configuration: Configuration) {
        let position = CAKeyframeAnimation(keyPath: "position.x")
        position.values = route.positionValues
        position.keyTimes = route.positionKeyTimes
        let frames = CAKeyframeAnimation(keyPath: "contents")
        frames.values = PetWalkRoute.frameSequence(rest: configuration.frames(for: .idle), walk: configuration.frames(for: .walk))
        frames.calculationMode = .discrete
        // First half heads left (mirrored), second half heads back right.
        let facing = CAKeyframeAnimation(keyPath: "transform")
        facing.values = Self.facingValues
        facing.calculationMode = .discrete
        let fps = Float(PetAnimation.framesPerSecond)
        for (key, animation) in [("walk.position", position), ("walk.frames", frames), ("walk.facing", facing)] {
            animation.duration = route.duration
            animation.repeatCount = .infinity
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 1, maximum: fps, preferred: fps)
            sprite.add(animation, forKey: key)
        }
    }
}

import QuartzCore

/// Moves the typeset script. A whole read-through is one `CABasicAnimation` on the layer's position, run by
/// the render server; no Swift code runs per frame.
///
/// Stop points: the animation ends by itself when the last line reaches the focus band, `freeze()` stops
/// the layer's clock, and `place(at:)` removes the animation outright.
final class TeleprompterScroller: NSObject, CAAnimationDelegate {
    private static let animationKey = "teleprompter.scroll"
    /// Slow text needs no more: half the frames of the display's default for the same legibility.
    private static let frameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 30)

    /// Holds the text strips. Its top-left corner is what moves.
    let layer = CALayer()
    /// The last line arrived in the focus band.
    var didFinish: (() -> Void)?

    private(set) var plan = TeleprompterScrollPlan(distance: 0, wordCount: 0, wordsPerMinute: TeleprompterPace.standard)
    /// Where the layer's top-left corner sits with the first line in the focus band.
    private(set) var restPosition = CGPoint.zero
    /// Where the text rests while no animation is attached: 0 at the top, 1 at the end.
    private var restingProgress: Double

    init(progress: Double) {
        restingProgress = progress
        super.init()
        layer.anchorPoint = CGPoint(x: 0, y: 1)
    }

    var isAnimating: Bool {
        layer.animation(forKey: Self.animationKey) != nil
    }

    /// Animating and not frozen.
    var isRolling: Bool {
        isAnimating && layer.speed != 0
    }

    /// Read from what is on screen while the animation is attached, running or frozen.
    var currentProgress: Double {
        guard isAnimating, let shown = layer.presentation() else { return restingProgress }
        return plan.progress(atOffset: shown.position.y - restPosition.y)
    }

    /// A new layout or pace. The text stays on the line it was on; a running animation has to be started
    /// again with `roll()`.
    func adopt(_ newPlan: TeleprompterScrollPlan, restPosition newRestPosition: CGPoint) {
        let current = currentProgress
        plan = newPlan
        restPosition = newRestPosition
        place(at: current)
    }

    /// Puts the text at rest at `progress`, with no animation attached and the layer's clock running.
    func place(at progress: Double) {
        layer.removeAnimation(forKey: Self.animationKey)
        layer.speed = 1
        layer.timeOffset = 0
        layer.beginTime = 0
        restingProgress = progress
        layer.position = position(at: progress)
    }

    /// Scrolls from the current line to the end, or resumes a frozen scroll. The model position is set to
    /// the end right away, so the text stays there when the animation completes and removes itself.
    func roll() {
        guard !isAnimating else {
            resumeClock()
            return
        }
        guard restingProgress < 1 else { return }
        let animation = CABasicAnimation(keyPath: "position.y")
        animation.fromValue = position(at: restingProgress).y
        animation.toValue = position(at: 1).y
        animation.duration = plan.duration(from: restingProgress)
        animation.preferredFrameRateRange = Self.frameRateRange
        animation.delegate = self
        layer.position = position(at: 1)
        layer.add(animation, forKey: Self.animationKey)
    }

    /// Pausing stops the layer's clock instead of the animation, so `roll()` continues the same animation
    /// from the same frame.
    func freeze() {
        guard isRolling else { return }
        let frozenAt = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.speed = 0
        layer.timeOffset = frozenAt
    }

    private func resumeClock() {
        guard layer.speed == 0 else { return }
        let frozenAt = layer.timeOffset
        layer.speed = 1
        layer.timeOffset = 0
        layer.beginTime = 0
        layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - frozenAt
    }

    /// Layer coordinates are not flipped on macOS: scrolling up is a growing `y`.
    private func position(at progress: Double) -> CGPoint {
        CGPoint(x: restPosition.x, y: restPosition.y + plan.offset(at: progress))
    }

    func animationDidStop(_ animation: CAAnimation, finished: Bool) {
        // Not finished means it was removed on purpose (rewind, new pace, new layout).
        guard finished else { return }
        restingProgress = 1
        didFinish?()
    }
}

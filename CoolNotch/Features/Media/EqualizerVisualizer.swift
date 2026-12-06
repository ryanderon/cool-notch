import QuartzCore

/// The default effect: a short row of capsules that grow up and down from the middle line. Every bar
/// carries two additive loops with its own periods (see `EqualizerRhythm`), so the row never repeats as a
/// block. Pausing springs the bars into dots; resuming swells them back out, one after another.
///
/// Stop point: `settle()` and `holdStill()` remove both loops from every bar. The springs they add end by
/// themselves in about half a second.
final class EqualizerVisualizer: VisualizerEffect {
    private static let barWidth: CGFloat = 2
    private static let pitch: CGFloat = 3.2
    /// How much taller than a dot a bar can get; the tallest bar leaves one point of air above and below.
    private static let travel: CGFloat = 12
    private static let heightKeyPath = "bounds.size.height"
    private static let swingKey = "equalizer.swing"
    private static let rippleKey = "equalizer.ripple"
    private static let poseKey = "equalizer.pose"
    /// Each bar follows its neighbour by this much when the row swells or settles.
    private static let poseStagger: CFTimeInterval = 0.025
    /// The loops join once the swell has carried a bar most of the way to its resting height; earlier,
    /// a downward swing would be subtracted from a dot.
    private static let loopDelay: CFTimeInterval = 0.2

    let layer = CALayer()
    private let bars: [CALayer]

    init(colors: [CGColor]) {
        layer.bounds = VisualizerLayers.designBox
        bars = EqualizerRhythm.bars.indices.map(Self.makeBar)
        // One tint runs across the whole row and the bars cut it out, so artwork colors blend from the
        // first bar to the last; with a single color this is a flat fill.
        let barMask = CALayer()
        barMask.frame = layer.bounds
        bars.forEach(barMask.addSublayer)
        let tint = VisualizerLayers.gradientLayer(colors: colors)
        tint.startPoint = CGPoint(x: 0, y: 0.5)
        tint.endPoint = CGPoint(x: 1, y: 0.5)
        tint.frame = layer.bounds
        tint.mask = barMask
        layer.addSublayer(tint)
    }

    func startProceduralLoop() {
        let now = CACurrentMediaTime()
        for (index, bar) in bars.enumerated() {
            let rhythm = EqualizerRhythm.bars[index]
            let startsRising = EqualizerRhythm.startsRising(barAt: index)
            let delay = Double(index) * Self.poseStagger
            Self.spring(bar, to: Self.height(at: rhythm.rest), beginningAt: now + delay)
            let swing = Self.loop(
                offsets: EqualizerRhythm.swingOffsets(amplitude: rhythm.swing, startsRising: startsRising),
                period: rhythm.swingPeriod
            )
            let ripple = Self.loop(
                offsets: EqualizerRhythm.swingOffsets(amplitude: rhythm.ripple, startsRising: !startsRising),
                period: rhythm.ripplePeriod
            )
            swing.beginTime = now + delay + Self.loopDelay
            ripple.beginTime = now + delay + Self.loopDelay
            bar.add(swing, forKey: Self.swingKey)
            bar.add(ripple, forKey: Self.rippleKey)
        }
    }

    /// A bar that was moving springs down to a dot. A bar that was held still (Reduce Motion) is redrawn
    /// as a dot with no motion at all.
    func settle() {
        let now = CACurrentMediaTime()
        for (index, bar) in bars.enumerated() {
            if bar.animation(forKey: Self.swingKey) == nil {
                Self.place(bar, at: Self.height(at: 0))
            } else {
                Self.spring(bar, to: Self.height(at: 0), beginningAt: now + Double(index) * Self.poseStagger)
                Self.removeLoops(from: bar)
            }
        }
    }

    func holdStill() {
        for (index, bar) in bars.enumerated() {
            Self.removeLoops(from: bar)
            Self.place(bar, at: Self.height(at: EqualizerRhythm.bars[index].rest))
        }
    }

    private static func removeLoops(from bar: CALayer) {
        bar.removeAnimation(forKey: swingKey)
        bar.removeAnimation(forKey: rippleKey)
    }

    private static func place(_ bar: CALayer, at height: CGFloat) {
        bar.removeAnimation(forKey: poseKey)
        VisualizerLayers.setWithoutAnimation { bar.bounds.size.height = height }
    }

    /// Starts from what is on screen, loops included, so a pause never makes a bar jump before it falls.
    private static func spring(_ bar: CALayer, to height: CGFloat, beginningAt beginTime: CFTimeInterval) {
        let shownHeight = (bar.presentation() ?? bar).bounds.height
        VisualizerLayers.setWithoutAnimation { bar.bounds.size.height = height }
        // Core Animation cannot take a SwiftUI `Animation`, so this repeats the numbers of `.notchTab`.
        let animation = CASpringAnimation(perceptualDuration: 0.38, bounce: 0.32)
        animation.keyPath = heightKeyPath
        animation.fromValue = shownHeight
        animation.toValue = height
        animation.duration = animation.settlingDuration
        animation.beginTime = beginTime
        animation.fillMode = .backwards
        animation.preferredFrameRateRange = VisualizerLayers.frameRateRange
        bar.add(animation, forKey: poseKey)
    }

    /// Easing out into each peak and in away from it gives a sine-like swing with a soft turn at both ends.
    private static func loop(offsets: [Double], period: CFTimeInterval) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: heightKeyPath)
        animation.values = offsets.map { travel * CGFloat($0) }
        animation.keyTimes = [0, 0.25, 0.5, 0.75, 1]
        animation.timingFunctions = [CAMediaTimingFunctionName.easeOut, .easeIn, .easeOut, .easeIn]
            .map(CAMediaTimingFunction.init(name:))
        animation.isAdditive = true
        animation.duration = period
        animation.repeatCount = .infinity
        animation.preferredFrameRateRange = VisualizerLayers.frameRateRange
        return animation
    }

    private static func height(at level: Double) -> CGFloat {
        barWidth + travel * CGFloat(level)
    }

    private static func makeBar(at index: Int) -> CALayer {
        let bar = VisualizerLayers.roundedLayer(
            size: CGSize(width: barWidth, height: height(at: 0)),
            cornerRadius: barWidth / 2,
            // Only the alpha matters: the bars are a mask for the tint.
            color: CGColor(gray: 0, alpha: 1)
        )
        bar.position = CGPoint(x: CGFloat(index) * pitch + barWidth / 2, y: VisualizerLayers.designBox.midY)
        return bar
    }
}

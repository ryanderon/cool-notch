import QuartzCore

/// One visualizer effect built from plain Core Animation layers. A procedural loop runs on the render server
/// while music plays; `settle()` and `holdStill()` are the stop points: each ends every loop.
protocol VisualizerEffect: AnyObject {
    /// Laid out in `VisualizerLayers.designBox`; the view positions and scales it.
    var layer: CALayer { get }
    func startProceduralLoop()
    /// Paused or out of sight: the effect comes to rest.
    func settle()
    /// Playing with Reduce Motion on: a fixed pose with no loop.
    func holdStill()
}

extension VisualizerEffect {
    /// Effects without a playing pose of their own simply rest.
    func holdStill() {
        settle()
    }

    func show(_ pose: VisualizerPose) {
        switch pose {
        case .looping: startProceduralLoop()
        case .still: holdStill()
        case .resting: settle()
        }
    }
}

/// Shared building blocks for the visualizer effects. Frame rate is capped at 30 fps per the power budget.
enum VisualizerLayers {
    /// Columns of the Peak Bars and LED Matrix effects.
    static let bandCount = 5
    /// The size the effects are designed at, in points; the live activity shows them at exactly this size.
    static let designBox = CGRect(x: 0, y: 0, width: 18, height: 16)
    static let frameRateRange = CAFrameRateRange(minimum: 10, maximum: 30, preferred: 30)
    static let loopKey = "visualizer.loop"
    static let loopStagger: CFTimeInterval = 0.13
    static let loopDuration: CFTimeInterval = 0.42
    private static let levelKey = "visualizer.level"

    static func make(_ effect: MediaEffect, colors: [CGColor]) -> VisualizerEffect {
        switch effect {
        case .equalizer: EqualizerVisualizer(colors: colors)
        case .peakBars: PeakBarsVisualizer(colors: colors)
        case .ledMatrix: LEDMatrixVisualizer(colors: colors)
        }
    }

    /// Vertical gradient; `colors` go from bottom to top (layer coordinates are not flipped on macOS).
    static func gradientLayer(colors: [CGColor]) -> CAGradientLayer {
        let gradient = CAGradientLayer()
        gradient.colors = colors
        gradient.startPoint = CGPoint(x: 0.5, y: 0)
        gradient.endPoint = CGPoint(x: 0.5, y: 1)
        return gradient
    }

    /// A rounded rectangle without contents, so it stays sharp at any scale and needs no backing store.
    static func roundedLayer(size: CGSize, cornerRadius: CGFloat, color: CGColor) -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.cornerRadius = cornerRadius
        layer.backgroundColor = color
        return layer
    }

    /// Moves toward the target starting from what is currently on screen (the presentation value), so a new
    /// update never makes the layer jump back to the previous target first.
    static func animate(_ layer: CALayer, keyPath: String, to target: CGFloat, duration: CFTimeInterval) {
        let current = ((layer.presentation() ?? layer).value(forKeyPath: keyPath) as? NSNumber)?.doubleValue
        setWithoutAnimation { layer.setValue(target, forKeyPath: keyPath) }
        guard let current else { return }
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = current
        animation.toValue = target
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        animation.preferredFrameRateRange = frameRateRange
        layer.add(animation, forKey: levelKey)
    }

    static func setWithoutAnimation(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }

    /// Starts one looping animation per layer, each a little later than the previous one.
    static func startStaggered(_ layers: [CALayer], animation: (Int) -> CAAnimation) {
        let now = CACurrentMediaTime()
        for (index, layer) in layers.enumerated() {
            let loop = animation(index)
            loop.beginTime = now + Double(index) * loopStagger
            loop.fillMode = .backwards
            loop.repeatCount = .infinity
            loop.preferredFrameRateRange = frameRateRange
            layer.add(loop, forKey: loopKey)
        }
    }
}

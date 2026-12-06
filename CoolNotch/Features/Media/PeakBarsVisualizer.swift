import QuartzCore

/// Five rounded bars rising from the bottom, each with a small peak marker that falls back when playback stops.
/// One gradient covers the whole box and is masked by the bars, so a tall bar reaches the highlight color.
/// Bar height (not scale) is animated, which keeps the rounded ends round.
final class PeakBarsVisualizer: VisualizerEffect {
    private static let barWidth: CGFloat = 2.4
    private static let pitch: CGFloat = 3.9
    private static let travel: CGFloat = 10.9
    private static let peakSize = CGSize(width: 2.4, height: 1.1)
    private static let peakGap: CGFloat = 1.5
    private static let settleDuration: CFTimeInterval = 0.3
    /// Level units per second.
    private static let peakFallSpeed = 1.2

    let layer = CALayer()
    private let bars: [CALayer]
    private let peaks: [CALayer]

    init(colors: [CGColor]) {
        layer.bounds = VisualizerLayers.designBox
        // The bars are only a mask for the gradient: their alpha matters, their color never shows.
        let barColor = CGColor(gray: 0, alpha: 1)
        let peakColor = colors.last ?? barColor
        bars = (0..<VisualizerLayers.bandCount).map { index in
            let bar = VisualizerLayers.roundedLayer(
                size: CGSize(width: Self.barWidth, height: Self.barWidth),
                cornerRadius: Self.barWidth / 2,
                color: barColor
            )
            bar.anchorPoint = CGPoint(x: 0.5, y: 0)
            bar.position = CGPoint(x: Self.centerX(of: index), y: 0)
            return bar
        }
        peaks = (0..<VisualizerLayers.bandCount).map { index in
            let peak = VisualizerLayers.roundedLayer(
                size: Self.peakSize,
                cornerRadius: Self.peakSize.height / 2,
                color: peakColor
            )
            peak.anchorPoint = CGPoint(x: 0.5, y: 0)
            peak.position = CGPoint(x: Self.centerX(of: index), y: Self.peakBottom(at: 0))
            return peak
        }
        let barMask = CALayer()
        barMask.frame = layer.bounds
        bars.forEach(barMask.addSublayer)
        let gradient = VisualizerLayers.gradientLayer(colors: colors)
        gradient.frame = layer.bounds
        gradient.mask = barMask
        layer.addSublayer(gradient)
        peaks.forEach(layer.addSublayer)
    }

    /// The looping bars have no real peaks to hold, so the markers hide while they loop.
    func startProceduralLoop() {
        VisualizerLayers.setWithoutAnimation { peaks.forEach { $0.opacity = 0 } }
        VisualizerLayers.startStaggered(bars) { _ in
            let animation = CABasicAnimation(keyPath: "bounds.size.height")
            animation.fromValue = Self.barHeight(at: 0)
            animation.toValue = Self.barHeight(at: 1)
            animation.duration = VisualizerLayers.loopDuration
            animation.autoreverses = true
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            return animation
        }
    }

    private func stopProceduralLoop() {
        bars.forEach { $0.removeAnimation(forKey: VisualizerLayers.loopKey) }
        VisualizerLayers.setWithoutAnimation { peaks.forEach { $0.opacity = 1 } }
    }

    /// Bars drop to a dot; peaks fall at their normal speed.
    func settle() {
        stopProceduralLoop()
        for (bar, peak) in zip(bars, peaks) {
            VisualizerLayers.animate(
                bar, keyPath: "bounds.size.height", to: Self.barHeight(at: 0), duration: Self.settleDuration
            )
            let fallDistance = Double(peak.position.y - Self.peakBottom(at: 0)) / Self.travel
            VisualizerLayers.animate(peak, keyPath: "position.y", to: Self.peakBottom(at: 0),
                                     duration: max(fallDistance / Self.peakFallSpeed, Self.settleDuration))
        }
    }

    private static func centerX(of index: Int) -> CGFloat {
        CGFloat(index) * pitch + barWidth / 2
    }

    private static func barHeight(at level: Double) -> CGFloat {
        barWidth + travel * CGFloat(level)
    }

    private static func peakBottom(at level: Double) -> CGFloat {
        barHeight(at: level) + peakGap
    }
}

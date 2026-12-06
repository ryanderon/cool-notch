import QuartzCore

/// A 5×5 grid of LEDs. Each column lights from the bottom, colored from the base to the highlight row by
/// row, and the top lit LED takes the highlight color. Motion is stepped: a column only changes when its
/// lit count changes.
final class LEDMatrixVisualizer: VisualizerEffect {
    private static let dotSize: CGFloat = 2.2
    private static let dotCornerRadius: CGFloat = 0.7
    private static let columnPitch: CGFloat = 3.95
    private static let rowPitch: CGFloat = 3.45
    /// Unlit LEDs are a faint trace of the base color, so the grid reads as one object in any palette.
    private static let unlitAlpha: CGFloat = 0.16
    private static let pausedOpacity: Float = 0.5
    private static let rowCount = 5
    /// One climb from a single LED to all five and back.
    private static let proceduralLitCounts = [1, 2, 3, 4, 5, 4, 3, 2]

    let layer = CALayer()
    /// Each column's lit LEDs sit inside a clip layer whose height reveals exactly `litCount` rows.
    private let columns: [CALayer]
    /// One highlight-colored dot per column that rides on the top lit LED.
    private let tips: [CALayer]

    init(colors: [CGColor]) {
        layer.bounds = VisualizerLayers.designBox
        let base = colors.first ?? CGColor(gray: 0.5, alpha: 1)
        let highlight = colors.last ?? base
        let rowColors = (0..<Self.rowCount).map { row in
            VisualizerPalette.mix(base, highlight, fraction: CGFloat(row) / CGFloat(Self.rowCount - 1))
        }
        columns = (0..<VisualizerLayers.bandCount).map { Self.makeColumn(at: $0, rowColors: rowColors) }
        tips = (0..<VisualizerLayers.bandCount).map { Self.makeTip(at: $0, color: highlight) }
        layer.addSublayer(Self.makeUnlitGrid(color: base.copy(alpha: Self.unlitAlpha) ?? base))
        columns.forEach(layer.addSublayer)
        tips.forEach(layer.addSublayer)
        showResting()
    }

    func startProceduralLoop() {
        VisualizerLayers.setWithoutAnimation { columns.forEach { $0.opacity = 1 } }
        let heights = Self.proceduralLitCounts.map { Self.columnHeight(litCount: $0) }
        let tipPositions = Self.proceduralLitCounts.map { Self.tipY(litCount: $0) }
        let tipOpacities: [CGFloat] = Self.proceduralLitCounts.map { $0 > 1 ? 1 : 0 }
        VisualizerLayers.startStaggered(columns) { _ in
            Self.steppedLoop(keyPath: "bounds.size.height", values: heights)
        }
        // One group per tip: two separate animations would share the loop key and replace each other.
        VisualizerLayers.startStaggered(tips) { _ in
            let ride = CAAnimationGroup()
            ride.animations = [
                Self.steppedLoop(keyPath: "position.y", values: tipPositions),
                Self.steppedLoop(keyPath: "opacity", values: tipOpacities)
            ]
            ride.duration = VisualizerLayers.loopDuration
            return ride
        }
    }

    private func stopProceduralLoop() {
        (columns + tips).forEach { $0.removeAnimation(forKey: VisualizerLayers.loopKey) }
    }

    /// Paused: only the bottom row is lit, dimmed, with nothing animating.
    func settle() {
        stopProceduralLoop()
        showResting()
    }

    private func showResting() {
        VisualizerLayers.setWithoutAnimation {
            for index in columns.indices {
                light(column: index, count: 1)
                columns[index].opacity = Self.pausedOpacity
            }
        }
    }

    private func light(column index: Int, count: Int) {
        columns[index].bounds.size.height = Self.columnHeight(litCount: count)
        tips[index].position.y = Self.tipY(litCount: count)
        tips[index].opacity = count > 1 ? 1 : 0
    }

    private static func steppedLoop(keyPath: String, values: [CGFloat]) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.calculationMode = .discrete
        animation.duration = VisualizerLayers.loopDuration
        return animation
    }

    private static func columnHeight(litCount: Int) -> CGFloat {
        CGFloat(litCount - 1) * rowPitch + dotSize
    }

    private static func tipY(litCount: Int) -> CGFloat {
        CGFloat(litCount - 1) * rowPitch + dotSize / 2
    }

    private static func columnX(_ index: Int) -> CGFloat {
        CGFloat(index) * columnPitch
    }

    private static func dot(row: Int, color: CGColor) -> CALayer {
        let dot = VisualizerLayers.roundedLayer(
            size: CGSize(width: dotSize, height: dotSize),
            cornerRadius: dotCornerRadius,
            color: color
        )
        dot.frame.origin = CGPoint(x: 0, y: CGFloat(row) * rowPitch)
        return dot
    }

    private static func makeColumn(at index: Int, rowColors: [CGColor]) -> CALayer {
        let column = CALayer()
        column.masksToBounds = true
        column.anchorPoint = .zero
        column.bounds = CGRect(x: 0, y: 0, width: dotSize, height: columnHeight(litCount: 1))
        column.position = CGPoint(x: columnX(index), y: 0)
        rowColors.enumerated().forEach { column.addSublayer(dot(row: $0.offset, color: $0.element)) }
        return column
    }

    private static func makeTip(at index: Int, color: CGColor) -> CALayer {
        let tip = dot(row: 0, color: color)
        tip.position = CGPoint(x: columnX(index) + dotSize / 2, y: tipY(litCount: 1))
        return tip
    }

    private static func makeUnlitGrid(color: CGColor) -> CALayer {
        let grid = CALayer()
        grid.frame = VisualizerLayers.designBox
        for index in 0..<VisualizerLayers.bandCount {
            for row in 0..<rowCount {
                let unlit = dot(row: row, color: color)
                unlit.frame.origin.x = columnX(index)
                grid.addSublayer(unlit)
            }
        }
        return grid
    }
}

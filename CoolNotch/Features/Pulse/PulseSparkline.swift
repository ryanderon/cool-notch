import SwiftUI

/// Where the history points sit. The newest value is pinned to the right edge and the line grows leftwards
/// one fixed step per sample, so the chart never rescales as it fills.
nonisolated enum PulseSparklineGeometry {
    /// Values are 0...1 shares, oldest first; 1 maps to the top edge and 0 to the bottom.
    /// `stepsBehind` is how far the strip still has to scroll after a new sample arrived: 1 the moment it
    /// arrives (the new point is still one step past the right edge), 0 once it has settled.
    static func points(
        for values: [Double], capacity: Int, in size: CGSize, stepsBehind: Double = 0
    ) -> [CGPoint] {
        let visible = values.suffix(capacity)
        let step = size.width / CGFloat(max(capacity - 1, 1))
        let lag = CGFloat(min(max(stepsBehind, 0), 1)) * step
        return visible.enumerated().map { index, value in
            let stepsFromNewest = CGFloat(visible.count - 1 - index)
            let share = CGFloat(min(max(value, 0), 1))
            return CGPoint(x: size.width - stepsFromNewest * step + lag, y: size.height * (1 - share))
        }
    }
}

/// The CPU history as a strip chart. A new sample slides the whole line one step to the left, bringing
/// the newest segment in from the right edge; between samples nothing moves.
struct PulseSparkline: Shape {
    enum Outline {
        /// The stroked line.
        case line
        /// The region under the line, closed along the bottom edge, for the gradient fill.
        case area
    }

    let values: [Double]
    let capacity: Int
    let outline: Outline
    /// Samples measured so far.
    let sampleCount: Int
    /// Follows `sampleCount` with the widget's spring; the gap between the two is the scroll still to do.
    var settledSampleCount: Double

    var animatableData: Double {
        get { settledSampleCount }
        set { settledSampleCount = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let points = PulseSparklineGeometry.points(
            for: values, capacity: capacity, in: rect.size, stepsBehind: Double(sampleCount) - settledSampleCount
        ).map { CGPoint(x: rect.minX + $0.x, y: rect.minY + $0.y) }
        var path = Path()
        guard let first = points.first, let last = points.last else { return path }
        path.move(to: first)
        // A lone first sample still draws: a zero-length line with a round cap is a dot.
        path.addLines(points.count > 1 ? Array(points.dropFirst()) : [first])
        if outline == .area {
            path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
            path.addLine(to: CGPoint(x: first.x, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

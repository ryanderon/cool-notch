import CoreGraphics

/// The ruler under the timer's marker: where each minute's tick sits, and which minute a pull means.
/// A position is a number of minutes, fractional while the ruler is being dragged.
nonisolated struct TimerDial: Equatable {
    /// How much of a pull past either end still moves the ruler, so the ends feel elastic instead of hard.
    static let overscrollResistance = 0.25

    /// The minutes that can be chosen.
    let range: ClosedRange<Int>
    /// Points between two minute ticks.
    let tickSpacing: CGFloat

    /// How far right of the marker a minute's tick is drawn while `position` sits under the marker.
    func offset(ofMinute minute: Int, at position: Double) -> CGFloat {
        CGFloat(Double(minute) - position) * tickSpacing
    }

    /// Where the ruler is after being pulled by `translation` points from `start`. The ruler follows the
    /// pointer, so pulling left brings later minutes under the marker. Past either end it gives way with
    /// resistance.
    func position(from start: Double, pulledBy translation: CGFloat) -> Double {
        let free = start - Double(translation / tickSpacing)
        let lower = Double(range.lowerBound)
        let upper = Double(range.upperBound)
        if free < lower {
            return lower - (lower - free) * Self.overscrollResistance
        }
        if free > upper {
            return upper + (free - upper) * Self.overscrollResistance
        }
        return free
    }

    /// The whole minute the ruler settles on when let go at `position`.
    func snappedMinutes(at position: Double) -> Int {
        guard position.isFinite else { return range.lowerBound }
        return min(max(Int(position.rounded()), range.lowerBound), range.upperBound)
    }

    /// The ticks worth drawing in a ruler `width` points wide. The ruler is printed from zero, like a
    /// tape measure, even though zero itself cannot be chosen.
    func visibleMinutes(at position: Double, width: CGFloat) -> ClosedRange<Int> {
        let reach = Double(width / 2 / tickSpacing)
        let first = max(Int((position - reach).rounded(.down)), 0)
        let last = min(Int((position + reach).rounded(.up)), range.upperBound)
        return first...max(first, last)
    }
}

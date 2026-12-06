import CoreGraphics

/// Where the scrubber's knob sits and what a pointer position means. The knob never hangs over either
/// end of the bar, so its center travels a little less than the bar is wide.
struct ScrubberGeometry: Equatable {
    let width: CGFloat
    let knobSize: CGFloat

    private var knobTravel: CGFloat { max(width - knobSize, 0) }

    func knobCenter(atFraction fraction: Double) -> CGFloat {
        knobSize / 2 + knobTravel * CGFloat(min(max(fraction, 0), 1))
    }

    /// The inverse of `knobCenter(atFraction:)`, clamped to the bar.
    func fraction(atPointerX pointerX: CGFloat) -> Double {
        guard knobTravel > 0 else { return 0 }
        return Double(min(max((pointerX - knobSize / 2) / knobTravel, 0), 1))
    }
}

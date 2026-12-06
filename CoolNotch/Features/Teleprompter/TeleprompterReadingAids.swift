import QuartzCore

/// The static gradient the moving text is cut out of. It carries both reading aids at once: its alpha fades
/// the text out at the top and bottom edges, and its color lifts the one line inside the focus band from
/// the muted tone to the full text tone. Nothing here animates.
struct TeleprompterReadingAids {
    /// Top of the focus band: as close to the lens as it can sit while leaving the line above it room to
    /// fade out instead of being cut off by the bar row.
    static let bandTop: CGFloat = 16
    private static let bandEdge: CGFloat = 3
    private static let bottomFade: CGFloat = 34

    let layer = CAGradientLayer()

    /// Layer coordinates are not flipped on macOS, so the gradient is told to run from the top down.
    init() {
        layer.startPoint = CGPoint(x: 0.5, y: 1)
        layer.endPoint = CGPoint(x: 0.5, y: 0)
    }

    func layOut(in bounds: CGRect, for state: TeleprompterReelState) {
        let bandBottom = Self.bandTop + TeleprompterTypesetting.linePitch(forFontSize: state.fontSize)
        let hidden = state.restColor.copy(alpha: 0) ?? state.restColor
        layer.bounds = CGRect(origin: .zero, size: bounds.size)
        layer.position = CGPoint(x: bounds.midX, y: bounds.midY)
        layer.transform = CATransform3DMakeScale(state.isMirrored ? -1 : 1, 1, 1)
        layer.colors = [
            hidden, state.restColor, state.focusColor, state.focusColor, state.restColor, state.restColor, hidden
        ]
        layer.locations = [
            0, Self.bandTop - Self.bandEdge, Self.bandTop + 1,
            bandBottom - 1, bandBottom + Self.bandEdge, bounds.height - Self.bottomFade, bounds.height
        ].map { NSNumber(value: Double($0 / bounds.height)) }
    }
}

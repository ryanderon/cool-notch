import AppKit

/// Everything the scrolling text depends on, as one value the view can diff.
struct TeleprompterReelState: Equatable {
    var text: String
    var wordCount: Int
    var fontSize: CGFloat
    var wordsPerMinute: Int
    var isMirrored: Bool
    var pausesOnHover: Bool
    var motion: TeleprompterMotion
    /// The line in the focus band.
    var focusColor: CGColor
    /// Every other line.
    var restColor: CGColor
}

/// The script under the camera. The text is typeset once into bitmap strips and used as the mask of a static
/// gradient that holds the colors, so the focus band and the edge fades stay put while the mask scrolls.
///
/// The scroll is frozen whenever the state is not `.rolling` or the pointer rests on the text, and it is
/// removed when the view leaves its window.
final class TeleprompterReelView: NSView {
    private enum Metric {
        /// Narrow enough that the eyes barely move sideways from the camera.
        static let maximumColumnWidth: CGFloat = 400
        static let sideMargin: CGFloat = 24
    }

    /// What the strips were typeset for; any difference means typesetting again.
    private struct Format: Equatable {
        let text: String
        let fontSize: CGFloat
        let viewport: CGSize
        let scale: CGFloat

        var columnWidth: CGFloat { min(Metric.maximumColumnWidth, viewport.width - 2 * Metric.sideMargin) }
    }

    /// Called with the reading progress (0...1) whenever the text comes to rest.
    var progressDidSettle: ((Double) -> Void)?
    var didReachEnd: (() -> Void)?

    private let aids = TeleprompterReadingAids()
    private let scroller: TeleprompterScroller
    private var state: TeleprompterReelState?
    private var format: Format?
    private var scrollDistance: CGFloat = 0
    private var isPointerInside = false
    private var hoverArea: NSTrackingArea?

    init(progress: Double) {
        scroller = TeleprompterScroller(progress: progress)
        super.init(frame: .zero)
        wantsLayer = true
        aids.layer.mask = scroller.layer
        layer?.addSublayer(aids.layer)
        scroller.didFinish = { [weak self] in
            self?.progressDidSettle?(1)
            self?.didReachEnd?()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("TeleprompterReelView is created in code only")
    }

    func apply(_ newState: TeleprompterReelState) {
        guard newState != state else { return }
        let startsRolling = newState.motion == .rolling && state?.motion != .rolling
        state = newState
        updateHoverTracking(isWanted: newState.pausesOnHover)
        // Pressing play on a finished script reads it again from the top.
        if startsRolling, scroller.currentProgress >= 1 {
            withoutImplicitAnimations { scroller.place(at: 0) }
        }
        refresh()
    }

    /// Ends the animation and reports where the text stopped. Called when the panel goes away.
    func settle() {
        let current = scroller.currentProgress
        withoutImplicitAnimations { scroller.place(at: current) }
        progressDidSettle?(current)
    }

    override func layout() {
        super.layout()
        refresh()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refresh()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            settle()
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        refresh()
    }

    // The events are not passed up the responder chain: the notch's own hosting view would read them as
    // the pointer entering or leaving the whole notch.
    override func mouseEntered(with event: NSEvent) {
        isPointerInside = true
        refresh()
    }

    override func mouseExited(with event: NSEvent) {
        isPointerInside = false
        refresh()
    }

    /// The tracking area exists only while "pause on hover" is on, and goes away with the view.
    private func updateHoverTracking(isWanted: Bool) {
        if isWanted, hoverArea == nil {
            let area = NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
            )
            addTrackingArea(area)
            hoverArea = area
        } else if !isWanted, let hoverArea {
            removeTrackingArea(hoverArea)
            self.hoverArea = nil
            isPointerInside = false
        }
    }

    /// Brings the layers in line with the state and the view's size. Cheap when nothing changed.
    private func refresh() {
        guard let state, let window, bounds.width > 2 * Metric.sideMargin else { return }
        let newFormat = Format(
            text: state.text, fontSize: state.fontSize, viewport: bounds.size, scale: window.backingScaleFactor
        )
        withoutImplicitAnimations {
            if newFormat != format {
                typeset(newFormat)
            }
            let plan = TeleprompterScrollPlan(
                distance: scrollDistance, wordCount: state.wordCount, wordsPerMinute: state.wordsPerMinute
            )
            if plan != scroller.plan || restPosition != scroller.restPosition {
                scroller.adopt(plan, restPosition: restPosition)
            }
            aids.layOut(in: bounds, for: state)
            syncMotion()
        }
    }

    private func typeset(_ newFormat: Format) {
        let typesetting = TeleprompterTypesetting(
            text: newFormat.text, fontSize: newFormat.fontSize, columnWidth: newFormat.columnWidth
        )
        scroller.layer.bounds = CGRect(x: 0, y: 0, width: typesetting.columnWidth, height: typesetting.height)
        scroller.layer.sublayers = typesetting.makeStripLayers(scale: newFormat.scale)
        scrollDistance = typesetting.scrollDistance
        format = newFormat
    }

    /// Top-left corner of the text with the first line in the focus band (`y` grows upward).
    private var restPosition: CGPoint {
        CGPoint(x: (bounds.width - scroller.layer.bounds.width) / 2, y: bounds.height - TeleprompterReadingAids.bandTop)
    }

    private var effectiveMotion: TeleprompterMotion {
        guard let state else { return .held }
        if state.motion == .rolling, state.pausesOnHover, isPointerInside { return .held }
        return state.motion
    }

    private func syncMotion() {
        switch effectiveMotion {
        case .rewound:
            guard scroller.isAnimating || scroller.currentProgress != 0 else { return }
            scroller.place(at: 0)
            progressDidSettle?(0)
        case .held:
            guard scroller.isRolling else { return }
            let current = scroller.currentProgress
            scroller.freeze()
            progressDidSettle?(current)
        case .rolling:
            scroller.roll()
        }
    }

    private func withoutImplicitAnimations(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }
}

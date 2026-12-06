import AppKit
import SwiftUI

/// Rain running down the open panel: the motif the default palette is named after.
/// The streaks are a `CAEmitterLayer`, so the render server animates them and no Swift code runs per frame.
/// It stops in two ways: the view only exists while the nook is open, and `isRaining` drops the birth rate
/// to zero whenever the panel is covered or the user is away.
struct RainBackdrop: NSViewRepresentable {
    let streakColor: Color
    let isRaining: Bool

    func makeNSView(context: Context) -> RainView {
        RainView()
    }

    func updateNSView(_ view: RainView, context: Context) {
        view.apply(streakColor: NSColor(streakColor), isRaining: isRaining)
    }
}

final class RainView: NSView {
    private let emitter = CAEmitterLayer()
    private let cell = CAEmitterCell()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        configureCell()
        emitter.emitterShape = .line
        emitter.emitterCells = [cell]
        layer?.addSublayer(emitter)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("RainView is created in code only")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func layout() {
        super.layout()
        emitter.frame = bounds
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.maxY + 12)
        emitter.emitterSize = CGSize(width: bounds.width * 1.2, height: 1)
    }

    func apply(streakColor: NSColor, isRaining: Bool) {
        cell.color = streakColor.cgColor
        emitter.birthRate = isRaining ? 1 : 0
    }

    /// Few, slow streaks: enough to read as rain, cheap enough to leave on.
    private func configureCell() {
        cell.contents = Self.streakImage
        cell.birthRate = 14
        cell.lifetime = 1.6
        cell.velocity = 150
        cell.velocityRange = 50
        cell.emissionLongitude = -.pi / 2 - 0.12
        cell.scale = 0.5
        cell.scaleRange = 0.2
        cell.alphaRange = 0.5
    }

    private static let streakImage: CGImage? = {
        let size = CGSize(width: 2, height: 22)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.white.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
            return true
        }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }()
}

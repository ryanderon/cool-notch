import AppKit
import SwiftUI

/// One eye drawn with Core Animation layers. The tracker sets the resting look directly with implicit
/// animations disabled, so following the cursor never triggers a SwiftUI render; expressions are keyframe
/// animations played by the render server on top of that resting look.
final class EyeLayerView: NSView {
    private static let expressionKey = "eye.expression"

    weak var tracker: EyeTracker?
    var side = EyeSide.left
    private var renderer: EyeRenderer?
    private var style: EyeStyle?
    private var colors: EyeColors?
    private var restingAppearance = EyeAppearance()
    /// The layer of each animated property, by animation index, so every expression animation can be removed.
    private var animatedLayers: [CALayer] = []
    /// The playing loop, kept so it can be rebuilt when the eye changes size: its keyframes hold absolute
    /// positions and sizes, and a loop started before the first layout would otherwise stay sized for zero.
    private var loopingFrames: [EyeAppearance]?
    private var loopDuration: TimeInterval = 0
    private var laidOutSize = CGSize.zero

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(style newStyle: EyeStyle, colors newColors: EyeColors) {
        guard newStyle != style || newColors != colors else { return }
        style = newStyle
        colors = newColors
        renderer?.rootLayer.removeFromSuperlayer()
        let newRenderer = Self.makeRenderer(style: newStyle, colors: newColors)
        layer?.addSublayer(newRenderer.rootLayer)
        renderer = newRenderer
        animatedLayers = []
        // The next layout rebuilds a playing loop on the new renderer's layers.
        laidOutSize = .zero
        needsLayout = true
    }

    private static func makeRenderer(style: EyeStyle, colors: EyeColors) -> EyeRenderer {
        switch style {
        case .googly: GooglyEyeRenderer(look: .googly(colors))
        case .pill: PillEyeRenderer(colors: colors)
        case .cat: GooglyEyeRenderer(look: .cat(colors))
        case .hearts: GooglyEyeRenderer(look: .hearts(colors))
        case .sleepy: GooglyEyeRenderer(look: .sleepy(colors))
        case .pixel: PixelEyeRenderer(colors: colors)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            tracker?.unregister(self)
        } else {
            tracker?.register(self)
        }
    }

    override func layout() {
        super.layout()
        guard let renderer else { return }
        withoutAnimation {
            renderer.rootLayer.frame = bounds
            renderer.layout(in: bounds, contentsScale: window?.backingScaleFactor ?? 2)
        }
        show(restingAppearance)
        guard bounds.size != laidOutSize else { return }
        laidOutSize = bounds.size
        if let loopingFrames {
            play(loopingFrames, duration: loopDuration, repeats: true)
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Clicking an eye pokes it instead of opening the nook. An eye without a tracker (the preview in
    /// Settings) pokes itself; the animation is a one-shot the render server drops when it ends.
    override func mouseDown(with event: NSEvent) {
        if let tracker {
            tracker.play(.poke)
        } else {
            let frames = EyeTimeline.frames(of: .poke, side: side, resting: restingAppearance)
            play(frames, duration: EyeTimeline.animationDuration(of: .poke), repeats: false)
        }
    }

    var centerOnScreen: CGPoint? {
        guard let window else { return nil }
        let centerInWindow = convert(CGPoint(x: bounds.midX, y: bounds.midY), to: nil)
        return window.convertPoint(toScreen: centerInWindow)
    }

    /// The look the eye returns to whenever no expression is playing.
    func show(_ appearance: EyeAppearance) {
        restingAppearance = appearance
        guard let renderer else { return }
        withoutAnimation {
            for property in renderer.properties(for: appearance, side: side) {
                property.layer.setValue(property.value, forKeyPath: property.keyPath)
            }
        }
    }

    /// One keyframe animation per layer property, all sampled from the same frames.
    func play(_ frames: [EyeAppearance], duration: TimeInterval, repeats: Bool) {
        stopExpression()
        if repeats {
            loopingFrames = frames
            loopDuration = duration
        }
        guard let renderer, frames.count > 1 else { return }
        let samples = frames.map { renderer.properties(for: $0, side: side) }
        guard let first = samples.first else { return }
        for (index, property) in first.enumerated() {
            let animation = CAKeyframeAnimation(keyPath: property.keyPath)
            animation.values = samples.map { $0[index].value }
            animation.duration = duration
            animation.repeatCount = repeats ? .infinity : 1
            if renderer.prefersSteppedAnimation {
                animation.calculationMode = .discrete
            }
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 30, preferred: 30)
            property.layer.add(animation, forKey: "\(Self.expressionKey).\(index)")
        }
        animatedLayers = first.map(\.layer)
    }

    func stopExpression() {
        for (index, layer) in animatedLayers.enumerated() {
            layer.removeAnimation(forKey: "\(Self.expressionKey).\(index)")
        }
        animatedLayers = []
        loopingFrames = nil
    }

    private func withoutAnimation(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }
}

struct EyeView: NSViewRepresentable {
    @Environment(AppModel.self) private var model
    let side: EyeSide

    func makeNSView(context: Context) -> EyeLayerView {
        let view = EyeLayerView()
        view.side = side
        view.tracker = model.eyeTracker
        return view
    }

    func updateNSView(_ view: EyeLayerView, context: Context) {
        view.configure(style: model.settings.eye.style, colors: model.eyeColors)
    }
}

/// Two eyes side by side, used on the closed notch wings and in the open panel header.
struct EyePair: View {
    let diameter: CGFloat

    var body: some View {
        HStack(spacing: diameter * 0.3) {
            EyeView(side: .left)
            EyeView(side: .right)
        }
        .frame(width: diameter * 2.3, height: diameter)
    }
}

/// One eye for the Settings preview: the chosen style and colors, looking slightly aside. It is not
/// registered with the tracker, so it starts no mouse monitor and no timer; a click pokes it once.
struct EyePreview: NSViewRepresentable {
    let side: EyeSide
    let style: EyeStyle
    let colors: EyeColors

    func makeNSView(context: Context) -> EyeLayerView {
        let view = EyeLayerView()
        view.side = side
        view.show(EyeAppearance(gazeX: 0.45, gazeY: 0.2))
        return view
    }

    func updateNSView(_ view: EyeLayerView, context: Context) {
        view.configure(style: style, colors: colors)
    }
}

import AppKit
import SwiftUI

/// SwiftUI wrapper around a layer-backed view, so the visualizer's motion never re-renders SwiftUI.
struct MediaVisualizer: NSViewRepresentable {
    let effect: MediaEffect
    let colors: [CGColor]
    let pose: VisualizerPose

    func makeNSView(context: Context) -> MediaVisualizerView {
        MediaVisualizerView()
    }

    func updateNSView(_ view: MediaVisualizerView, context: Context) {
        view.configure(MediaVisualizerView.Configuration(effect: effect, colors: colors), pose: pose)
    }
}

final class MediaVisualizerView: NSView {
    /// Changing either rebuilds the effect; a new pose only starts or stops the existing one.
    struct Configuration: Equatable {
        let effect: MediaEffect
        let colors: [CGColor]
    }

    private var configuration: Configuration?
    private var pose = VisualizerPose.resting
    private var effect: VisualizerEffect?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(_ newConfiguration: Configuration, pose newPose: VisualizerPose) {
        if newConfiguration != configuration {
            configuration = newConfiguration
            pose = newPose
            rebuild()
        } else if newPose != pose {
            pose = newPose
            effect?.show(newPose)
        }
    }

    override func layout() {
        super.layout()
        if let effect {
            place(effect.layer)
        } else {
            rebuild()
        }
    }

    /// Rebuilding is cheap and only happens on configuration changes, never per frame.
    private func rebuild() {
        effect?.layer.removeFromSuperlayer()
        effect = nil
        guard let configuration, bounds.width > 0, bounds.height > 0 else { return }
        let newEffect = VisualizerLayers.make(configuration.effect, colors: configuration.colors)
        place(newEffect.layer)
        layer?.addSublayer(newEffect.layer)
        effect = newEffect
        // A new effect is built at rest, so only the other two poses need to be shown.
        if pose != .resting {
            newEffect.show(pose)
        }
    }

    /// The effect is drawn at its design size and scaled uniformly to fit, centered.
    private func place(_ effectLayer: CALayer) {
        let design = VisualizerLayers.designBox.size
        let scale = min(bounds.width / design.width, bounds.height / design.height)
        VisualizerLayers.setWithoutAnimation {
            effectLayer.position = CGPoint(x: bounds.midX, y: bounds.midY)
            effectLayer.transform = CATransform3DMakeScale(scale, scale, 1)
        }
    }
}

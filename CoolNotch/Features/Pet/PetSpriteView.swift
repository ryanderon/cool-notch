import AppKit
import SwiftUI

/// How fast a sprite's frames play and how often they repeat before the layer rests on the first frame.
struct SpritePlayback: Equatable {
    let framesPerSecond: Double
    let repeatCount: Float

    static let pet = SpritePlayback(framesPerSecond: PetAnimation.framesPerSecond, repeatCount: .infinity)
}

/// Shows a sprite animation on a CALayer. Multi-frame animations are a discrete keyframe animation of
/// `contents` played by the render server; single-frame states are just a static image.
struct PetSpriteView: NSViewRepresentable {
    let frames: [CGImage]
    let isAnimating: Bool
    var playback = SpritePlayback.pet

    func makeNSView(context: Context) -> PetSpriteLayerView {
        PetSpriteLayerView()
    }

    func updateNSView(_ view: PetSpriteLayerView, context: Context) {
        view.show(frames: frames, playback: isAnimating ? playback : nil)
    }
}

final class PetSpriteLayerView: NSView {
    private static let animationKey = "frames"
    private var shownFrames: [CGImage] = []
    private var playback: SpritePlayback?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.contentsGravity = .resizeAspect
        layer?.magnificationFilter = .nearest
    }

    required init?(coder: NSCoder) {
        nil
    }

    /// A nil `playback` shows the first frame and nothing moves.
    func show(frames: [CGImage], playback: SpritePlayback?) {
        guard frames != shownFrames || playback != self.playback else { return }
        shownFrames = frames
        self.playback = playback
        layer?.removeAnimation(forKey: Self.animationKey)
        layer?.contents = frames.first
        guard let playback, frames.count > 1 else { return }
        let animation = CAKeyframeAnimation(keyPath: "contents")
        animation.values = frames
        animation.calculationMode = .discrete
        animation.duration = Double(frames.count) / playback.framesPerSecond
        animation.repeatCount = playback.repeatCount
        animation.preferredFrameRateRange = CAFrameRateRange(
            minimum: 1,
            maximum: Float(playback.framesPerSecond),
            preferred: Float(playback.framesPerSecond)
        )
        layer?.add(animation, forKey: Self.animationKey)
    }
}

/// The pet as it currently looks, for any size. Shows an empty spot (paw prints) while it has run away.
struct PetAvatar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let pet: PetStore
    let sprites: PetSpriteSheet
    let surroundings: PetSurroundings
    let size: CGFloat

    var body: some View {
        if let animation = pet.currentAnimation(in: surroundings) {
            PetSpriteView(
                frames: sprites.frames(for: animation, wearing: pet.state.accessory),
                isAnimating: model.isNotchVisibleToUser
            )
            .frame(width: size, height: size)
        } else {
            Image(systemName: "pawprint")
                .font(.system(size: size * 0.4))
                .foregroundStyle(theme.muted)
                .frame(width: size, height: size)
        }
    }
}

extension PetStore {
    /// What the pet is doing right now, or nil while it has run away.
    func currentAnimation(in surroundings: PetSurroundings) -> PetAnimation? {
        let mood = state.mood(at: Date(), isMusicPlaying: surroundings.isMusicPlaying)
        return PetAnimation.current(mood: mood, reaction: reaction, surroundings: surroundings)
    }
}

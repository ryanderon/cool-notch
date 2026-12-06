import SwiftUI

/// Rendered frames for the characters one view shows, drawn on first use. It lives in that view's state,
/// so the bitmaps (16 x 16, 1 KB each) go away with the view. A palette change empties it.
final class ClaudeCharacterSheet {
    private struct Key: Hashable {
        let look: ClaudeCharacterLook
        let pose: ClaudeCharacterPose
    }

    private var palette: LofiPalette?
    private var cache: [Key: [CGImage]] = [:]

    func frames(for look: ClaudeCharacterLook, pose: ClaudeCharacterPose, palette: LofiPalette) -> [CGImage] {
        if palette != self.palette {
            cache = [:]
            self.palette = palette
        }
        let key = Key(look: look, pose: pose)
        if let cached = cache[key] { return cached }
        let frames = ClaudeCharacterArt.frames(for: look, pose: pose, palette: palette).compactMap { $0.makeImage() }
        cache[key] = frames
        return frames
    }
}

/// One agent as a character. `seed` is the id its looks come from: a session id or a subagent id.
struct ClaudeCharacterView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let seed: String
    let pose: ClaudeCharacterPose
    let size: CGFloat
    @State private var sheet = ClaudeCharacterSheet()

    var body: some View {
        PetSpriteView(
            frames: sheet.frames(for: ClaudeCharacterLook(seed: seed), pose: pose, palette: theme.palette),
            // Stop points: the loop ends with the pose, when the notch is hidden, and under Reduce Motion.
            isAnimating: pose.playback != nil && model.isNotchVisibleToUser && !reduceMotion,
            playback: pose.playback ?? .pet
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

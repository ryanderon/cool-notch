import SwiftUI

/// The visualizer for whatever is playing, with the user's effect and colors.
///
/// Stop point: the loop runs only while a track plays and the notch is visible to the user. In every
/// other case the effect holds no animation, and closing the notch removes the view and its layers.
struct NowPlayingEqualizer: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let settings = model.settings.liveActivities
        MediaVisualizer(
            effect: settings.mediaEffect,
            colors: model.media.visualizerColors(for: settings, palette: theme.palette),
            pose: VisualizerPose(VisualizerPose.Conditions(
                isPlaying: model.media.nowPlaying?.isPlaying == true,
                isVisibleToUser: model.isNotchVisibleToUser,
                reducesMotion: reduceMotion
            ))
        )
        .accessibilityHidden(true)
    }
}

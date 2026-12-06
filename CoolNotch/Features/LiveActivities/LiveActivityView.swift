import SwiftUI

/// A live activity widens the notch just enough for two compact wings; the physical notch stays black in the
/// middle. After a song change the media activity also shows the title underneath for a moment.
struct LiveActivityView: View {
    @Environment(AppModel.self) private var model
    let activity: LiveActivity
    let layout: NotchLayout

    private var insets: LiveActivityInsets { layout.liveActivityInsets }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                leading
                    .padding(.leading, insets.leadingOuter)
                    .padding(.trailing, insets.leadingInner)
                    .frame(width: layout.leadingWingWidth(for: activity), height: layout.barHeight, alignment: .leading)
                Color.clear.frame(width: layout.notchSize.width)
                trailing
                    .frame(width: layout.trailingWingWidth(for: activity), height: layout.barHeight, alignment: .trailing)
            }
            .frame(height: layout.barHeight)
            if activity == .media && model.trackTitleWidth != nil {
                TrackTitleBanner()
                    .frame(height: NotchLayout.trackTitleHeight)
                    .transition(.opacity.combined(with: .offset(y: -6)).animation(.notchTab.delay(0.08)))
            }
            if case .claudeCode(let status) = activity, layout.showsPermissionBanner(for: activity) {
                ClaudePermissionBanner(status: status)
                    .frame(height: NotchLayout.permissionBannerSize.height)
                    .transition(.opacity.combined(with: .offset(y: -6)).animation(.notchTab.delay(0.08)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { model.coordinator.activityTapped() }
    }

    /// The equalizer pads itself, so its whole wing is the play/pause target.
    @ViewBuilder
    private var trailing: some View {
        if activity == .media {
            MediaActivityButton(layout: layout)
        } else {
            trailingValue
                .padding(.leading, insets.trailingInner)
                .padding(.trailing, insets.trailingOuter)
        }
    }

    @ViewBuilder
    private var leading: some View {
        switch activity {
        case .media: MediaArtworkThumbnail(size: layout.liveActivityContentSide)
        case .filesTray: ActivityIcon(systemImage: "tray.full.fill", tone: activity.tone)
        case .calendar: ActivityIcon(systemImage: "calendar", tone: activity.tone)
        case .newUpdate: ActivityIcon(systemImage: "arrow.down.circle.fill", tone: activity.tone)
        case .bluetooth(let event): ActivityIcon(systemImage: event.deviceKind.systemImage, tone: .plain)
        case .battery(let event): ActivityIcon(systemImage: event.systemImage, tone: event.tone)
        case .timerEnded: ActivityIcon(systemImage: "timer", tone: activity.tone)
        case .claudeCode(let status): ClaudeActivityIcon(status: status, side: layout.liveActivityContentSide)
        case .volume(let event): ActivityIcon(systemImage: event.systemImage, tone: activity.tone)
        case .brightness(let event): ActivityIcon(systemImage: event.systemImage, tone: activity.tone)
        }
    }

    @ViewBuilder
    private var trailingValue: some View {
        switch activity {
        case .media:
            EmptyView()
        case .filesTray(let count):
            ActivityText(text: "\(count)", tone: activity.tone)
        case .calendar(let event):
            ActivityText(text: event.startDate.formatted(date: .omitted, time: .shortened), tone: activity.tone)
        case .newUpdate(let version):
            ActivityText(text: version, tone: activity.tone)
        case .bluetooth(let event):
            ActivityIcon(
                systemImage: event.isConnected ? "checkmark.circle.fill" : "xmark.circle.fill",
                tone: activity.tone
            )
        case .battery(let event):
            ActivityText(text: "\(event.level)%", tone: event.levelTone)
        case .timerEnded:
            ActivityIcon(systemImage: "checkmark.circle.fill", tone: activity.tone)
        case .claudeCode(let status):
            ClaudeActivityDetail(status: status)
        case .volume(let event):
            ActivityLevelBar(level: activity.keyLevel ?? 0, tone: event.isSilent ? .quiet : .accent)
                .accessibilityElement()
                .accessibilityLabel(event.isMuted ? "Muted" : "Volume \(event.percent) percent")
        case .brightness(let event):
            ActivityLevelBar(level: event.level, tone: .energy)
                .accessibilityElement()
                .accessibilityLabel("Brightness \(event.percent) percent")
        }
    }
}

/// "Title Artist" under the media activity; long titles are truncated rather than scrolled,
/// so the banner costs no animation. The notch widens to the measured text width (see `textWidth(for:)`).
struct TrackTitleBanner: View {
    private static let fontSize: CGFloat = 13
    private static let spacing: CGFloat = 6

    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme

    var body: some View {
        if let track = model.media.nowPlaying {
            HStack(spacing: Self.spacing) {
                Text(track.displayTitle)
                    .font(LofiFont.label(Self.fontSize, weight: .semibold))
                    .foregroundStyle(theme.text)
                    .layoutPriority(1)
                Text(track.displayArtist)
                    .font(LofiFont.label(Self.fontSize, weight: .regular))
                    .foregroundStyle(theme.muted)
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, NotchLayout.trackTitleMargin)
        }
    }

    /// Measured with the AppKit twins of the fonts the banner draws with (`LofiFont.label` is the system
    /// font), so the notch grows exactly as wide as the text.
    static func textWidth(for track: NowPlaying) -> CGFloat {
        let title = NSAttributedString(
            string: track.displayTitle,
            attributes: [.font: NSFont.systemFont(ofSize: fontSize, weight: .semibold)]
        )
        let artist = NSAttributedString(
            string: track.displayArtist,
            attributes: [.font: NSFont.systemFont(ofSize: fontSize, weight: .regular)]
        )
        return ceil(title.size().width + spacing + artist.size().width)
    }
}

/// The equalizer is its own play/pause button; the rest of the activity opens the nook.
private struct MediaActivityButton: View {
    @Environment(AppModel.self) private var model
    let layout: NotchLayout

    var body: some View {
        let isPlaying = model.media.nowPlaying?.isPlaying == true
        let insets = layout.liveActivityInsets
        NowPlayingEqualizer()
            .frame(width: layout.equalizerSize.width, height: layout.equalizerSize.height)
            .padding(.leading, insets.trailingInner)
            .padding(.trailing, insets.trailingOuter)
            .frame(height: layout.barHeight)
            .contentShape(Rectangle())
            .onTapGesture { model.perform(.playPause) }
            .help(isPlaying ? "Pause" : "Play")
            .accessibilityElement()
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.perform(.playPause) }
    }
}

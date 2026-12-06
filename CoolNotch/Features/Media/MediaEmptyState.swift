import AppKit
import SwiftUI

/// Why there is no track to show, and the one thing that fixes it.
enum MediaAbsence: Equatable {
    /// Every player is switched off in Settings.
    case noPlayerEnabled
    /// The preferred player is not open.
    case playerNotRunning(MediaPlayer)
    /// The player is open but has nothing loaded.
    case nothingPlaying(MediaPlayer)
    /// Only browsers are enabled; there is no single app to offer.
    case nothingPlayingInBrowsers

    init(enabledPlayers: Set<MediaPlayerGroup>, isRunning: (MediaPlayer) -> Bool) {
        guard !enabledPlayers.isEmpty else {
            self = .noPlayerEnabled
            return
        }
        guard let player = Self.preferredPlayer(among: enabledPlayers) else {
            self = .nothingPlayingInBrowsers
            return
        }
        self = isRunning(player) ? .nothingPlaying(player) : .playerNotRunning(player)
    }

    /// Spotify when it is enabled, otherwise Apple Music.
    private static func preferredPlayer(among enabledPlayers: Set<MediaPlayerGroup>) -> MediaPlayer? {
        if enabledPlayers.contains(.spotify) { return .spotify }
        return enabledPlayers.contains(.appleMusic) ? .appleMusic : nil
    }

    var message: String {
        switch self {
        case .noPlayerEnabled: "No media player turned on"
        case .playerNotRunning: "No app seems to be running"
        case .nothingPlaying: "Nothing playing"
        case .nothingPlayingInBrowsers: "Nothing playing in your browsers"
        }
    }

    var actionTitle: String? {
        switch self {
        case .noPlayerEnabled: "Choose Players"
        case .playerNotRunning(let player), .nothingPlaying(let player): "Open \(player.title)"
        case .nothingPlayingInBrowsers: nil
        }
    }
}

/// Shown by the nook widget and the Music tab when no track is known.
struct MediaEmptyState: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let absence = MediaAbsence(enabledPlayers: model.settings.general.mediaPlayers) {
            AppleScriptRunner.isRunning($0.bundleIdentifier)
        }
        WidgetMessage(
            systemImage: "music.note",
            message: absence.message,
            actionTitle: absence.actionTitle,
            action: { resolve(absence) }
        )
    }

    private func resolve(_ absence: MediaAbsence) {
        switch absence {
        case .noPlayerEnabled:
            model.openSettings(showing: .general)
        case .playerNotRunning(let player), .nothingPlaying(let player):
            open(player)
        case .nothingPlayingInBrowsers:
            break
        }
    }

    private func open(_ player: MediaPlayer) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.bundleIdentifier) else {
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

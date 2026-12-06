import AppKit
import SwiftUI

/// The big cover with the icon of the app it plays from on its bottom trailing corner.
struct PlayerArtwork: View {
    /// The badge sticks out past the cover's corner by this share of its own size.
    private static let badgeOverhang: CGFloat = 0.16

    let player: MediaPlayer
    let size: CGFloat

    var body: some View {
        let badgeSize = (size * 0.3).rounded()
        MediaArtworkThumbnail(size: size)
            .overlay(alignment: .bottomTrailing) {
                PlayerAppBadge(player: player, size: badgeSize)
                    .offset(x: badgeSize * Self.badgeOverhang, y: badgeSize * Self.badgeOverhang)
            }
    }
}

/// The player's own icon, read from the installed app, so no brand artwork ships with CoolNotch.
/// Nothing is drawn when the app cannot be found (demo mode on a Mac without it).
private struct PlayerAppBadge: View {
    /// App icons carry a transparent margin of about a tenth on every side; drawing them larger than the
    /// badge's layout size makes the visible tile fill it.
    private static let iconBleed: CGFloat = 1.22

    let player: MediaPlayer
    let size: CGFloat
    @State private var icon: NSImage?

    var body: some View {
        ZStack {
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size * Self.iconBleed, height: size * Self.iconBleed)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .animation(.notchTab, value: icon != nil)
        .task(id: player) { icon = Self.installedIcon(of: player) }
        .accessibilityHidden(true)
    }

    private static func installedIcon(of player: MediaPlayer) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.bundleIdentifier)
            .map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}

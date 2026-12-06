import SwiftUI

enum TrayTileEmphasis {
    case resting
    /// Part of an unfolded stack.
    case grouped
    case hovered
}

/// The shared shape of every tray tile: artwork on top, two caption lines below.
struct TrayTileChrome<Artwork: View, Caption: View>: View {
    /// How far a tile lifts toward the pointer.
    private static var hoverScale: CGFloat { 1.03 }

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let emphasis: TrayTileEmphasis
    @ViewBuilder let artwork: Artwork
    @ViewBuilder let caption: Caption

    /// The lift is applied here, under the tile's overlays, because the drag source on top of it is an
    /// AppKit view and must keep its real frame.
    var body: some View {
        VStack(spacing: 4) {
            artwork
                .frame(width: TrayTileMetric.thumbnailSide, height: TrayTileMetric.thumbnailSide)
            caption
                .frame(height: TrayTileMetric.captionHeight, alignment: .top)
        }
        .padding(TrayTileMetric.inset)
        .frame(width: TrayTileMetric.width)
        .background(fill, in: RoundedRectangle(cornerRadius: LofiMetric.cardRadius, style: .continuous))
        .scaleEffect(emphasis == .hovered && !reduceMotion ? Self.hoverScale : 1)
    }

    private var fill: Color {
        switch emphasis {
        case .resting: .clear
        case .grouped: theme.surface
        case .hovered: theme.raised
        }
    }
}

struct TrayThumbnail: View {
    @Environment(\.lofi) private var theme
    let image: NSImage?
    /// Shown until the QuickLook thumbnail is in, and for a file that is gone.
    let placeholderSymbol: String

    var body: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Image(systemName: placeholderSymbol)
                .font(.system(size: 26))
                .foregroundStyle(theme.muted)
        }
    }
}

/// The first file of a stack with two card outlines peeking out behind it.
struct TrayStackArtwork: View {
    @Environment(\.lofi) private var theme
    let image: NSImage?

    var body: some View {
        ZStack {
            card.fill(theme.line).offset(x: 6, y: -5)
            card.fill(theme.raised).offset(x: 3, y: -2.5)
                .overlay(card.strokeBorder(theme.line, lineWidth: 0.5).offset(x: 3, y: -2.5))
            TrayThumbnail(image: image, placeholderSymbol: "doc")
                .padding(.top, 6)
                .padding(.trailing, 6)
        }
    }

    private var card: RoundedRectangle {
        RoundedRectangle(cornerRadius: LofiMetric.controlRadius, style: .continuous)
    }
}

/// The name under a tile. A second line carries a detail (the first file of a stack) or a problem
/// ("Missing"); without one the name gets both lines.
struct TrayTileCaption: View {
    @Environment(\.lofi) private var theme
    let name: String
    var detail: String?
    var problem: String?

    var body: some View {
        VStack(spacing: 1) {
            Text(name)
                .font(LofiFont.label(11))
                .foregroundStyle(problem == nil ? theme.text : theme.muted)
                .lineLimit(detail == nil && problem == nil ? 2 : 1)
                .truncationMode(.middle)
                .multilineTextAlignment(.center)
            if let problem {
                Text(problem)
                    .font(LofiFont.label(11, weight: .semibold))
                    .foregroundStyle(theme.signal)
            } else if let detail {
                Text(detail)
                    .font(LofiFont.label(11, weight: .regular))
                    .foregroundStyle(theme.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The hover actions of a tile, in the place of its caption.
struct TrayActionRow: View {
    @Environment(\.lofi) private var theme
    let actions: [TrayAction]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(actions) { action in
                RowGlyphButton(systemImage: action.systemImage, tint: theme.text, action: action.perform)
                    .help(action.title)
                    .accessibilityLabel(action.title)
            }
        }
        .frame(height: TrayTileMetric.captionHeight)
        .padding(.bottom, TrayTileMetric.inset)
    }
}

/// Apple Intelligence actions for a readable file.
struct TrayAssistantMenu: View {
    @Environment(AppModel.self) private var model
    let fileURL: URL

    var body: some View {
        Menu {
            ForEach(TrayAssistantAction.available(systemLanguage: Locale.current.language)) { action in
                Button { model.trayAssistant.run(action, on: fileURL) } label: {
                    Label(action.title, systemImage: action.systemImage)
                }
            }
        } label: {
            Image(systemName: "text.quote")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(NotchIconButtonStyle(size: 18))
        .help("Summarize, translate, or pull out to-dos.")
        .accessibilityLabel("Apple Intelligence")
    }
}

extension View {
    /// One spring for everything a tile changes under the pointer: the lift, the brighter fill, and the
    /// actions taking the caption's place. It settles a moment after the pointer arrives or leaves.
    func trayHoverSpring(_ isHovering: Bool) -> some View {
        modifier(TrayHoverSpring(isHovering: isHovering))
    }
}

private struct TrayHoverSpring: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isHovering: Bool

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? .smooth(duration: 0.15) : .notchHover, value: isHovering)
    }
}

extension AnyTransition {
    /// Hover actions rise into the caption's place.
    static var trayHoverControl: AnyTransition {
        .opacity.combined(with: .offset(y: 5))
    }
}

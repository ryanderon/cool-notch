import SwiftUI

/// Appears while a drag hovers the notch. The tiles only draw: the hosting view receives the drop and
/// `DropAreaLayout` decides which tile it belongs to, so this view and the drop always agree.
struct DropAreaView: View {
    @Environment(AppModel.self) private var model
    let layout: NotchLayout

    var body: some View {
        DropAreaTiles(
            area: DropAreaLayout(notchLayout: layout, mode: model.dropAreaMode),
            content: model.drops.draggedContent,
            target: model.drops.target,
            trayItemCount: model.tray.items.count
        )
    }
}

/// The drop area for one moment of a drag, drawn from plain values.
struct DropAreaTiles: View {
    let area: DropAreaLayout
    /// Nil for the instant between the drag leaving and the area closing.
    let content: DroppedContent?
    let target: DropTarget
    let trayItemCount: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            DropTile(
                kind: .tray(itemCount: area.mode == .trayOnly ? trayItemCount : 0),
                caption: content.map { "Keeps \($0.summary)" } ?? "Drop to keep it here",
                emphasis: target == .tray ? .targeted : .resting
            )
            .placed(in: area.trayFrame)
            if let airDropFrame = area.airDropFrame {
                DropTile(kind: .airDrop, caption: airDropCaption, emphasis: airDropEmphasis)
                    .placed(in: airDropFrame)
            }
        }
        .frame(width: area.size.width, height: area.size.height, alignment: .topLeading)
    }

    private var airDropCaption: String {
        guard let content else { return "Drop to send it" }
        switch AirDropAvailability(content) {
        case .available: return "Sends \(content.summary)"
        case .unavailable(let reason): return reason
        }
    }

    private var airDropEmphasis: DropTile.Emphasis {
        if let content, !AirDropAvailability(content).isAvailable { return .unavailable }
        return target == .airDrop ? .targeted : .resting
    }
}

private extension View {
    func placed(in frame: CGRect) -> some View {
        self.frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
    }
}

/// One drop target. The tray is an empty outlined slot waiting to be filled; AirDrop carries the accent
/// because it is the tile that sends something away.
struct DropTile: View {
    enum Kind: Equatable {
        /// `itemCount` is shown when the tray is the only target, so the user sees what is already inside.
        case tray(itemCount: Int)
        case airDrop
    }

    enum Emphasis: Equatable {
        case resting
        /// The drop lands here if released now.
        case targeted
        /// This tile can't take what is being dragged.
        case unavailable
    }

    /// How far the tile under the drag lifts. The hover spring overshoots it once, which reads as a pulse.
    private static let targetedScale: CGFloat = 1.03

    @Environment(\.lofi) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let kind: Kind
    let caption: String
    let emphasis: Emphasis

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(iconColor)
                    .frame(height: 26, alignment: .leading)
                Text(title)
                    .font(LofiFont.label(15, weight: .semibold))
                    .foregroundStyle(emphasis == .unavailable ? theme.muted : theme.text)
                Text(caption)
                    .font(LofiFont.label(12, weight: .regular))
                    .foregroundStyle(captionColor)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if case .tray(let itemCount) = kind, itemCount > 0 {
                TrayContentsBadge(itemCount: itemCount)
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tileShape.fill(fill))
        .overlay(tileShape.strokeBorder(stroke, style: strokeStyle))
        .scaleEffect(emphasis == .targeted && !reduceMotion ? Self.targetedScale : 1)
        // Runs once each time the drag crosses onto or off this tile, then rests.
        .animation(reduceMotion ? .smooth(duration: 0.15) : .notchHover, value: emphasis)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch kind {
        case .tray: "Files Tray"
        case .airDrop: "AirDrop"
        }
    }

    private var systemImage: String {
        switch kind {
        case .tray: "tray.and.arrow.down"
        // SF Symbols has no AirDrop glyph; radio waves are the closest it offers.
        case .airDrop: "dot.radiowaves.left.and.right"
        }
    }

    /// On the highlighted tile the caption is what the release will do, so it reads at full strength.
    private var captionColor: Color {
        switch emphasis {
        case .resting: theme.muted
        case .targeted: theme.text
        case .unavailable: theme.signal
        }
    }

    private var iconColor: Color {
        switch (kind, emphasis) {
        case (_, .unavailable): theme.muted
        case (.airDrop, _), (.tray, .targeted): theme.accent
        case (.tray, .resting): theme.muted
        }
    }

    private var fill: Color {
        switch (kind, emphasis) {
        case (_, .unavailable): theme.surface.opacity(0.5)
        case (.airDrop, .targeted): theme.accent.opacity(0.34)
        case (.airDrop, .resting): theme.accent.opacity(0.14)
        case (.tray, .targeted): theme.raised
        case (.tray, .resting): theme.surface.opacity(0.35)
        }
    }

    private var stroke: Color {
        switch (kind, emphasis) {
        case (_, .targeted): theme.accent
        case (.tray, _): theme.muted.opacity(0.7)
        case (.airDrop, _): .clear
        }
    }

    /// Dashes mark the tray as a slot to fill, like the outline of a missing sticker.
    private var strokeStyle: StrokeStyle {
        switch kind {
        case .tray: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [5, 5])
        case .airDrop: StrokeStyle(lineWidth: 1.2)
        }
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: LofiMetric.cardRadius, style: .continuous)
    }
}

private struct TrayContentsBadge: View {
    @Environment(\.lofi) private var theme
    let itemCount: Int

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("\(itemCount)")
                .font(LofiFont.counter(22))
                .foregroundStyle(theme.text)
            Text("Already inside")
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.muted)
        }
    }
}

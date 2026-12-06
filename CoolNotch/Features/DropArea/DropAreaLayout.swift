import CoreGraphics

enum DropTarget: Equatable {
    case tray
    case airDrop
}

/// Where the drop area's tiles sit inside the notch shape, with the origin at the shape's top-left corner.
/// The view draws from these frames and the drag code hit-tests against them, so the highlighted tile is
/// always the one that receives the drop.
struct DropAreaLayout: Equatable {
    enum Mode: Equatable {
        /// Two tiles: the tray and AirDrop.
        case chooser
        /// "Drop straight into the Tray": the tray is the only target.
        case trayOnly
    }

    static let tileSpacing: CGFloat = 8
    /// Tiles keep clear of the shape's rounded bottom corners even when the user sets no content padding.
    static let minimumInset: CGFloat = 8

    let size: CGSize
    let barHeight: CGFloat
    let contentPadding: CGFloat
    let mode: Mode

    private var inset: CGFloat { max(contentPadding, Self.minimumInset) }

    /// Everything below the bar that covers the physical notch.
    var tilesFrame: CGRect {
        CGRect(
            x: inset,
            y: barHeight,
            width: max(size.width - 2 * inset, 0),
            height: max(size.height - barHeight - inset, 0)
        )
    }

    var trayFrame: CGRect {
        switch mode {
        case .trayOnly: tilesFrame
        case .chooser: tilesFrame.divided(atDistance: tileWidth, from: .minXEdge).slice
        }
    }

    var airDropFrame: CGRect? {
        switch mode {
        case .trayOnly: nil
        case .chooser: tilesFrame.divided(atDistance: tileWidth, from: .maxXEdge).slice
        }
    }

    /// A drop lands in the tray unless it is released on an AirDrop tile that can send it: the bar, the gap
    /// between the tiles and the margins all count as the tray, so no drop on the notch is ever lost.
    func target(at point: CGPoint, airDrop: AirDropAvailability) -> DropTarget {
        guard airDrop.isAvailable, let airDropFrame, airDropFrame.contains(point) else { return .tray }
        return .airDrop
    }

    private var tileWidth: CGFloat {
        max((tilesFrame.width - Self.tileSpacing) / 2, 0)
    }
}

extension DropAreaLayout {
    init(notchLayout: NotchLayout, mode: Mode) {
        self.init(
            size: notchLayout.size(for: .dropArea, isHovering: false),
            barHeight: notchLayout.barHeight,
            contentPadding: notchLayout.contentPadding,
            mode: mode
        )
    }
}

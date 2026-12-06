import CoreGraphics

/// Sizes of the notch shape in every presentation. Pure so the window, tracking area,
/// and SwiftUI view all agree on the same numbers.
struct NotchLayout: Equatable {
    static let cellWidth: CGFloat = 40
    static let dividerWidth: CGFloat = 9
    static let contentHeight: CGFloat = 140
    static let dropAreaHeight: CGFloat = 96
    static let companionWingWidth: CGFloat = 34
    static let hoverGrowth = CGSize(width: 16, height: 4)
    static let trackTitleHeight: CGFloat = 24
    /// Horizontal room around the title text, enough to clear the rounded bottom corners.
    static let trackTitleMargin: CGFloat = 24
    /// Long titles are truncated beyond this width rather than stretching across the menu bar.
    static let maximumTrackTitleWidth: CGFloat = 460
    /// The row under the Claude Code activity that holds a permission request and its two answers.
    static let permissionBannerSize = CGSize(width: 420, height: 40)
    /// Enough to clear the rounded bottom corners.
    static let permissionBannerMargin: CGFloat = 16

    /// Space the open panel keeps on each side of the physical notch, so even a one-widget nook is wider
    /// than the tab bar floating under it.
    static let headerWingWidth: CGFloat = 120
    /// Music, Calendar, and Claude each fill the panel on their own, as wide as the default Tray.
    static let singleTabWidthInCells = 11
    /// The tab bar is a separate pill that floats under the open panel.
    static let tabBarHeight: CGFloat = 38
    static let tabBarGap: CGFloat = 10
    /// The teleprompter is a narrow column: short lines keep the eyes on the camera above it.
    static let teleprompterSize = CGSize(width: 460, height: 128)
    /// Room the attention glow needs around the shape so the panel edge never clips it.
    static let glowMargin: CGFloat = 24

    static let smallestContentSide: CGFloat = 8
    /// Width and height of the equalizer as fractions of the content side (18 x 16 pt beside 22 pt artwork).
    static let equalizerProportions = CGSize(width: 18.0 / 22.0, height: 16.0 / 22.0)

    /// The handler pill is only a few points tall; live activities and the panel header need a real bar height.
    static let minimumBarHeight: CGFloat = 28

    let notchSize: CGSize
    let contentPadding: CGFloat
    let nookWidgetWidths: [Int]
    let showsDividers: Bool
    let trayWidth: Int
    let dropAreaWidth: Int
    let hasCompanionWings: Bool
    /// The user's spacing around what sits left and right of the notch in a live activity.
    var liveActivityInsets = LiveActivityInsets.standard

    var barHeight: CGFloat { max(notchSize.height, Self.minimumBarHeight) }

    /// The side of the square the left content (album artwork, an icon) fits in: the bar minus the vertical
    /// spacing. Never smaller than a readable glyph, whatever the spacing.
    var liveActivityContentSide: CGFloat {
        max(barHeight - 2 * liveActivityInsets.vertical, Self.smallestContentSide)
    }

    /// The equalizer is a little narrower than it is tall; its width follows the content side so the
    /// right-hand spacing is measured from the bars themselves, not from an invisible box around them.
    var equalizerSize: CGSize {
        CGSize(
            width: liveActivityContentSide * Self.equalizerProportions.width,
            height: liveActivityContentSide * Self.equalizerProportions.height
        )
    }

    /// Left of the notch: outer spacing, the content, inner spacing.
    func leadingWingWidth(for activity: LiveActivity) -> CGFloat {
        liveActivityInsets.leadingOuter + liveActivityContentSide + liveActivityInsets.leadingInner
            + Self.textRoom(for: activity)
    }

    /// Right of the notch: inner spacing, the content, outer spacing.
    func trailingWingWidth(for activity: LiveActivity) -> CGFloat {
        let content = activity == .media ? equalizerSize.width : liveActivityContentSide
        return liveActivityInsets.trailingInner + content + liveActivityInsets.trailingOuter
            + Self.textRoom(for: activity) + (activity.keyLevel == nil ? 0 : Self.levelBarRoom)
    }

    /// The two wings may differ, so the shape is no longer centered on the notch: this is how far its
    /// middle sits to the right of the notch's middle.
    func horizontalOffset(for presentation: NotchPresentation) -> CGFloat {
        guard case .liveActivity(let activity) = presentation else { return 0 }
        return (trailingWingWidth(for: activity) - leadingWingWidth(for: activity)) / 2
    }

    /// Room a level bar (volume, brightness) needs beyond the square every right-hand content gets.
    static let levelBarRoom: CGFloat = 28

    /// Activities that show words (a start time, a project name) get room for them on top.
    private static func textRoom(for activity: LiveActivity) -> CGFloat {
        switch activity {
        case .calendar: 22
        case .claudeCode: 54
        default: 0
        }
    }

    /// `trackTitleWidth` is the measured width of the song title text while the banner is shown under the
    /// media live activity; nil means no banner.
    func size(for presentation: NotchPresentation, isHovering: Bool, trackTitleWidth: CGFloat? = nil) -> CGSize {
        switch presentation {
        case .closed:
            closedSize(isHovering: isHovering)
        case .liveActivity(let activity):
            liveActivitySize(for: activity, isHovering: isHovering, trackTitleWidth: trackTitleWidth)
        case .open(.nook):
            openSize(contentWidth: nookContentWidth)
        case .open(.tray):
            openSize(contentWidth: CGFloat(trayWidth) * Self.cellWidth)
        case .open(.music), .open(.calendar), .open(.claude):
            openSize(contentWidth: CGFloat(Self.singleTabWidthInCells) * Self.cellWidth)
        case .teleprompter:
            CGSize(
                width: max(Self.teleprompterSize.width, notchSize.width + 2 * Self.headerWingWidth),
                height: barHeight + Self.teleprompterSize.height
            )
        case .dropArea:
            CGSize(
                width: widthIncludingPadding(CGFloat(dropAreaWidth) * Self.cellWidth),
                height: barHeight + Self.dropAreaHeight + contentPadding
            )
        }
    }

    /// The tab bar shows under the open nook, and under the teleprompter only while the pointer is on it,
    /// so nothing sits in the reader's eye line.
    func showsTabBar(for presentation: NotchPresentation, isHovering: Bool) -> Bool {
        switch presentation {
        case .open: true
        case .teleprompter: isHovering
        case .closed, .liveActivity, .dropArea: false
        }
    }

    /// The area that counts as "on the notch" for hover and drags: the shape plus the tab bar under it.
    func interactiveSize(for presentation: NotchPresentation, isHovering: Bool, trackTitleWidth: CGFloat? = nil) -> CGSize {
        let shape = size(for: presentation, isHovering: isHovering, trackTitleWidth: trackTitleWidth)
        guard showsTabBar(for: presentation, isHovering: isHovering) else { return shape }
        return CGSize(width: shape.width, height: shape.height + Self.tabBarGap + Self.tabBarHeight)
    }

    /// The panel is sized once to fit every presentation, so opening never resizes the window mid-animation.
    var panelSize: CGSize {
        let presentations: [NotchPresentation] = NookTab.allCases.map(NotchPresentation.open)
            + [.dropArea, .teleprompter, .liveActivity(.media)]
        let sizes = presentations.map { size(for: $0, isHovering: true, trackTitleWidth: Self.maximumTrackTitleWidth) }
        return CGSize(
            width: (sizes.map(\.width).max() ?? 0) + 2 * NotchShape.maximumEarRadius + 2 * Self.glowMargin,
            height: (sizes.map(\.height).max() ?? 0) + Self.tabBarGap + Self.tabBarHeight + Self.glowMargin
        )
    }

    var nookContentWidth: CGFloat {
        let cells = CGFloat(nookWidgetWidths.reduce(0, +)) * Self.cellWidth
        let dividerCount = showsDividers ? max(nookWidgetWidths.count - 1, 0) : 0
        return cells + CGFloat(dividerCount) * Self.dividerWidth
    }

    private func closedSize(isHovering: Bool) -> CGSize {
        let wings = hasCompanionWings ? 2 * Self.companionWingWidth : 0
        let growth = isHovering ? Self.hoverGrowth : .zero
        return CGSize(width: notchSize.width + wings + growth.width, height: notchSize.height + growth.height)
    }

    /// A Claude Code session whose permission request can be answered from the notch gets a row for it.
    func showsPermissionBanner(for activity: LiveActivity) -> Bool {
        guard case .claudeCode(let status) = activity else { return false }
        return status.isAnswerable
    }

    private func liveActivitySize(for activity: LiveActivity, isHovering: Bool, trackTitleWidth: CGFloat?) -> CGSize {
        let growth = isHovering ? Self.hoverGrowth : .zero
        let barWidth = notchSize.width + leadingWingWidth(for: activity) + trailingWingWidth(for: activity) + growth.width
        if showsPermissionBanner(for: activity) {
            return CGSize(
                width: max(barWidth, Self.permissionBannerSize.width),
                height: barHeight + Self.permissionBannerSize.height + growth.height
            )
        }
        guard activity == .media, let trackTitleWidth else {
            return CGSize(width: barWidth, height: barHeight + growth.height)
        }
        let bannerWidth = min(trackTitleWidth + 2 * Self.trackTitleMargin, Self.maximumTrackTitleWidth)
        return CGSize(
            width: max(barWidth, bannerWidth),
            height: barHeight + Self.trackTitleHeight + growth.height
        )
    }

    private func openSize(contentWidth: CGFloat) -> CGSize {
        CGSize(
            width: widthIncludingPadding(contentWidth),
            height: barHeight + Self.contentHeight + 2 * contentPadding
        )
    }

    /// The open panel is never narrower than the header needs around the notch.
    private func widthIncludingPadding(_ contentWidth: CGFloat) -> CGFloat {
        max(contentWidth + 2 * contentPadding, notchSize.width + 2 * Self.headerWingWidth)
    }
}

/// Spacing, in points, around the two things a live activity shows. For music that is the album on the
/// left and the equalizer on the right; other activities put an icon and a value in the same places.
struct LiveActivityInsets: Equatable {
    /// From the shape's left edge to the left content.
    var leadingOuter: CGFloat
    /// From the left content to the notch.
    var leadingInner: CGFloat
    /// From the notch to the right content.
    var trailingInner: CGFloat
    /// From the right content to the shape's right edge.
    var trailingOuter: CGFloat
    /// Above and below both.
    var vertical: CGFloat

    static let standard = LiveActivityInsets(
        leadingOuter: 14, leadingInner: 14, trailingInner: 14, trailingOuter: 14, vertical: 5
    )
}

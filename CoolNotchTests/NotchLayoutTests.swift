import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct NotchLayoutTests {
    private func layout(widths: [Int] = [5, 2, 5], wings: Bool = false, notchHeight: CGFloat = 32) -> NotchLayout {
        NotchLayout(
            notchSize: CGSize(width: 186, height: notchHeight),
            contentPadding: 12,
            nookWidgetWidths: widths,
            showsDividers: true,
            trayWidth: 11,
            dropAreaWidth: 11,
            hasCompanionWings: wings
        )
    }

    @Test func closedMatchesNotchAndGrowsOnHover() {
        #expect(layout().size(for: .closed, isHovering: false) == CGSize(width: 186, height: 32))
        #expect(layout().size(for: .closed, isHovering: true) == CGSize(width: 202, height: 36))
    }

    @Test func panelFitsEveryPresentationPlusTheGlow() {
        let layout = layout()
        let presentations: [NotchPresentation] = [.open(.nook), .open(.tray), .open(.claude), .dropArea, .teleprompter]
        for presentation in presentations {
            let size = layout.size(for: presentation, isHovering: true)
            #expect(layout.panelSize.width >= size.width + 2 * NotchLayout.glowMargin)
            #expect(layout.panelSize.height >= size.height + NotchLayout.glowMargin)
        }
    }

    @Test func teleprompterNeverNarrowerThanItsHeader() {
        let wide = NotchLayout(
            notchSize: CGSize(width: 320, height: 32), contentPadding: 12, nookWidgetWidths: [5],
            showsDividers: true, trayWidth: 11, dropAreaWidth: 11, hasCompanionWings: false
        )
        #expect(wide.size(for: .teleprompter, isHovering: false).width == 320 + 2 * NotchLayout.headerWingWidth)
    }

    @Test func companionWingsWidenClosedNotch() {
        let expectedWidth: CGFloat = 186 + 2 * 34
        #expect(layout(wings: true).size(for: .closed, isHovering: false).width == expectedWidth)
    }

    @Test func nookWidthIsCellsPlusDividersPlusPadding() {
        let size = layout(widths: [5, 4, 5]).size(for: .open(.nook), isHovering: false)

        let expected = CGSize(width: 14 * 40 + 2 * 9 + 24, height: 32 + 140 + 24)
        #expect(size == expected)
    }

    @Test func narrowNookStillLeavesRoomForTheHeaderBesideTheNotch() {
        let size = layout(widths: [2]).size(for: .open(.nook), isHovering: false)
        #expect(size.width == 186 + 2 * NotchLayout.headerWingWidth)
    }

    private func insets(_ outerLeft: CGFloat, _ innerLeft: CGFloat, _ innerRight: CGFloat, _ outerRight: CGFloat,
                        vertical: CGFloat = 5) -> LiveActivityInsets {
        LiveActivityInsets(
            leadingOuter: outerLeft, leadingInner: innerLeft, trailingInner: innerRight, trailingOuter: outerRight,
            vertical: vertical
        )
    }

    @Test func eachSideOfTheAlbumAndTheEqualizerIsSpacedOnItsOwn() {
        var layout = layout()
        layout.liveActivityInsets = insets(2, 10, 6, 30)

        let albumWing: CGFloat = 2 + 22 + 10
        let equalizerWing: CGFloat = 6 + 18 + 30
        #expect(layout.leadingWingWidth(for: .media) == albumWing)
        #expect(layout.trailingWingWidth(for: .media) == equalizerWing)
        #expect(layout.size(for: .liveActivity(.media), isHovering: false).width == 186 + albumWing + equalizerWing)
    }

    @Test func zeroSpacingMakesTheWingsExactlyAsWideAsTheirContent() {
        var layout = layout()
        layout.liveActivityInsets = insets(0, 0, 0, 0)

        #expect(layout.leadingWingWidth(for: .media) == 22)
        #expect(layout.trailingWingWidth(for: .media) == 18)
    }

    @Test func unevenWingsShiftTheShapeTowardTheWiderSide() {
        var layout = layout()
        layout.liveActivityInsets = insets(0, 0, 0, 24)
        let wider: CGFloat = (18 + 24 - 22) / 2

        #expect(layout.horizontalOffset(for: .liveActivity(.media)) == wider)
        #expect(layout.horizontalOffset(for: .closed) == 0)
        #expect(layout.horizontalOffset(for: .open(.nook)) == 0)
    }

    @Test func verticalSpacingShrinksTheContentAndNeverTheBar() {
        var padded = layout()
        padded.liveActivityInsets = insets(0, 0, 0, 0, vertical: 10)
        let size = padded.size(for: .liveActivity(.media), isHovering: false)

        #expect(padded.liveActivityContentSide == 12)
        #expect(padded.equalizerSize.width < 12)
        #expect(size.height == 32)
    }

    @Test func contentNeverShrinksBelowAReadableGlyph() {
        var crushed = layout(notchHeight: 8)
        crushed.liveActivityInsets = insets(0, 0, 0, 0, vertical: 12)
        #expect(crushed.liveActivityContentSide == NotchLayout.smallestContentSide)
    }

    @Test func handlerUsesMinimumBarHeightForLiveActivities() {
        let size = layout(notchHeight: 8).size(for: .liveActivity(.media), isHovering: false)

        #expect(size.height == 28)
    }

    @Test func liveActivityWingsHugTheNotch() {
        let size = layout().size(for: .liveActivity(.media), isHovering: false)

        // Standard spacing is 14 pt on every side of the 22 pt album and the 18 pt equalizer.
        let expectedWidth: CGFloat = 186 + (14 + 22 + 14) + (14 + 18 + 14)
        #expect(size == CGSize(width: expectedWidth, height: 32))
    }

    @Test func anAnswerablePermissionAddsARowUnderTheClaudeActivity() {
        let asking = ClaudeCodeStatus(
            sessionID: "a", projectName: "notch", phase: .needsPermission, detail: "Bash", subject: "ls", isAnswerable: true
        )
        let waiting = ClaudeCodeStatus(sessionID: "a", projectName: "notch", phase: .needsPermission, detail: "Bash")

        let withRow = layout().size(for: .liveActivity(.claudeCode(asking)), isHovering: false)
        let plain = layout().size(for: .liveActivity(.claudeCode(waiting)), isHovering: false)

        let expectedHeight: CGFloat = 32 + NotchLayout.permissionBannerSize.height
        #expect(withRow == CGSize(width: NotchLayout.permissionBannerSize.width, height: expectedHeight))
        #expect(plain.height == 32)
        #expect(layout().showsPermissionBanner(for: .media) == false)
        #expect(layout().panelSize.width >= withRow.width + 2 * NotchLayout.glowMargin)
    }

    @Test func calendarWingIsWiderForItsTime() {
        let event = UpcomingEvent(title: "Standup", startDate: .distantFuture)
        let calendarWidth = layout().size(for: .liveActivity(.calendar(event)), isHovering: false).width
        let mediaWidth = layout().size(for: .liveActivity(.media), isHovering: false).width

        #expect(calendarWidth > mediaWidth)
    }

    @Test func trackTitleAddsBannerOnlyToMedia() {
        let media = layout().size(for: .liveActivity(.media), isHovering: false, trackTitleWidth: 100)
        let tray = layout().size(for: .liveActivity(.filesTray(itemCount: 2)), isHovering: false, trackTitleWidth: 100)

        let expectedHeight: CGFloat = 32 + NotchLayout.trackTitleHeight
        #expect(media.height == expectedHeight)
        #expect(tray.height == 32)
    }

    @Test func shortTitleKeepsTheActivityWidth() {
        let plain = layout().size(for: .liveActivity(.media), isHovering: false)
        let withTitle = layout().size(for: .liveActivity(.media), isHovering: false, trackTitleWidth: 100)

        #expect(withTitle.width == plain.width)
    }

    @Test func longTitleWidensTheNotchUpToALimit() {
        let long = layout().size(for: .liveActivity(.media), isHovering: false, trackTitleWidth: 360)
        let huge = layout().size(for: .liveActivity(.media), isHovering: false, trackTitleWidth: 2000)

        let expectedWidth: CGFloat = 360 + 2 * NotchLayout.trackTitleMargin
        #expect(long.width == expectedWidth)
        #expect(huge.width == NotchLayout.maximumTrackTitleWidth)
    }

    @Test func openPanelAlwaysLeavesRoomForHeaderTabs() {
        let size = layout(widths: [2]).size(for: .open(.nook), isHovering: false)

        let expectedWidth: CGFloat = 186 + 2 * NotchLayout.headerWingWidth
        #expect(size.width == expectedWidth)
    }

    @Test func panelFitsLargestPresentation() {
        let layout = layout()
        let nook = layout.size(for: .open(.nook), isHovering: false)
        let dropArea = layout.size(for: .dropArea, isHovering: false)

        #expect(layout.panelSize.width >= max(nook.width, dropArea.width))
        #expect(layout.panelSize.height >= max(nook.height, dropArea.height))
    }
}

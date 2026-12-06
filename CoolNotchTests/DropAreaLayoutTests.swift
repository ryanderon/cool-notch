import CoreGraphics
import Testing
@testable import CoolNotch

@MainActor
struct DropAreaLayoutTests {
    private let chooser = DropAreaLayout(
        size: CGSize(width: 464, height: 140), barHeight: 32, contentPadding: 12, mode: .chooser
    )

    @Test func chooserSplitsTheAreaIntoTwoEqualTiles() throws {
        let airDrop = try #require(chooser.airDropFrame)

        #expect(chooser.trayFrame == CGRect(x: 12, y: 32, width: 216, height: 96))
        #expect(airDrop == CGRect(x: 236, y: 32, width: 216, height: 96))
        #expect(airDrop.minX - chooser.trayFrame.maxX == DropAreaLayout.tileSpacing)
    }

    @Test func dropOnTheAirDropTileGoesToAirDrop() {
        #expect(chooser.target(at: CGPoint(x: 300, y: 80), airDrop: .available) == .airDrop)
    }

    @Test func everywhereElseOnTheNotchGoesToTheTray() {
        let bar = CGPoint(x: 232, y: 10)
        let gapBetweenTiles = CGPoint(x: 232, y: 80)
        let bottomMargin = CGPoint(x: 300, y: 135)

        #expect(chooser.target(at: CGPoint(x: 100, y: 80), airDrop: .available) == .tray)
        #expect(chooser.target(at: bar, airDrop: .available) == .tray)
        #expect(chooser.target(at: gapBetweenTiles, airDrop: .available) == .tray)
        #expect(chooser.target(at: bottomMargin, airDrop: .available) == .tray)
    }

    @Test func airDropTileThatCannotSendTheContentIsNotATarget() {
        let onAirDropTile = CGPoint(x: 300, y: 80)

        #expect(chooser.target(at: onAirDropTile, airDrop: .unavailable(reason: "Can't send text")) == .tray)
    }

    @Test func trayOnlyModeHasOneTileAcrossTheWholeArea() {
        let straight = DropAreaLayout(
            size: CGSize(width: 464, height: 140), barHeight: 32, contentPadding: 12, mode: .trayOnly
        )

        #expect(straight.airDropFrame == nil)
        #expect(straight.trayFrame == CGRect(x: 12, y: 32, width: 440, height: 96))
        #expect(straight.target(at: CGPoint(x: 400, y: 80), airDrop: .available) == .tray)
    }

    @Test func tilesKeepClearOfTheCornersWithoutContentPadding() {
        let unpadded = DropAreaLayout(
            size: CGSize(width: 464, height: 128), barHeight: 32, contentPadding: 0, mode: .trayOnly
        )

        #expect(unpadded.trayFrame == CGRect(x: 8, y: 32, width: 448, height: 88))
    }

    @Test func matchesTheSizeTheNotchGivesTheDropArea() {
        let notchLayout = NotchLayout(
            notchSize: CGSize(width: 200, height: 32), contentPadding: 12, nookWidgetWidths: [5, 2, 5],
            showsDividers: true, trayWidth: 11, dropAreaWidth: 11, hasCompanionWings: false
        )
        let area = DropAreaLayout(notchLayout: notchLayout, mode: .chooser)

        #expect(area.size == notchLayout.size(for: .dropArea, isHovering: false))
        #expect(area.trayFrame.maxY == area.size.height - 12)
    }
}

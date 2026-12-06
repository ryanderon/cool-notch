import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct PetSpriteTests {
    private let body = PetRGB(hex: 0xFAA145)
    private let line = PetRGB(hex: 0x6E3510)
    private let lofi = LofiPalette.named(.rainyWindow)

    @Test func moodsAndReactionsPickTheirAnimations() {
        #expect(PetAnimation.current(mood: .content, reaction: nil) == .idle)
        #expect(PetAnimation.current(mood: .sad, reaction: nil) == .sad)
        #expect(PetAnimation.current(mood: .happy, reaction: .eating) == .eat)
        #expect(PetAnimation.current(mood: .happy, reaction: .petted) == .love)
        #expect(PetAnimation.current(mood: .ranAway, reaction: nil) == nil)
    }

    @Test func idleBlinksForTwoFramesPerCycle() {
        let closedFrames = (0..<PetAnimation.idle.frameCount).filter { index in
            PetAnimation.idle.pose(at: Double(index) / 12, species: .cat).eyes == .closed
        }
        #expect(closedFrames == [47, 48, 105, 106])
    }

    @Test func walkingFeetAlternate() {
        let pose = PetAnimation.walk.pose(at: 0.1, species: .dog)
        #expect(pose.lifts[0] > 0 && pose.lifts[1] == 0)
    }

    @Test func eatingFacesTheBowl() {
        let pose = PetAnimation.eat.pose(at: 0.2, species: .cat)
        #expect(pose.isFacingLeft)
        #expect(pose.props.first == .bowl(CGPoint(x: 8, y: PetSpriteRenderer.groundY)))
    }

    @Test func ballTouchesTheHeadAtTheTopOfTheJump() throws {
        let pose = PetAnimation.play.pose(at: 0.45 * 1.1, species: .cat)
        guard case .ball(let ball) = try #require(pose.props.first) else {
            Issue.record("Expected a ball")
            return
        }
        let headTop = PetSpriteRenderer.groundY + pose.dy - 15 * pose.stretchY
        #expect(abs(ball.y - (headTop - 2.6)) < 0.001)
    }

    @Test func pixelPassDropsFaintPixelsAndSnapsTheRest() {
        let bytes: [UInt8] = [
            250, 160, 70, 255,
            10, 10, 10, 60
        ]
        let grid = PetPixelGrid(premultipliedRGBA: bytes, width: 2, height: 1, bytesPerRow: 8, swatches: [body, line])
        #expect(grid[0, 0] == body)
        #expect(grid[1, 0] == nil)
    }

    @Test func outlineSurroundsTheSilhouette() {
        var grid = PetPixelGrid(width: 3, height: 3, pixels: [nil, nil, nil, nil, body, nil, nil, nil, nil])
        grid.outline(with: line)
        #expect(grid[1, 0] == line && grid[0, 1] == line && grid[2, 1] == line && grid[1, 2] == line)
        #expect(grid[0, 0] == nil)
        #expect(grid[1, 1] == body)
    }

    @Test func everySpeciesRendersA32PixelSprite() {
        for species in PetType.allCases {
            let image = PetSpriteRenderer.render(species, pose: PetAnimation.idle.pose(at: 0, species: species), lofi: lofi)
            #expect(image?.width == 32 && image?.height == 32)
        }
    }

    @Test func walkRouteRestsThenCrossesToTheOtherWing() {
        let route = PetWalkRoute(size: CGSize(width: 250, height: 32), wingWidth: 34)
        let expectedPositions: [CGFloat] = [233, 233, 17, 17, 233]
        #expect(route.positionValues == expectedPositions)
        let expectedKeyTimes: [Double] = [0, 27.0 / 198, 99.0 / 198, 126.0 / 198, 1]
        #expect(route.positionKeyTimes.map(\.doubleValue) == expectedKeyTimes)
        #expect(PetWalkRoute.frameSequence(rest: ["r"], walk: ["w"]).count == PetWalkRoute.cycleFrames)
    }

    @Test func accessoriesUnlockWithLevel() {
        var pet = PetState.newborn(at: Date(timeIntervalSince1970: 0))
        pet.wear(.bow)
        #expect(pet.accessory == nil)
        pet.careDays = ["2026-01-01", "2026-01-02", "2026-01-03"]
        pet.wear(.bow)
        #expect(pet.accessory == .bow)
        pet.wear(.crown)
        #expect(pet.accessory == .bow)
        pet.wear(nil)
        #expect(pet.accessory == nil)
    }

    @Test func accessoriesAddPixelsToTheSprite() throws {
        var pose = PetAnimation.idle.pose(at: 0, species: .cat)
        let plain = try #require(PetSpriteRenderer.render(.cat, pose: pose, lofi: lofi))
        pose.accessory = .crown
        let crowned = try #require(PetSpriteRenderer.render(.cat, pose: pose, lofi: lofi))
        #expect(plain.dataProvider?.data != crowned.dataProvider?.data)
    }

    @Test(arguments: [PetAccessory.bow, .cap, .scarf, .flower, .crown])
    func accessoryStampsAreOutlinedAndMirrorWhenFacingLeft(_ accessory: PetAccessory) {
        var pose = PetAnimation.idle.pose(at: 0, species: .mouse)
        let right = PetAccessoryDrawing.pixels(for: accessory, species: .mouse, pose: pose,
                                               transform: PetSpriteRenderer.poseTransform(pose))
        pose.isFacingLeft = true
        let left = PetAccessoryDrawing.pixels(for: accessory, species: .mouse, pose: pose,
                                              transform: PetSpriteRenderer.poseTransform(pose))
        #expect(right.contains { $0.color == PetPalette.inkRGB })
        #expect(right.contains { $0.color != PetPalette.inkRGB })
        #expect(Set(right.map(\.x)).count > 4)
        #expect(right.count == left.count)
        if accessory == .cap || accessory == .bow {
            #expect(right.map(\.x).reduce(0, +) != left.map(\.x).reduce(0, +))
        }
    }

    @Test func glassesFrameBothEyes() {
        let rects = PetAccessoryDrawing.glassesPixels(leftEye: (x: 12, y: 16), rightEye: (x: 19, y: 16))
        #expect(rects.contains(PetPixelRect(x: 10, y: 14, width: 5, height: 1, color: PetPalette.inkRGB)))
        #expect(rects.contains(PetPixelRect(x: 15, y: 15, width: 2, height: 1, color: PetPalette.inkRGB)))
    }
}

@MainActor
struct PetGameTests {
    @Test func petSaysAdvancesThroughTheSequence() {
        var round = PetSaysRound(firstPad: 2)
        #expect(round.press(2) == .roundComplete)
        round.extend(with: 0)
        #expect(round.press(2) == .correct)
        #expect(round.press(0) == .roundComplete)
        #expect(round.clearedRounds == 1)
    }

    @Test func petSaysEndsOnAMistakeKeepingClearedRounds() {
        var round = PetSaysRound(firstPad: 1)
        _ = round.press(1)
        round.extend(with: 3)
        #expect(round.press(0) == .mistake)
        #expect(round.reward == PetSaysRound.rewardPerRound + 5)
    }

    @Test func petSaysIsWonAtTheWinningLength() {
        var round = PetSaysRound(firstPad: 0)
        for _ in 1..<PetSaysRound.winningLength { round.extend(with: 0) }
        var outcome = PetSaysRound.Outcome.correct
        for _ in 0..<PetSaysRound.winningLength { outcome = round.press(0) }
        #expect(outcome == .won)
    }

    @Test func quickPawsRewardsFastReactionsOnly() {
        #expect(QuickPawsScoring.points(forReaction: 0.2) == 8)
        #expect(QuickPawsScoring.points(forReaction: 1.5) == 0)
        #expect(QuickPawsScoring.points(forReaction: nil) == 0)
        #expect(QuickPawsScoring.reward(forReactions: [0.2, nil, 0.5]) == 5 + 8 + 5)
    }
}

@MainActor
struct PetCardWidthTests {
    @Test func cardWidthDefaultsToFiveAndStaysInRange() throws {
        let defaults = try makeIsolatedDefaults()
        #expect(PetSettings(defaults: defaults).cardWidth == 5)
        defaults.set(40, forKey: "pet.cardWidth")
        #expect(PetSettings(defaults: defaults).cardWidth == PetSettings.cardWidthRange.upperBound)
    }

    @Test func mouseHasItsOwnLightFace() throws {
        let pose = PetAnimation.idle.pose(at: 0, species: .mouse)
        let transform = PetSpriteRenderer.poseTransform(pose)
        let face = PetFaceDrawing.pixels(for: .mouse, pose: pose, transform: transform)
        #expect(face.contains { $0.color == PetPalette.whiteRGB && $0.width == 4 })
        #expect(!face.contains { $0.color == PetPalette.inkRGB })
    }
}

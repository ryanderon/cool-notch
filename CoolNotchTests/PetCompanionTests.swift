import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

/// When the companions start and stop reacting to Claude Code.
@MainActor
struct PetCompanionWatchTests {
    private func session(_ id: String, _ phase: ClaudeCodeStatus.Phase) -> ClaudeCodeStatus {
        ClaudeCodeStatus(sessionID: id, projectName: "notch", phase: phase, detail: nil)
    }

    @Test func petWatchesWhileAnySessionWorksAndStopsWhenNoneDoes() {
        #expect(CompanionClaudeWatch.attention(for: []) == .none)
        #expect(CompanionClaudeWatch.attention(for: [session("a", .idle), session("b", .working)]) == .watchingClaude)
        #expect(CompanionClaudeWatch.attention(for: [session("a", .idle), session("b", .finished)]) == .none)
        #expect(CompanionClaudeWatch.attention(for: [session("a", .waitingForInput)]) == .none)
    }

    @Test func worryLastsExactlyAsLongAsASessionWaitsForPermission() {
        let waiting = [session("a", .working), session("b", .needsPermission)]
        #expect(CompanionClaudeWatch.attention(for: waiting) == .worriedForClaude)
        let answered = [session("a", .working), session("b", .working)]
        #expect(CompanionClaudeWatch.attention(for: answered) == .watchingClaude)
    }

    @Test func aSessionEnteringAPhaseCuesOnce() {
        var watch = CompanionClaudeWatch()
        #expect(watch.cue(afterChangeTo: [session("a", .working)]) == nil)
        #expect(watch.cue(afterChangeTo: [session("a", .finished)]) == .claudeFinished)
        #expect(watch.cue(afterChangeTo: [session("a", .finished)]) == nil)
        #expect(watch.cue(afterChangeTo: [session("a", .needsPermission)]) == .claudeNeedsPermission)
        #expect(watch.cue(afterChangeTo: [session("a", .needsPermission), session("b", .idle)]) == nil)
    }

    @Test func permissionCueWinsWhenTwoSessionsChangeTogether() {
        var watch = CompanionClaudeWatch()
        _ = watch.cue(afterChangeTo: [session("a", .working), session("b", .working)])
        #expect(watch.cue(afterChangeTo: [session("a", .finished), session("b", .needsPermission)]) == .claudeNeedsPermission)
    }

    @Test func anEndedSessionIsForgotten() {
        var watch = CompanionClaudeWatch()
        #expect(watch.cue(afterChangeTo: [session("a", .finished)]) == .claudeFinished)
        #expect(watch.cue(afterChangeTo: []) == nil)
        #expect(watch.cue(afterChangeTo: [session("a", .finished)]) == .claudeFinished)
    }
}

/// Which animation the pet's surroundings pick, and what ends it.
@MainActor
struct PetSurroundingsTests {
    private let watching = PetSurroundings(attention: .watchingClaude)
    private let worried = PetSurroundings(attention: .worriedForClaude)
    private let rainy = PetSurroundings(isRaining: true)

    @Test func worryForClaudeOutranksNeedsButNeverWakesOrRecallsThePet() {
        #expect(PetAnimation.current(mood: .hungry, reaction: nil, surroundings: worried) == .worried)
        #expect(PetAnimation.current(mood: .dancing, reaction: nil, surroundings: worried) == .worried)
        #expect(PetAnimation.current(mood: .sleeping, reaction: nil, surroundings: worried) == .sleep)
        #expect(PetAnimation.current(mood: .ranAway, reaction: nil, surroundings: worried) == nil)
    }

    @Test func watchingClaudeYieldsToNeedsAndReplacesMusicAndIdle() {
        #expect(PetAnimation.current(mood: .hungry, reaction: nil, surroundings: watching) == .hungry)
        #expect(PetAnimation.current(mood: .sad, reaction: nil, surroundings: watching) == .sad)
        #expect(PetAnimation.current(mood: .dancing, reaction: nil, surroundings: watching) == .watch)
        #expect(PetAnimation.current(mood: .content, reaction: nil, surroundings: watching) == .watch)
    }

    @Test func thePetGoesBackToWhatItWasDoingWhenClaudeStops() {
        #expect(PetAnimation.current(mood: .content, reaction: nil, surroundings: PetSurroundings()) == .idle)
        #expect(PetAnimation.current(mood: .dancing, reaction: nil, surroundings: PetSurroundings()) == .groove)
    }

    @Test func theUmbrellaOnlyOpensForAnIdlePetInTheRain() {
        #expect(PetAnimation.current(mood: .happy, reaction: nil, surroundings: rainy) == .rainyIdle)
        #expect(PetAnimation.current(mood: .content, reaction: nil, surroundings: rainy) == .rainyIdle)
        #expect(PetAnimation.current(mood: .hungry, reaction: nil, surroundings: rainy) == .hungry)
        #expect(PetAnimation.current(mood: .dancing, reaction: nil, surroundings: rainy) == .groove)
        #expect(PetAnimation.current(mood: .happy, reaction: nil, surroundings: PetSurroundings()) == .idle)
    }

    @Test func aFinishedSessionIsCheeredAsAShortReaction() {
        #expect(PetAnimation.current(mood: .hungry, reaction: .cheering, surroundings: watching) == .cheer)
        #expect(PetAnimation.current(mood: .hungry, reaction: nil, surroundings: watching) == .hungry)
    }

    @Test func theCardSaysWhatThePetIsDoing() {
        #expect(PetStatusLine.text(for: .watch) == "Watching Claude work")
        #expect(PetStatusLine.text(for: .worried) == "Claude needs you")
        #expect(PetStatusLine.text(for: .groove) == "Listening along")
        #expect(PetStatusLine.text(for: nil) == "Wandered off")
    }
}

@MainActor
struct PetCompanionMotionTests {
    private func poses(of animation: PetAnimation) -> [PetPose] {
        (0..<animation.frameCount).map { animation.pose(at: Double($0) / PetAnimation.framesPerSecond, species: .cat) }
    }

    private func sweatFall(in pose: PetPose) -> CGFloat? {
        for case .sweat(let fall) in pose.overlays {
            return fall
        }
        return nil
    }

    @Test func aThoughtGrowsOneBubbleAtATimeThenStartsOver() {
        let counts = poses(of: .watch).map { pose -> Int in
            guard case .thoughtTrail(let count) = pose.overlays.first else { return 0 }
            return count
        }
        #expect(counts == Array(repeating: 0, count: 8) + Array(repeating: 1, count: 7)
            + Array(repeating: 2, count: 7) + Array(repeating: 3, count: 7))
    }

    @Test func aWatchingPetLooksTowardTheNotch() {
        #expect(poses(of: .watch).allSatisfy { $0.look.dx < 0 && $0.look.dy < 0 })
    }

    @Test func theWorryMarkBlinksWhileSweatKeepsRunning() {
        let start = PetAnimation.worried.pose(at: 0, species: .cat)
        let late = PetAnimation.worried.pose(at: 1.2, species: .cat)
        #expect(start.overlays.contains(.worryMark) && !late.overlays.contains(.worryMark))
        #expect(sweatFall(in: start) == 0)
        #expect(sweatFall(in: late).map { abs($0 - 0.75) < 0.0001 } == true)
        #expect(start.eyes == .wide && start.mouth == .frown)
    }

    @Test func headphonesStayOnForTheWholeSongAndTheNodFollowsTheBeat() {
        #expect(poses(of: .groove).allSatisfy { $0.overlays.contains(.headphones) && $0.eyes == .happy })
        let onTheBeat = PetAnimation.groove.pose(at: 0, species: .cat)
        let betweenBeats = PetAnimation.groove.pose(at: 0.4, species: .cat)
        #expect(onTheBeat.stretchY < betweenBeats.stretchY)
        let nextBeat = PetAnimation.groove.pose(at: 0.5, species: .cat)
        #expect(onTheBeat.rotation > 0 && nextBeat.rotation < 0)
    }

    @Test func aCheerLeavesTheGroundAndLandsEveryHalfSecond() {
        #expect(PetAnimation.cheer.pose(at: 0.175, species: .cat).dy < -4)
        #expect(PetAnimation.cheer.pose(at: 0.45, species: .cat).dy == 0)
        #expect(PetAnimation.cheer.pose(at: 0.675, species: .cat).dy < -4)
    }

    @Test func rainFallsAroundAnUmbrellaForAWholeNumberOfFalls() {
        let frames = poses(of: .rainyIdle)
        #expect(frames.allSatisfy { $0.props == [.umbrella] })
        #expect(frames[0].overlays != frames[1].overlays)
        // 29 frames at 12 fps is 2.4 s: three 0.8 s falls and one breath, so the loop has no visible seam.
        #expect(PetAnimation.rainyIdle.frameCount == 29 && PetAnimation.watch.frameCount == 29)
    }

    @Test func aGlanceMovesBothEyesByOnePixel() {
        func eyeColumns(look: CGVector) -> [Int] {
            var pose = PetPose()
            pose.look = look
            return PetFaceDrawing.pixels(for: .cat, pose: pose, transform: PetSpriteRenderer.poseTransform(pose))
                .filter { $0.color == PetPalette.inkRGB && $0.height == 3 }
                .map(\.x)
        }
        let resting = eyeColumns(look: .zero)
        #expect(resting.count == 2)
        #expect(eyeColumns(look: CGVector(dx: PetMotion.glanceReach, dy: 0)) == resting.map { $0 + 1 })
        #expect(eyeColumns(look: CGVector(dx: -PetMotion.glanceReach, dy: 0)) == resting.map { $0 - 1 })
    }
}

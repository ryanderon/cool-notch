import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct EyeExpressionTests {
    private let resting = EyeAppearance(gazeX: 0.4, gazeY: -0.2)

    @Test func blinkClosesFullyAndReopens() {
        #expect(EyeCurves.blink(0, startingAt: 0) == 0)
        #expect(EyeCurves.blink(0.08, startingAt: 0) == 1)
        #expect(EyeCurves.blink(0.3, startingAt: 0) == 0)
    }

    @Test func doubleBlinkClosesTwice() {
        let first = EyeExpression.doubleBlink.appearance(at: 0.08, side: .left, resting: resting)
        let between = EyeExpression.doubleBlink.appearance(at: 0.25, side: .left, resting: resting)
        let second = EyeExpression.doubleBlink.appearance(at: 0.36, side: .left, resting: resting)
        #expect(first.lid == 1 && between.lid == 0 && second.lid == 1)
    }

    @Test func oneShotExpressionsStartAndEndOnTheRestingLook() {
        for expression in [EyeExpression.happy, .surprised, .poke, .bored, .worried] {
            let frames = EyeTimeline.frames(of: expression, side: .right, resting: resting)
            #expect(frames.first == resting)
            #expect(frames.last == resting)
        }
    }

    @Test func sleepyEndsAsleep() {
        let frames = EyeTimeline.frames(of: .sleepy, side: .left, resting: resting)
        #expect(frames.first == resting)
        #expect(frames.last?.lid == 1)
        #expect(frames.last?.brightness == EyeAppearance.asleep.brightness)
    }

    @Test func musicLoopsSeamlessly() throws {
        let frames = EyeTimeline.frames(of: .music, side: .left, resting: resting)
        let first = try #require(frames.first)
        let last = try #require(frames.last)
        #expect(abs(first.bob - last.bob) < 0.0001)
        #expect(abs(first.gazeX - last.gazeX) < 0.0001)
    }

    @Test func rightEyePulsesHalfABeatLater() {
        let left = EyeExpression.music.appearance(at: 0, side: .left, resting: resting)
        let right = EyeExpression.music.appearance(at: 0.25, side: .right, resting: resting)
        #expect(left.beat == 1)
        #expect(right.beat.map { abs($0 - 1) < 0.0001 } == true)
    }

    @Test func idleEyesGetBoredOnceThenFallAsleep() {
        #expect(EyeIdlePhase.awake.next(secondsSinceCursorMoved: 5, sleepsWhenIdle: true, isLateNight: false) == .awake)
        #expect(EyeIdlePhase.awake.next(secondsSinceCursorMoved: 12, sleepsWhenIdle: true, isLateNight: false) == .bored)
        #expect(EyeIdlePhase.bored.next(secondsSinceCursorMoved: 20, sleepsWhenIdle: true, isLateNight: false) == .bored)
        #expect(EyeIdlePhase.bored.next(secondsSinceCursorMoved: 31, sleepsWhenIdle: true, isLateNight: false) == .asleep)
        #expect(EyeIdlePhase.bored.next(secondsSinceCursorMoved: 90, sleepsWhenIdle: false, isLateNight: false) == .bored)
    }

    @Test func lateAtNightEyesDozeOffSoonerWithoutBoredom() {
        #expect(EyeIdlePhase.awake.next(secondsSinceCursorMoved: 12, sleepsWhenIdle: true, isLateNight: true) == .awake)
        #expect(EyeIdlePhase.awake.next(secondsSinceCursorMoved: 16, sleepsWhenIdle: true, isLateNight: true) == .asleep)
        #expect(EyeIdlePhase.isLateNight(hour: 23) && EyeIdlePhase.isLateNight(hour: 2))
        #expect(!EyeIdlePhase.isLateNight(hour: 5) && !EyeIdlePhase.isLateNight(hour: 22))
    }

    @Test func systemEventsMapToReactions() {
        #expect(EyeReactionQueue.expression(for: .pluggedIn) == .happy)
        #expect(EyeReactionQueue.expression(for: .low) == .tired)
        let headphones = BluetoothDeviceEvent(deviceName: "AirPods", deviceKind: .headphones, isConnected: true)
        let leaving = BluetoothDeviceEvent(deviceName: "AirPods", deviceKind: .headphones, isConnected: false)
        #expect(EyeReactionQueue.expression(for: headphones) == .happy)
        #expect(EyeReactionQueue.expression(for: leaving) == nil)
    }

    @Test func heldReactionPlaysOnceWhileFresh() {
        let start = Date(timeIntervalSince1970: 1_000)
        var queue = EyeReactionQueue()
        queue.hold(.surprised, at: start)
        #expect(queue.take(at: start.addingTimeInterval(5)) == .surprised)
        #expect(queue.take(at: start.addingTimeInterval(6)) == nil)
        queue.hold(.happy, at: start)
        #expect(queue.take(at: start.addingTimeInterval(30)) == nil)
    }

    @Test func worriedEyesStayWideAndDartBothWaysThenSettle() {
        let looks = stride(from: 0.2, to: 1.2, by: 0.05).map { EyeExpression.worried.appearance(at: $0, side: .left, resting: resting) }
        #expect(looks.allSatisfy { $0.scale > 1 && $0.pupilScale < 1 })
        #expect(looks.contains { $0.gazeX > 0.5 } && looks.contains { $0.gazeX < -0.5 })
        let end = EyeExpression.worried.appearance(at: EyeExpression.worried.duration, side: .left, resting: resting)
        #expect(abs(end.gazeX) < 0.0001)
        #expect(!EyeExpression.worried.repeats)
    }

    @Test func urgentThingsWorryTheEyesAndFinishedThingsMakeThemSmile() {
        #expect(EyeReactionQueue.expression(for: AttentionPulse.Tone.signal) == .worried)
        #expect(EyeReactionQueue.expression(for: AttentionPulse.Tone.accent) == .happy)
        #expect(EyeReactionQueue.expression(for: CompanionCue.claudeNeedsPermission) == .worried)
        #expect(EyeReactionQueue.expression(for: CompanionCue.claudeFinished) == .happy)
    }

    @Test func eyesStayConcernedOnlyWhileClaudeWaitsForPermission() {
        #expect(EyeMood.mood(for: .worriedForClaude) == .concerned)
        #expect(EyeMood.mood(for: .watchingClaude) == .calm)
        #expect(EyeMood.mood(for: .none) == .calm)
    }

    @Test func concernWidensTheEyesButKeepsFollowingTheCursor() {
        let concerned = EyeMood.concerned.applied(to: resting)
        #expect(concerned.gazeX == resting.gazeX && concerned.gazeY == resting.gazeY)
        #expect(concerned.scale > 1 && concerned.pupilScale < 1)
        #expect(EyeMood.calm.applied(to: resting) == resting)
    }
}

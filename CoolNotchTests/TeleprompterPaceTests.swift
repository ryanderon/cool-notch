import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct TeleprompterPaceTests {
    @Test func steppingMovesByOneStep() {
        #expect(TeleprompterPace.faster(than: 140) == 150)
        #expect(TeleprompterPace.slower(than: 140) == 130)
    }

    @Test func steppingStopsAtTheEndsOfTheRange() {
        #expect(TeleprompterPace.faster(than: 300) == 300)
        #expect(TeleprompterPace.faster(than: 295) == 300)
        #expect(TeleprompterPace.slower(than: 60) == 60)
        #expect(TeleprompterPace.slower(than: 65) == 60)
    }

    @Test func storedPaceOutsideTheRangeIsClamped() {
        #expect(TeleprompterPace.clamped(0) == 60)
        #expect(TeleprompterPace.clamped(1_000) == 300)
        #expect(TeleprompterPace.clamped(175) == 175)
    }

    @Test func readingTimeIsWordsOverPace() {
        #expect(TeleprompterPace.readingTime(wordCount: 280, wordsPerMinute: 140) == 120)
        #expect(TeleprompterPace.readingTime(wordCount: 0, wordsPerMinute: 140) == 0)
        #expect(TeleprompterPace.readingTime(wordCount: 100, wordsPerMinute: 0) == 100)
    }

    @Test func scrollDurationComesFromTextHeightAndPace() {
        let plan = TeleprompterScrollPlan(distance: 1_200, wordCount: 280, wordsPerMinute: 140)

        #expect(plan.duration(from: 0) == 120)
        #expect(plan.pointsPerSecond == 10)
    }

    @Test func doublingThePaceHalvesTheDuration() {
        let slow = TeleprompterScrollPlan(distance: 1_200, wordCount: 280, wordsPerMinute: 140)
        let fast = TeleprompterScrollPlan(distance: 1_200, wordCount: 280, wordsPerMinute: 280)

        #expect(fast.duration(from: 0) == slow.duration(from: 0) / 2)
        #expect(fast.pointsPerSecond == slow.pointsPerSecond * 2)
    }

    @Test func resumingMidScriptOnlyCoversTheRest() {
        let plan = TeleprompterScrollPlan(distance: 1_200, wordCount: 280, wordsPerMinute: 140)

        #expect(plan.duration(from: 0.25) == 90)
        #expect(plan.duration(from: 1) == 0)
        #expect(plan.offset(at: 0.25) == 300)
    }

    @Test func progressAndOffsetRoundTripAndStayInBounds() {
        let plan = TeleprompterScrollPlan(distance: 800, wordCount: 100, wordsPerMinute: 100)

        #expect(plan.progress(atOffset: plan.offset(at: 0.4)) == 0.4)
        #expect(plan.progress(atOffset: -50) == 0)
        #expect(plan.progress(atOffset: 2_000) == 1)
        #expect(plan.offset(at: 3) == 800)
    }

    @Test func aScriptThatFitsOnOneLineStillTakesItsReadingTime() {
        let plan = TeleprompterScrollPlan(distance: 0, wordCount: 7, wordsPerMinute: 140)

        #expect(plan.pointsPerSecond == 0)
        #expect(plan.progress(atOffset: 0) == 0)
        #expect(plan.duration(from: 0) == 3)
    }
}

import AppKit
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct TypingRhythmTests {
    private let start = Date(timeIntervalSince1970: 5_000_000)

    private func type(_ count: Int, every interval: TimeInterval, into rhythm: inout TypingRhythm, from date: Date)
        -> [EyeExpression] {
        (0..<count).compactMap { rhythm.reaction(to: .character, at: date.addingTimeInterval(Double($0) * interval)) }
    }

    @Test func slowTypingEarnsNoReaction() {
        var rhythm = TypingRhythm()
        #expect(type(20, every: 0.5, into: &rhythm, from: start).isEmpty)
        #expect(!rhythm.isFast)
    }

    @Test func fastTypingFocusesOnce() {
        var rhythm = TypingRhythm()
        #expect(type(30, every: 0.1, into: &rhythm, from: start) == [.focused])
        #expect(rhythm.isFast)
    }

    @Test func longSprintMakesTheEyesDizzy() {
        var rhythm = TypingRhythm()
        let reactions = type(170, every: 0.1, into: &rhythm, from: start)
        #expect(reactions == [.focused, .dizzy])
    }

    @Test func aPauseEndsTheSprint() {
        var rhythm = TypingRhythm()
        _ = type(30, every: 0.1, into: &rhythm, from: start)
        rhythm.settle(at: start.addingTimeInterval(6))
        #expect(!rhythm.isFast)
    }

    @Test func fiveBackspacesInARowLookSkeptical() {
        var rhythm = TypingRhythm()
        let reactions = (0..<7).compactMap { rhythm.reaction(to: .backspace, at: start.addingTimeInterval(Double($0) * 0.2)) }
        #expect(reactions == [.skeptical])
    }

    @Test func enterNodsOncePerPause() {
        var rhythm = TypingRhythm()
        #expect(rhythm.reaction(to: .enter, at: start) == .nod)
        #expect(rhythm.reaction(to: .enter, at: start.addingTimeInterval(0.5)) == nil)
        #expect(rhythm.reaction(to: .enter, at: start.addingTimeInterval(2)) == .nod)
    }

    @Test func shortcutsHaveTheirOwnReactions() {
        var rhythm = TypingRhythm()
        #expect(rhythm.reaction(to: .save, at: start) == .pleased)
        #expect(rhythm.reaction(to: .undo, at: start) == .surprised)
        #expect(rhythm.reaction(to: .copy, at: start) == .glanceDown)
    }

    @Test func keysAreClassifiedWithoutReadingText() {
        #expect(KeyboardActivityMonitor.classify(keyCode: 51, modifiers: [], characters: nil) == .backspace)
        #expect(KeyboardActivityMonitor.classify(keyCode: 36, modifiers: [], characters: "\r") == .enter)
        #expect(KeyboardActivityMonitor.classify(keyCode: 1, modifiers: .command, characters: "s") == .save)
        #expect(KeyboardActivityMonitor.classify(keyCode: 9, modifiers: .command, characters: "v") == .paste)
        #expect(KeyboardActivityMonitor.classify(keyCode: 12, modifiers: .command, characters: "q") == nil)
        #expect(KeyboardActivityMonitor.classify(keyCode: 0, modifiers: [], characters: "a") == .character)
    }

    @Test func typingExpressionsStartAndEndCleanly() throws {
        let resting = EyeAppearance(gazeX: 0.2)
        for expression in [EyeExpression.dizzy, .skeptical, .pleased, .glanceDown] {
            let frames = EyeTimeline.frames(of: expression, side: .left, resting: resting)
            #expect(frames.first == resting)
            #expect(frames.last == resting)
        }
        let focused = EyeTimeline.frames(of: .focused, side: .left, resting: resting)
        let first = try #require(focused.first)
        let last = try #require(focused.last)
        #expect(abs(first.gazeX - last.gazeX) < 0.0001)
        #expect(EyeTimeline.frames(of: .coverEyes, side: .right, resting: resting).last == .covered)
    }
}

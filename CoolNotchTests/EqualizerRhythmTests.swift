import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct EqualizerRhythmTests {
    @Test func theRowIsAShortRunOfBars() {
        #expect((5...6).contains(EqualizerRhythm.bars.count))
    }

    @Test func everyBarStaysBetweenADotAndFullHeight() {
        for bar in EqualizerRhythm.bars {
            #expect(bar.lowest >= 0)
            #expect(bar.highest <= 1)
            #expect(bar.swing > bar.ripple)
        }
    }

    @Test func noTwoBarsShareAPeriod() {
        let periods = EqualizerRhythm.bars.flatMap { [$0.swingPeriod, $0.ripplePeriod] }

        #expect(Set(periods).count == periods.count)
    }

    @Test func aBarsTwoSwingsNeverFallBackIntoStepQuickly() {
        for bar in EqualizerRhythm.bars {
            let ratio = bar.swingPeriod / bar.ripplePeriod

            #expect(abs(ratio - ratio.rounded()) > 0.05)
        }
    }

    @Test func neighboursStartInOppositeDirections() {
        for index in EqualizerRhythm.bars.indices.dropLast() {
            #expect(EqualizerRhythm.startsRising(barAt: index) != EqualizerRhythm.startsRising(barAt: index + 1))
        }
    }

    @Test func aSwingStartsAndEndsAtRestAndIsSymmetric() {
        let rising = EqualizerRhythm.swingOffsets(amplitude: 0.3, startsRising: true)
        let falling = EqualizerRhythm.swingOffsets(amplitude: 0.3, startsRising: false)

        #expect(rising == [0, 0.3, 0, -0.3, 0])
        #expect(falling == rising.map { -$0 })
        #expect(rising.reduce(0, +) == 0)
    }

    @Test func theLoopOnlyRunsWhilePlayingAndVisible() {
        typealias Conditions = VisualizerPose.Conditions

        #expect(VisualizerPose(Conditions(isPlaying: true, isVisibleToUser: true, reducesMotion: false)) == .looping)
        #expect(VisualizerPose(Conditions(isPlaying: false, isVisibleToUser: true, reducesMotion: false)) == .resting)
        #expect(VisualizerPose(Conditions(isPlaying: true, isVisibleToUser: false, reducesMotion: false)) == .resting)
    }

    @Test func reduceMotionShowsAStillPlayingPoseInsteadOfTheLoop() {
        typealias Conditions = VisualizerPose.Conditions

        #expect(VisualizerPose(Conditions(isPlaying: true, isVisibleToUser: true, reducesMotion: true)) == .still)
        #expect(VisualizerPose(Conditions(isPlaying: false, isVisibleToUser: true, reducesMotion: true)) == .resting)
    }

    @Test func savedEffectChoiceKeepsLoadingAndTheDefaultIsTheEqualizer() throws {
        let defaults = try makeIsolatedDefaults()
        #expect(LiveActivitySettings(defaults: defaults).mediaEffect == .equalizer)

        defaults.set("peakBars", forKey: "liveActivities.media.effect")
        #expect(LiveActivitySettings(defaults: defaults).mediaEffect == .peakBars)
    }

    @Test func aChoiceMadeBeforeTheEqualizerExistedDoesNotHideIt() throws {
        let defaults = try makeIsolatedDefaults()
        defaults.set("ledMatrix", forKey: "liveActivities.media.effectType")
        #expect(LiveActivitySettings(defaults: defaults).mediaEffect == .equalizer)
    }
}

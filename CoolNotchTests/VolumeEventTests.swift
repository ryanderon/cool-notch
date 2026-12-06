import CoreGraphics
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct VolumeEventTests {
    private func reading(_ level: Double, muted: Bool = false) -> OutputVolume {
        OutputVolume(level: level, isMuted: muted)
    }

    @Test func theFirstReadingIsOnlyABaseline() {
        var detector = VolumeEventDetector()

        detector.consume(reading(0.5))

        #expect(detector.event == nil)
    }

    @Test func aStepOfTheVolumeKeysIsAnEventAndARepeatedCallbackIsNot() {
        var detector = VolumeEventDetector()
        detector.consume(reading(0.5))

        detector.consume(reading(0.5625))
        #expect(detector.event == VolumeEvent(level: 0.5625, isMuted: false))

        detector.consume(reading(0.5625))
        #expect(detector.event == nil)
    }

    @Test func aQuarterStepStillCounts() {
        var detector = VolumeEventDetector()
        detector.consume(reading(0.5))

        detector.consume(reading(0.5 + 1.0 / 64))

        #expect(detector.event != nil)
    }

    @Test func mutingAtTheSameLevelIsAnEvent() {
        var detector = VolumeEventDetector()
        detector.consume(reading(0.5))

        detector.consume(reading(0.5, muted: true))

        #expect(detector.event == VolumeEvent(level: 0.5, isMuted: true))
        #expect(detector.event?.isSilent == true)
    }

    @Test func anotherOutputDeviceStartsFromItsOwnBaseline() {
        var detector = VolumeEventDetector()
        detector.consume(reading(0.2))

        detector.forgetBaseline()
        detector.consume(reading(0.9))

        #expect(detector.event == nil)
    }

    @Test(arguments: [
        (0.0, false, "speaker.slash.fill"), (0.6, true, "speaker.slash.fill"), (0.2, false, "speaker.wave.1.fill"),
        (0.5, false, "speaker.wave.2.fill"), (1.0, false, "speaker.wave.3.fill")
    ])
    func theSpeakerShowsMoreWavesForMoreVolume(level: Double, isMuted: Bool, image: String) {
        #expect(VolumeEvent(level: level, isMuted: isMuted).systemImage == image)
    }

    @Test func theLevelIsReadOutAsAPercentage() {
        #expect(VolumeEvent(level: 0.5625, isMuted: false).percent == 56)
    }

    @Test func theVolumeShowsOverMusicAndLeavesMomentsAfterTheLastChange() throws {
        let clock = TestClock()
        let coordinator = ActivityCoordinator(settings: SettingsStore(defaults: try makeIsolatedDefaults())) { clock.now }
        let volume = LiveActivity.volume(VolumeEvent(level: 0.5, isMuted: false))
        coordinator.post(.media, lifetime: .ongoing)

        coordinator.post(volume, lifetime: .momentary)
        #expect(coordinator.presentation == .liveActivity(volume))

        clock.advance(by: ActivityCoordinator.momentaryDuration - 0.5)
        coordinator.post(volume, lifetime: .momentary)
        clock.advance(by: ActivityCoordinator.momentaryDuration - 0.5)
        coordinator.settingsDidChange()
        #expect(coordinator.presentation == .liveActivity(volume))

        clock.advance(by: 1)
        coordinator.settingsDidChange()
        #expect(coordinator.presentation == .liveActivity(.media))
    }

    @Test func theVolumeActivityIsOnByDefaultAndItsWingFitsTheBar() throws {
        let settings = LiveActivitySettings(defaults: try makeIsolatedDefaults())
        let layout = NotchLayout(
            notchSize: CGSize(width: 186, height: 32), contentPadding: 12, nookWidgetWidths: [5],
            showsDividers: true, trayWidth: 11, dropAreaWidth: 11, hasCompanionWings: false
        )
        let volume = LiveActivity.volume(VolumeEvent(level: 0.5, isMuted: false))
        let insets = layout.liveActivityInsets

        #expect(settings.isKindEnabled(.volume))
        #expect(layout.trailingWingWidth(for: volume) - insets.trailingInner - insets.trailingOuter
            >= ActivityLevelBar.size.width)
    }
}

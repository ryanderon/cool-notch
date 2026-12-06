import Foundation
import Testing
@testable import CoolNotch

/// A level that lives in memory, so no test touches the Mac's real volume or brightness.
@MainActor
private final class FakeControl: VolumeControl {
    var level: Double?
    var isMuted: Bool?
    var failure: LevelControlError?
    private(set) var writes = 0

    init(level: Double?, isMuted: Bool? = false) {
        self.level = level
        self.isMuted = isMuted
    }

    func setLevel(_ level: Double) throws(LevelControlError) {
        if let failure { throw failure }
        self.level = level
        writes += 1
    }

    func setMuted(_ isMuted: Bool) throws(LevelControlError) {
        if let failure { throw failure }
        self.isMuted = isMuted
        writes += 1
    }
}

@MainActor
struct HardwareKeyTests {
    private let volume = FakeControl(level: 0.5)
    private let display = FakeControl(level: 0.5)
    private let keyboard = FakeControl(level: 0.5)

    private var responder: HardwareKeyResponder {
        HardwareKeyResponder(controls: HardwareControls(volume: volume, display: display, keyboard: keyboard))
    }

    private func press(_ key: HardwareKey, option: Bool = false, shift: Bool = false, isDown: Bool = true) -> HardwareKeyPress {
        HardwareKeyPress(key: key, isDown: isDown, modifiers: HardwareKeyModifiers(isOptionDown: option, isShiftDown: shift))
    }

    // MARK: Decoding

    @Test(arguments: [
        (0, HardwareKey.volumeUp), (1, .volumeDown), (7, .mute), (2, .brightnessUp), (3, .brightnessDown),
        (21, .backlightUp), (22, .backlightDown)
    ])
    func keyCodesAreTheOnesTheSystemHeaderNames(code: Int, key: HardwareKey) {
        let down = HardwareKeyPress(data1: code << 16 | 0xA00, modifiers: HardwareKeyModifiers())
        let up = HardwareKeyPress(data1: code << 16 | 0xB00, modifiers: HardwareKeyModifiers())

        #expect(down == HardwareKeyPress(key: key, isDown: true))
        #expect(up == HardwareKeyPress(key: key, isDown: false))
    }

    @Test func aHeldKeyRepeatsAsFurtherPresses() {
        let repeated = HardwareKeyPress(data1: 0 << 16 | 0xA01, modifiers: HardwareKeyModifiers())

        #expect(repeated?.isDown == true)
    }

    @Test func otherKeysAndOtherStatesAreNotHardwareKeys() {
        // 16 is play/pause; 0xC is neither pressed nor released.
        #expect(HardwareKeyPress(data1: 16 << 16 | 0xA00, modifiers: HardwareKeyModifiers()) == nil)
        #expect(HardwareKeyPress(data1: 0 << 16 | 0xC00, modifiers: HardwareKeyModifiers()) == nil)
    }

    // MARK: Steps

    @Test func aStepIsASixteenthAndAFineStepASixtyFourth() {
        #expect(LevelStep.level(after: 0.5, direction: .up, isFine: false) == 0.5625)
        #expect(LevelStep.level(after: 0.5, direction: .down, isFine: false) == 0.4375)
        #expect(LevelStep.level(after: 0.5, direction: .up, isFine: true) == 0.515625)
    }

    @Test func aLevelBetweenTwoLinesLandsOnTheNextLineThatWay() {
        #expect(LevelStep.level(after: 0.53, direction: .up, isFine: false) == 0.5625)
        #expect(LevelStep.level(after: 0.53, direction: .down, isFine: false) == 0.5)
    }

    @Test func floatNoiseAroundALineDoesNotCostOrSkipAStep() {
        #expect(LevelStep.level(after: 0.56249994, direction: .up, isFine: false) == 0.625)
        #expect(LevelStep.level(after: 0.56250006, direction: .down, isFine: false) == 0.5)
    }

    @Test func levelsStopAtEmptyAndFull() {
        #expect(LevelStep.level(after: 1, direction: .up, isFine: false) == 1)
        #expect(LevelStep.level(after: 0, direction: .down, isFine: true) == 0)
        #expect(LevelStep.level(after: 0.99, direction: .up, isFine: false) == 1)
    }

    // MARK: Responding

    @Test func volumeKeysMoveTheVolumeAndSayWhatToShow() {
        #expect(responder.activity(for: press(.volumeUp)) == .volume(VolumeEvent(level: 0.5625, isMuted: false)))
        #expect(volume.level == 0.5625)

        #expect(responder.activity(for: press(.volumeDown, option: true, shift: true))
            == .volume(VolumeEvent(level: 0.546875, isMuted: false)))
    }

    @Test func aPressAtFullVolumeIsStillShown() {
        volume.level = 1

        #expect(responder.activity(for: press(.volumeUp)) == .volume(VolumeEvent(level: 1, isMuted: false)))
    }

    @Test func muteTogglesAndKeepsTheLevel() {
        #expect(responder.activity(for: press(.mute)) == .volume(VolumeEvent(level: 0.5, isMuted: true)))
        #expect(responder.activity(for: press(.mute)) == .volume(VolumeEvent(level: 0.5, isMuted: false)))
        #expect(volume.level == 0.5)
    }

    @Test func turningUpUnmutesAndTurningDownStaysQuiet() {
        volume.isMuted = true
        #expect(responder.activity(for: press(.volumeDown)) == .volume(VolumeEvent(level: 0.4375, isMuted: true)))

        #expect(responder.activity(for: press(.volumeUp)) == .volume(VolumeEvent(level: 0.5, isMuted: false)))
        #expect(volume.isMuted == false)
    }

    @Test func brightnessAndBacklightKeysMoveTheirOwnLevel() {
        #expect(responder.activity(for: press(.brightnessUp))
            == .brightness(BrightnessEvent(target: .display, level: 0.5625)))
        #expect(responder.activity(for: press(.backlightDown))
            == .brightness(BrightnessEvent(target: .keyboard, level: 0.4375)))
        #expect(display.level == 0.5625)
        #expect(keyboard.level == 0.4375)
        #expect(volume.writes == 0)
    }

    @Test func aReleaseIsTakenWithItsPressButChangesNothing() {
        #expect(responder.activity(for: press(.volumeUp, isDown: false)) == .volume(VolumeEvent(level: 0.5, isMuted: false)))
        #expect(responder.activity(for: press(.brightnessUp, isDown: false)) != nil)
        #expect(volume.writes == 0)
        #expect(display.writes == 0)
    }

    @Test func optionAloneLeavesTheKeyToSystemSettings() {
        #expect(responder.activity(for: press(.volumeUp, option: true)) == nil)
        #expect(responder.activity(for: press(.brightnessDown, option: true)) == nil)
        #expect(volume.writes == 0)
    }

    @Test func aKeyWithNothingToControlStaysWithMacOS() {
        volume.level = nil
        keyboard.level = nil

        #expect(responder.activity(for: press(.volumeUp)) == nil)
        #expect(responder.activity(for: press(.mute)) == nil)
        #expect(responder.activity(for: press(.backlightUp)) == nil)
        #expect(responder.activity(for: press(.brightnessUp)) != nil)
    }

    @Test func aRefusedChangeHandsTheKeyBackInsteadOfSwallowingIt() {
        volume.failure = .rejected
        display.failure = .unavailable

        #expect(responder.activity(for: press(.volumeUp)) == nil)
        #expect(responder.activity(for: press(.mute)) == nil)
        #expect(responder.activity(for: press(.brightnessUp)) == nil)
    }

    // MARK: Showing

    @Test func brightnessShowsTheRightSymbolAndHasItsOwnWingRoom() {
        #expect(BrightnessEvent(target: .display, level: 0.2).systemImage == "sun.min.fill")
        #expect(BrightnessEvent(target: .display, level: 0.9).systemImage == "sun.max.fill")
        #expect(BrightnessEvent(target: .keyboard, level: 0.2).systemImage == "light.min")
        #expect(BrightnessEvent(target: .keyboard, level: 0.9).systemImage == "light.max")
        #expect(LiveActivity.brightness(BrightnessEvent(target: .display, level: 0.4)).keyLevel == 0.4)
        #expect(LiveActivity.volume(VolumeEvent(level: 0.4, isMuted: true)).keyLevel == 0)
        #expect(LiveActivity.media.keyLevel == nil)
    }

    @Test func keysAreOnlyTakenWhileTheirLevelWouldBeSeen() throws {
        let settings = SettingsStore(defaults: try makeIsolatedDefaults())
        let coordinator = ActivityCoordinator(settings: settings)
        #expect(coordinator.canPresent(.volume))

        coordinator.open(.music)
        #expect(!coordinator.canPresent(.volume))

        coordinator.close()
        coordinator.showTeleprompter()
        #expect(!coordinator.canPresent(.brightness))

        coordinator.hideTeleprompter()
        coordinator.updateScreen(ScreenContext(hasNotch: true, isFullscreenActive: false, hidesActivities: true))
        #expect(!coordinator.canPresent(.volume))

        coordinator.updateScreen(ScreenContext())
        settings.liveActivities.enabledKinds.remove(.brightness)
        #expect(!coordinator.canPresent(.brightness))
        #expect(coordinator.canPresent(.volume))
    }

    @Test func theKeysStayWithMacOSUntilTheSettingIsTurnedOn() throws {
        let settings = LiveActivitySettings(defaults: try makeIsolatedDefaults())
        #expect(!settings.takesHardwareKeys)

        settings.replacesSystemHUD = true
        #expect(settings.takesHardwareKeys)

        settings.enabledKinds.subtract([.volume, .brightness])
        #expect(!settings.takesHardwareKeys)
    }

    @Test func aTapWithoutThePermissionRefusesToStartAndTakesNothing() {
        // The test runner is not trusted for Accessibility, which is exactly the state before the user allows it.
        guard !AccessibilityTrust.isGranted else { return }
        let tap = HardwareKeyTap()

        #expect(throws: HardwareKeyTapError.notTrusted) { try tap.start() }
        #expect(!tap.isRunning)
        tap.stop()
    }
}

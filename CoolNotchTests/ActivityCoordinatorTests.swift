import AppKit
import Foundation
import Testing
@testable import CoolNotch

@MainActor
final class TestClock {
    var now = Date(timeIntervalSince1970: 1_000_000)

    func advance(by seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
    }
}

@MainActor
struct ActivityCoordinatorTests {
    private let settings: SettingsStore
    private let clock: TestClock
    private let coordinator: ActivityCoordinator
    private let charging = LiveActivity.battery(BatteryEvent(level: 80, isCharging: true, reason: .pluggedIn))

    init() throws {
        let clock = TestClock()
        self.clock = clock
        settings = SettingsStore(defaults: try makeIsolatedDefaults())
        coordinator = ActivityCoordinator(settings: settings) { clock.now }
    }

    @Test func startsClosed() {
        #expect(coordinator.presentation == .closed)
        #expect(!coordinator.isPointerInside)
    }

    @Test func teleprompterStaysWhenThePointerLeaves() {
        coordinator.showTeleprompter()
        coordinator.pointerEntered()
        coordinator.pointerExited()
        #expect(coordinator.presentation == .teleprompter)
    }

    @Test func hoverNeverOpensTheNookOverTheTeleprompter() {
        settings.general.alwaysOpenOnHover = true
        coordinator.showTeleprompter()
        coordinator.pointerEntered()
        #expect(coordinator.presentation == .teleprompter)
    }

    @Test func choosingATabLeavesTheTeleprompter() {
        coordinator.showTeleprompter()
        coordinator.open(.music)
        #expect(coordinator.presentation == .open(.music))

        coordinator.pointerEntered()
        coordinator.pointerExited()
        #expect(coordinator.presentation == .closed)
    }

    @Test func closeEndsTheTeleprompter() {
        coordinator.showTeleprompter()
        coordinator.close()
        #expect(coordinator.presentation == .closed)
    }

    @Test func attentionPulseClearsItselfAfterItsDuration() {
        coordinator.requestAttention(.signal)
        #expect(coordinator.attention?.tone == .signal)

        clock.advance(by: ActivityCoordinator.attentionDuration + 0.1)
        coordinator.settingsDidChange()
        #expect(coordinator.attention == nil)
    }

    @Test func everyAttentionRequestRestartsTheGlow() {
        coordinator.requestAttention(.accent)
        let first = coordinator.attention?.id
        coordinator.requestAttention(.accent)
        #expect(coordinator.attention?.id != first)
    }

    @Test func attentionIsSilentWhenGlowIsOff() {
        settings.theme.isGlowEnabled = false
        coordinator.requestAttention(.signal)
        #expect(coordinator.attention == nil)
    }

    @Test func openAndCloseNook() {
        coordinator.open()
        #expect(coordinator.presentation == .open(.nook))

        coordinator.close()
        #expect(coordinator.presentation == .closed)
    }

    @Test func disabledNookIgnoresOpenButTrayStillOpens() {
        settings.nook.isEnabled = false

        coordinator.open()
        #expect(coordinator.presentation == .closed)

        coordinator.open(.tray)
        #expect(coordinator.presentation == .open(.tray))
    }

    @Test func reachingForAPermissionRequestOpensTheClaudeTabWithoutRememberingIt() {
        settings.liveActivities.enabledKinds.insert(.claudeCode)
        settings.shelf.remembersLastTab = true
        coordinator.open(.music)
        coordinator.close()
        let asking = ClaudeCodeStatus(
            sessionID: "a", projectName: "notch", phase: .needsPermission, detail: "Bash", isAnswerable: true
        )
        coordinator.post(.claudeCode(asking), lifetime: .ongoing)

        coordinator.open()
        #expect(coordinator.presentation == .open(.claude))

        coordinator.close()
        coordinator.end(.claudeCode)
        coordinator.open()
        #expect(coordinator.presentation == .open(.music))
    }

    @Test func hoverOpensOnlyWhenOpenOnHoverIsOn() {
        coordinator.pointerEntered()
        #expect(coordinator.presentation == .closed)
        #expect(coordinator.isPointerInside)

        coordinator.pointerExited()
        settings.general.alwaysOpenOnHover = true
        coordinator.pointerEntered()
        #expect(coordinator.presentation == .open(.nook))
    }

    @Test func pointerExitClosesByDefault() {
        coordinator.pointerEntered()
        coordinator.open()

        coordinator.pointerExited()

        #expect(coordinator.presentation == .closed)
    }

    @Test func gameOrChatKeepsTheNookOpenUntilItEnds() {
        coordinator.pointerEntered()
        coordinator.open()
        coordinator.interactionBegan()

        coordinator.pointerExited()
        #expect(coordinator.presentation == .open(.nook))

        coordinator.interactionEnded()
        #expect(coordinator.presentation == .closed)
    }

    @Test func typingKeepsTheNookOpenWhileThePointerIsAway() {
        coordinator.open()
        coordinator.typingBegan()

        coordinator.pointerExited()
        #expect(coordinator.presentation == .open(.nook))

        coordinator.typingEnded()
        #expect(coordinator.presentation == .closed)
    }

    @Test func clickOutsideAndAppSwitchClose() {
        coordinator.open()
        coordinator.interactionBegan()
        coordinator.clickedOutside()
        #expect(coordinator.presentation == .closed)

        coordinator.open()
        coordinator.switchedToAnotherApp()
        #expect(coordinator.presentation == .closed)
    }

    @Test func clickOutsideModeIgnoresThePointer() {
        settings.general.nookCloseBehavior = .clickOutside
        coordinator.pointerEntered()
        coordinator.open()

        coordinator.pointerExited()
        #expect(coordinator.presentation == .open(.nook))

        coordinator.clickedOutside()
        #expect(coordinator.presentation == .closed)
    }

    @Test func manualModeClosesOnlyExplicitly() {
        settings.general.nookCloseBehavior = .manual
        coordinator.pointerEntered()
        coordinator.open()

        coordinator.pointerExited()
        coordinator.clickedOutside()
        coordinator.switchedToAnotherApp()
        #expect(coordinator.presentation == .open(.nook))

        coordinator.close()
        #expect(coordinator.presentation == .closed)
    }

    @Test func typingLockKeepsNotchOpenUntilExplicitClose() {
        settings.general.lockWhileTyping = true
        coordinator.open()
        coordinator.typingBegan()
        coordinator.typingEnded()

        coordinator.pointerExited()
        coordinator.clickedOutside()
        #expect(coordinator.presentation == .open(.nook))

        coordinator.close()
        #expect(coordinator.presentation == .closed)
    }

    @Test func dragShowsDropAreaOverEverything() {
        coordinator.open()

        coordinator.dragEntered()
        #expect(coordinator.presentation == .dropArea)

        coordinator.dragExited()
        #expect(coordinator.presentation == .open(.nook))
    }

    @Test func disabledActivityKindIsIgnored() {
        coordinator.post(charging, lifetime: .transient)

        #expect(coordinator.presentation == .closed)
    }

    @Test func transientActivityExpiresAfterInactivityTimeout() {
        settings.liveActivities.enabledKinds.insert(.battery)
        coordinator.post(charging, lifetime: .transient)
        #expect(coordinator.presentation == .liveActivity(charging))

        clock.advance(by: 10)
        coordinator.settingsDidChange()

        #expect(coordinator.presentation == .closed)
    }

    @Test func swipedAwayActivityComesBackOnNewEventWhenAutoUnhideIsOn() {
        coordinator.post(.media, lifetime: .ongoing)
        coordinator.hideVisibleActivity()
        #expect(coordinator.presentation == .closed)

        coordinator.post(.media, lifetime: .ongoing)

        #expect(coordinator.presentation == .liveActivity(.media))
    }

    @Test func swipedAwayActivityPeeksOnHover() {
        settings.liveActivities.unhideAutomatically = false
        coordinator.post(.media, lifetime: .ongoing)
        coordinator.hideVisibleActivity()

        coordinator.pointerEntered()

        #expect(coordinator.presentation == .liveActivity(.media))
    }

    @Test func fullscreenOnlyShowsAllowedKinds() {
        settings.liveActivities.visibleInFullscreen = [.filesTray]
        coordinator.post(.media, lifetime: .ongoing)

        coordinator.updateScreen(ScreenContext(hasNotch: true, isFullscreenActive: true))

        #expect(coordinator.presentation == .closed)
    }

    @Test func nonNotchedScreenCanHideActivities() {
        settings.liveActivities.hideOnNonNotched = true
        coordinator.post(.media, lifetime: .ongoing)

        coordinator.updateScreen(ScreenContext(hasNotch: false, isFullscreenActive: false))

        #expect(coordinator.presentation == .closed)
    }

    @Test func tapOnInteractiveActivityRequestsItsAction() {
        var requested: LiveActivity?
        coordinator.activityActionRequested = { requested = $0 }
        coordinator.post(.media, lifetime: .ongoing)

        coordinator.activityTapped()

        #expect(requested == .media)
    }

    @Test func trackChangeShowsTitleBrieflyUnderMediaActivity() {
        coordinator.post(.media, lifetime: .ongoing)

        coordinator.mediaTrackChanged()
        #expect(coordinator.isShowingTrackTitle)

        clock.advance(by: ActivityCoordinator.trackTitleDuration)
        coordinator.settingsDidChange()
        #expect(!coordinator.isShowingTrackTitle)
        #expect(coordinator.presentation == .liveActivity(.media))
    }

    @Test func trackTitleIsNotShownWhileNookIsOpen() {
        coordinator.post(.media, lifetime: .ongoing)
        coordinator.open()

        coordinator.mediaTrackChanged()

        #expect(!coordinator.isShowingTrackTitle)
    }

    @Test func tapOnNonInteractiveActivityOpensNook() {
        settings.liveActivities.isInteractive = false
        coordinator.post(.media, lifetime: .ongoing)

        coordinator.activityTapped()

        #expect(coordinator.presentation == .open(.nook))
    }
}

@MainActor
struct EditingShortcutTests {
    @Test func commandShortcutsMapToEditingActions() {
        #expect(EditingShortcut.action(key: "a", modifiers: .command) == #selector(NSResponder.selectAll(_:)))
        #expect(EditingShortcut.action(key: "v", modifiers: .command) == #selector(NSText.paste(_:)))
        #expect(EditingShortcut.action(key: "z", modifiers: [.command, .shift]) == Selector(("redo:")))
    }

    @Test func otherKeysAreLeftAlone() {
        #expect(EditingShortcut.action(key: "a", modifiers: []) == nil)
        #expect(EditingShortcut.action(key: "q", modifiers: .command) == nil)
    }
}

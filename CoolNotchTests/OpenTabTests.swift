import AppKit
import Foundation
import Testing
@testable import CoolNotch

@MainActor
struct OpenTabTests {
    private let settings: SettingsStore
    private let coordinator: ActivityCoordinator

    init() throws {
        settings = SettingsStore(defaults: try makeIsolatedDefaults())
        coordinator = ActivityCoordinator(settings: settings)
    }

    @Test func policyOpensTheNookUnlessASettingSaysOtherwise() {
        let policy = OpenTabPolicy(opensTrayWhenFilled: false, remembersLastTab: false)

        #expect(policy.tab(lastOpenedTab: .claude, trayHasFiles: true) == .nook)
    }

    @Test func policyOpensTheTrayOnlyWhileItHasFiles() {
        let policy = OpenTabPolicy(opensTrayWhenFilled: true, remembersLastTab: false)

        #expect(policy.tab(lastOpenedTab: .nook, trayHasFiles: true) == .tray)
        #expect(policy.tab(lastOpenedTab: .claude, trayHasFiles: false) == .nook)
    }

    @Test func policyReturnsToTheLastTab() {
        let policy = OpenTabPolicy(opensTrayWhenFilled: false, remembersLastTab: true)

        #expect(policy.tab(lastOpenedTab: .claude, trayHasFiles: true) == .claude)
    }

    @Test func policyPrefersAFilledTrayOverTheLastTab() {
        let policy = OpenTabPolicy(opensTrayWhenFilled: true, remembersLastTab: true)

        #expect(policy.tab(lastOpenedTab: .claude, trayHasFiles: true) == .tray)
        #expect(policy.tab(lastOpenedTab: .claude, trayHasFiles: false) == .claude)
    }

    @Test func openingLandsOnTheTrayWhileItHasFiles() {
        settings.shelf.opensTrayWhenFilled = true
        coordinator.updateTrayItemCount(2)

        coordinator.open()
        #expect(coordinator.presentation == .open(.tray))

        coordinator.close()
        coordinator.updateTrayItemCount(0)
        coordinator.open()
        #expect(coordinator.presentation == .open(.nook))
    }

    @Test func openingReturnsToTheTabUsedLast() {
        settings.shelf.remembersLastTab = true
        coordinator.open(.claude)
        coordinator.close()

        coordinator.open()
        #expect(coordinator.presentation == .open(.claude))
    }

    @Test func hoverOpenAndToggleFollowTheSameRule() {
        settings.shelf.opensTrayWhenFilled = true
        settings.general.alwaysOpenOnHover = true
        coordinator.updateTrayItemCount(1)

        coordinator.pointerEntered()
        #expect(coordinator.presentation == .open(.tray))

        coordinator.close()
        coordinator.toggleOpen()
        #expect(coordinator.presentation == .open(.tray))
    }

    @Test func namingATabIgnoresBothSettings() {
        settings.shelf.opensTrayWhenFilled = true
        settings.shelf.remembersLastTab = true
        coordinator.updateTrayItemCount(3)

        coordinator.open(.nook)
        #expect(coordinator.presentation == .open(.nook))
    }

    @Test func withoutTheSettingsAnOpenStillLandsOnTheNook() {
        coordinator.updateTrayItemCount(3)
        coordinator.open(.tray)
        coordinator.close()

        coordinator.open()
        #expect(coordinator.presentation == .open(.nook))
    }
}

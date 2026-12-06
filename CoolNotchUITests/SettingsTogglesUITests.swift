import XCTest

/// Opens Settings and flips the Eye and Pet switches, so a Settings layout change can't silently break them.
/// The app runs on throwaway settings, so the user's own are never touched.
final class SettingsTogglesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEyeAndPetCanBeToggled() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-openSettingsOnLaunch", "-uiTestingSettings"]
        app.launch()
        app.activate()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10), "Settings window did not open")

        // Every pane is a row in the sidebar; none may be missing.
        for pane in ["General", "Theme", "Live Activities", "Nook", "Teleprompter", "Claude", "Pulse", "Eye", "Pet", "About"] {
            XCTAssertTrue(sidebarRow(pane, in: app).waitForExistence(timeout: 5), "\(pane) is missing from the sidebar")
        }
        try assertToggle(named: "Enable Eye", inTab: "Eye", of: app)
        try assertToggle(named: "Enable Pet", inTab: "Pet", of: app)
    }

    @MainActor
    private func sidebarRow(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.outlines.firstMatch.staticTexts[title]
    }

    @MainActor
    private func assertToggle(named title: String, inTab tab: String, of app: XCUIApplication) throws {
        let row = sidebarRow(tab, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 3), "\(tab) is missing from the sidebar")
        row.click()
        // SwiftUI puts a Form toggle's title in a sibling text, so the enable switch is found as the pane's first one.
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 3), "\(title) is missing in the \(tab) pane")
        let toggle = app.switches.firstMatch
        XCTAssertTrue(toggle.isHittable, "\(title) can't be clicked")
        let before = toggle.value as? Int
        toggle.click()
        let after = toggle.value as? Int
        XCTAssertNotEqual(before, after, "\(title) did not change when clicked")
        toggle.click()
        XCTAssertEqual(toggle.value as? Int, before, "\(title) did not switch back")
    }
}

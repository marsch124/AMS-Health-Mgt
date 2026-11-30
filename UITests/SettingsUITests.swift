import XCTest

/// One screen test for Settings: finds things by identifier. Written, not run here (the lead runs it).
final class SettingsUITests: XCTestCase {
    func testSettingsShowsItsSectionsAndTheErasePage() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample"]
        app.launch()
        // The gear on the first screen opens Settings (its identifier is set by the lead's MainView).
        let gear = app.buttons["settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10))
        gear.tap()
        XCTAssertTrue(app.staticTexts["version"].waitForExistence(timeout: 5) || app.otherElements["version"].exists || app.descendants(matching: .any)["version"].exists)
        for id in ["settings-lockMinutes", "papers-choose", "cloud-sync", "backup-now", "backup-prove", "export-make", "settings-log", "reminders-booster"] {
            let e = app.descendants(matching: .any)[id]
            if !e.exists { app.swipeUp() }
            XCTAssertTrue(e.waitForExistence(timeout: 3), id)
        }
        // The erase page lists what it covers and keeps its button off until the name is typed.
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        let person = app.descendants(matching: .any)["person-p_sample_erik"]
        XCTAssertTrue(person.waitForExistence(timeout: 3))
        person.tap()
        app.descendants(matching: .any)["person-erase"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["erase-covers"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["erase-go"].isEnabled)
    }
}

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
        // Settings is one long form: scroll down until each thing has appeared (the version is at the very bottom, under "Om").
        for id in ["settings-lockMinutes", "papers-choose", "cloud-sync", "backup-now", "backup-prove", "export-make", "settings-log", "reminders-booster", "version"] {
            let e = app.descendants(matching: .any)[id]
            for _ in 0..<12 where !e.exists { app.swipeUp() }
            XCTAssertTrue(e.waitForExistence(timeout: 3), id)
        }
        // The erase page lists what it covers and keeps its button off until the name is typed.
        let person = app.descendants(matching: .any)["person-p_sample_erik"]
        for _ in 0..<25 where !person.exists { app.swipeDown() }
        XCTAssertTrue(person.waitForExistence(timeout: 3))
        person.tap()
        app.descendants(matching: .any)["person-erase"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["erase-covers"].waitForExistence(timeout: 3))
        let go = app.descendants(matching: .any)["erase-go"].firstMatch
        for _ in 0..<8 where !go.exists { app.swipeUp() }
        XCTAssertTrue(go.exists)
        XCTAssertFalse(go.isEnabled)
    }
}

import XCTest

/// One screen test for Hud: the page, the main button, and the "Nytt märke" sheet opened and cancelled.
/// Launch: -uiTesting -sample -open hud. (Written, not run by the lane.)
final class HudUITests: XCTestCase {
    func testTheHudPageOpensTheNewMarkSheetAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "hud"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["hud-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["hud-add-mark"].exists, "the main button Nytt märke")
        XCTAssertTrue(app.buttons["hud-add-flare"].exists, "Nytt besvär")

        app.buttons["hud-add-mark"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["hud-markform-name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["hud-markform-save"].exists)
        app.buttons["hud-markform-cancel"].tap()
        XCTAssertTrue(app.buttons["hud-add-mark"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

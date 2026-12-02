import XCTest

/// One screen test for Ögon: the page, the main button, and the "Nytt synprov" sheet opened and cancelled.
/// Launch: -uiTesting -sample -open ogon. (Written, not run by the lane.)
final class OgonUITests: XCTestCase {
    func testTheOgonPageOpensTheNewTestSheetAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "ogon"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["ogon-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ogon-new-test"].exists, "the main button Nytt synprov")
        XCTAssertTrue(app.buttons["ogon-new-note"].exists, "Ny anteckning")

        app.buttons["ogon-new-test"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["ogon-testform"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ogon-testform-save"].exists)
        app.buttons["ogon-testform-cancel"].tap()
        XCTAssertTrue(app.buttons["ogon-new-test"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

import XCTest

/// One screen test for Sömn: the page, the main button, and the "Nytt problem" sheet opened and cancelled.
/// Launch: -uiTesting -sample -open somn. (Written, not run by the lane.)
final class SomnUITests: XCTestCase {
    func testTheSomnPageOpensTheNewProblemSheetAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "somn"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["somn-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["somn-add-problem"].exists, "the main button Nytt problem")
        XCTAssertTrue(app.buttons["somn-add-snore"].exists, "Ny anteckning om snarkning")

        app.buttons["somn-add-problem"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["somn-problemform-kind"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["somn-problemform-save"].exists)
        app.buttons["somn-problemform-cancel"].tap()
        XCTAssertTrue(app.buttons["somn-add-problem"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

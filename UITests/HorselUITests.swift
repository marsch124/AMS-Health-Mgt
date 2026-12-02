import XCTest

/// One screen test for Hörsel: the page, the main button, and the "Nytt hörseltest" sheet opened and cancelled.
/// Launch: -uiTesting -sample -open horsel. (Written, not run by the lane.)
final class HorselUITests: XCTestCase {
    func testTheHorselPageOpensTheNewTestSheetAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "horsel"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["horsel-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["horsel-new-test"].exists, "the main button Nytt hörseltest")
        XCTAssertTrue(app.buttons["horsel-new-note"].exists, "Ny anteckning")

        app.buttons["horsel-new-test"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["horsel-testform"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["horsel-testform-save"].exists)
        app.buttons["horsel-testform-cancel"].tap()
        XCTAssertTrue(app.buttons["horsel-new-test"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

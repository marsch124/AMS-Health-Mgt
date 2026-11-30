import XCTest

/// One screen test for Tandvård: the page, a picked tooth, and the "Ny åtgärd" sheet. Launch: -uiTesting -sample -open tandvard -tooth:36.
/// (Written, not run by the lane.)
final class TandvardUITests: XCTestCase {
    func testTheTandvardPageOpensTheNewWorkSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "tandvard", "-tooth:36"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["tandvard-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tandvard-add"].exists, "the main button")
        XCTAssertTrue(app.descendants(matching: .any)["tandvard-tooth-title"].exists, "tooth 36 is picked")

        app.buttons["tandvard-add"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["tandvard-form-kind"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["tandvard-form-save"].exists)
        app.buttons["tandvard-form-cancel"].tap()
        XCTAssertTrue(app.buttons["tandvard-add"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

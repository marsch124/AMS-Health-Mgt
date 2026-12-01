import XCTest

/// One screen test for Allergier: the page and the "Ny överkänslighet" sheet. Launch: -uiTesting -sample -open allergier.
/// (Written, not run by the lane.)
final class AllergierUITests: XCTestCase {
    func testTheAllergierPageOpensTheNewEntrySheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "allergier"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["allergier-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["allergier-add"].exists, "the main button")
        XCTAssertTrue(app.buttons["allergier-card"].exists, "the card button")

        app.buttons["allergier-add"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["allergi-form-substance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["allergi-form-save"].exists)
        app.buttons["allergi-form-cancel"].tap()
        XCTAssertTrue(app.buttons["allergier-add"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

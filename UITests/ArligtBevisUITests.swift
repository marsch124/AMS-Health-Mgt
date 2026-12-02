import XCTest

/// One screen test for "Årligt bevis": open the ready-made report and close it. (Written, not run by the lane.)
final class ArligtBevisUITests: XCTestCase {
    func testTheProofSheetShowsItsHeadlineAndCloses() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-show:arligtBevisKlar"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["bevis-headline"].waitForExistence(timeout: 10))
        app.buttons["bevis-done"].tap()
        XCTAssertFalse(app.descendants(matching: .any)["bevis-headline"].waitForExistence(timeout: 3))
    }
}

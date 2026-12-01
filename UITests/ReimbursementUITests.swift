import XCTest

/// One screen test for "Kvitton för ersättning": open it from Kostnader and cancel. Launch: -uiTesting -sample -open:kostnader.
/// (Written, not run by the lane.)
final class ReimbursementUITests: XCTestCase {
    func testTheReimbursementSheetOpensAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:kostnader"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kostnader-screen"].waitForExistence(timeout: 10))
        let open = app.buttons["kostnader-reimbursement"]
        XCTAssertTrue(open.exists, "the button below the two main buttons")
        open.tap()
        XCTAssertTrue(app.buttons["reimbursement-cancel"].waitForExistence(timeout: 10), "the sheet is open")
        XCTAssertTrue(app.buttons["reimbursement-person"].exists, "the person picker")
        app.buttons["reimbursement-cancel"].tap()
        XCTAssertTrue(app.buttons["kostnader-reimbursement"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

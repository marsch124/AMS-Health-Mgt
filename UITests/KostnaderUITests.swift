import XCTest

/// One screen test for Kostnader: the page and the "Nytt apoteksköp" sheet. Launch: -uiTesting -sample -open kostnader.
/// (Written, not run by the lane.)
final class KostnaderUITests: XCTestCase {
    func testTheKostnaderPageOpensTheNewPaymentSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "kostnader"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kostnader-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["kostnader-new-payment"].exists, "the main button")
        XCTAssertTrue(app.buttons["kostnader-new-cost"].exists, "the second button")

        app.buttons["kostnader-new-payment"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["payment-form-amount"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["payment-form-save"].exists)
        app.buttons["payment-form-cancel"].tap()
        XCTAssertTrue(app.buttons["kostnader-new-payment"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

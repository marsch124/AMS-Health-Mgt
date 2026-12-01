import XCTest

/// Screen test for 0.11 Kvitto: the page has "Läs kvitto", and the review sheet opens and cancels.
/// Launch: -uiTesting -sample -open:kostnader (the review with an invented receipt: -show:kvittoReview). (Written, not run by the lane.)
final class KvittoUITests: XCTestCase {
    func testReadReceiptButtonIsOnTheKostnaderPage() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:kostnader"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kostnader-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["kostnader-read-receipt"].exists, "the Läs kvitto button")
        XCTAssertTrue(app.buttons["kostnader-new-payment"].exists, "Nytt apoteksköp is still the main button")
    }

    func testTheReviewSheetOpensAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:kostnader", "-show:kvittoReview"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kvitto-review"].waitForExistence(timeout: 10))
        // On iPhone the photo stands above the form: swipe until the amount is in sight.
        let amount = app.descendants(matching: .any)["kvitto-review-amount"]
        for _ in 0..<5 where !amount.exists { app.swipeUp() }
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["kvitto-mark-amount"].exists, "the read amount carries Från kvittot")
        XCTAssertTrue(app.buttons["kvitto-review-save"].exists)
        app.buttons["kvitto-review-cancel"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["kostnader-screen"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

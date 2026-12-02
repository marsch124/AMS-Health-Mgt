import XCTest

/// One screen test for "Exportera för vården": open it with the picture key and cancel. (Written, not run by the lane.)
final class VardExportUITests: XCTestCase {
    func testTheVardExportSheetOpensAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:kostnader", "-show:vardExport"]
        app.launch()
        XCTAssertTrue(app.buttons["vardexport-save"].waitForExistence(timeout: 10), "the sheet is open")
        app.buttons["vardexport-cancel"].tap()
        XCTAssertFalse(app.buttons["vardexport-save"].waitForExistence(timeout: 3), "the sheet is closed")
    }
}

import XCTest

/// One screen test for Kost: the page, the main button, and the "Ny måltid" sheet opened and cancelled.
/// Launch: -uiTesting -sample -open kost. (Written, not run by the lane.)
final class KostUITests: XCTestCase {
    func testTheKostPageOpensTheNewMealSheetAndCancels() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "kost"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kost-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["kost-add-meal"].exists, "the main button Ny måltid")
        XCTAssertTrue(app.buttons["kost-add-plan"].exists, "Min matplan")

        app.buttons["kost-add-meal"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["kost-mealform-text"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["kost-mealform-save"].exists)
        app.buttons["kost-mealform-cancel"].tap()
        XCTAssertTrue(app.buttons["kost-add-meal"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

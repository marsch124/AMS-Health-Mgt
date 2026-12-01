import XCTest

/// One screen test for Sinne: the page opens the "Ny rad i dagboken" sheet and Avbryt closes it. (Written, not run by the lane.)
final class SinneUITests: XCTestCase {
    func testTheSinnePageOpensTheDiarySheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "sinne"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["sinne-screen"].waitForExistence(timeout: 10))
        let add = app.buttons["sinne-add-diary"]
        XCTAssertTrue(add.exists, "the diary button")
        add.tap()
        XCTAssertTrue(app.descendants(matching: .any)["sinne-note-text"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sinne-note-save"].exists)
        app.buttons["sinne-note-cancel"].tap()
        XCTAssertTrue(app.buttons["sinne-add-diary"].waitForExistence(timeout: 5), "the sheet is closed")
    }
}

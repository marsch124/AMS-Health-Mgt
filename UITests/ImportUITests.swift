import XCTest

/// The Dokument screen and the import tray, with the invented sample data. Finds things by identifier only.
final class ImportUITests: XCTestCase {
    func testDokumentScreenAndTray() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "dokument"]
        app.launch()

        XCTAssertTrue(app.descendants(matching: .any)["dokument-list"].waitForExistence(timeout: 10))
        // The sample's vaccination card has an unclear bit, so "Att göra klart" is there with its resolve buttons.
        // The identifier sits on the row's container, so a button is also found by its word.
        XCTAssertTrue(app.buttons["Löst"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["dokument-row"].firstMatch.exists)
        XCTAssertTrue(app.buttons["paper-link"].firstMatch.exists)

        // Confirming: every value beside its cut-out, and the full-colour main button.
        app.buttons["dokument-confirm"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["confirm-view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["confirm-row"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["confirm-all"].exists)
        app.buttons["confirm-later"].tap()

        // The tray: choose files, paste, and the no-key note (tests run without a key).
        app.buttons["dokument-import"].tap()
        XCTAssertTrue(app.buttons["import-choose-files"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["import-paste"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["import-no-key"].exists)
        app.buttons["import-done"].tap()
    }
}

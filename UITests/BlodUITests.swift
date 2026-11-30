import XCTest

/// ONE screen test for the blood-values part. Written, not run, by the "blod" lane.
/// The lead wires BlodScreen into the Livslängd screen; until then this opens the part and looks for it.
final class BlodUITests: XCTestCase {
    func testBloodValuesScreenListsValuesOpensDetailAndAddsOne() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "livslangd"]
        app.launch()

        // Livslängd shows the four cards; the blood values are behind the first one.
        app.buttons["livslangd-card-blod"].firstMatch.tap()
        let screen = app.descendants(matching: .any)["blod-screen"]
        XCTAssertTrue(screen.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["blod-headline"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["blod-mode"].firstMatch.exists)

        // A value outside the lab's range carries the diamond mark and the words, never a colour alone.
        let row = app.descendants(matching: .any)["blod-row-ldl"]
        XCTAssertTrue(row.exists)
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["blod-summary"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["blod-chart"].firstMatch.exists)

        // "Forskning" is hidden until asked for, and says plainly when no guideline is filed.
        XCTAssertFalse(app.descendants(matching: .any)["blod-no-research"].firstMatch.exists)
        app.descendants(matching: .any)["blod-research"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["blod-no-research"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Avbryt"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["blod-no-research"].firstMatch.waitForNonExistence(timeout: 5))
        app.goBack()
        XCTAssertTrue(app.descendants(matching: .any)["blod-summary"].firstMatch.waitForNonExistence(timeout: 5), "back on the list")

        // Add a value: Avbryt and Spara are there, Spara waits for a test and a value.
        app.buttons["Lägg till värde"].firstMatch.tap()   // the identifier is lost on this inset button
        XCTAssertTrue(app.buttons["Avbryt"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Spara"].isEnabled)
        app.textFields["blod-field-analysis"].tap(); app.textFields["blod-field-analysis"].typeText("S-Ferritin")
        app.textFields["blod-field-value"].tap(); app.textFields["blod-field-value"].typeText("88")
        XCTAssertTrue(app.buttons["Spara"].isEnabled)
        app.buttons["Spara"].tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
    }
}

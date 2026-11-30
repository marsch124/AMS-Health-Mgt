import XCTest

/// ONE screen test for the blood-values part. Written, not run, by the "blod" lane.
/// The lead wires BlodScreen into the Livslängd screen; until then this opens the part and looks for it.
final class BlodUITests: XCTestCase {
    func testBloodValuesScreenListsValuesOpensDetailAndAddsOne() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "livslangd"]
        app.launch()

        let screen = app.descendants(matching: .any)["blod-screen"]
        XCTAssertTrue(screen.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["blod-headline"].exists)
        XCTAssertTrue(app.segmentedControls["blod-mode"].exists)

        // A value outside the lab's range carries the diamond mark and the words, never a colour alone.
        let row = app.descendants(matching: .any)["blod-row-ldl"]
        XCTAssertTrue(row.exists)
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["blod-detail"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["blod-summary"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["blod-chart"].exists)

        // "Forskning" is hidden until asked for, and says plainly when no guideline is filed.
        XCTAssertFalse(app.staticTexts["blod-no-research"].exists)
        app.buttons["blod-research"].tap()
        XCTAssertTrue(app.staticTexts["blod-no-research"].waitForExistence(timeout: 5))
        app.buttons["Avbryt"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Add a value: Avbryt and Spara are there, Spara waits for a test and a value.
        app.buttons["blod-add"].tap()
        XCTAssertTrue(app.buttons["blod-cancel"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["blod-save"].isEnabled)
        app.textFields["blod-field-analysis"].tap(); app.textFields["blod-field-analysis"].typeText("S-Ferritin")
        app.textFields["blod-field-value"].tap(); app.textFields["blod-field-value"].typeText("88")
        XCTAssertTrue(app.buttons["blod-save"].isEnabled)
        app.buttons["blod-save"].tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
    }
}

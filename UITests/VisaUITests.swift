import XCTest

/// Timeline, directory, profile and "Visa på mottagningen" — found by identifier. Launch: -uiTesting -sample -open tidslinje.
final class VisaUITests: XCTestCase {
    func testTimelineAndAddingAVisit() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "tidslinje"]
        app.launch()
        XCTAssertTrue(app.staticTexts["tidslinje-year-2021"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tidslinje-row-v_kiro1"].exists)
        app.buttons["tidslinje-add"].tap()
        let title = app.textFields["tidslinje-edit-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Kontroll")
        app.buttons["visa-save"].tap()
        XCTAssertTrue(app.staticTexts["tidslinje-year-2026"].waitForExistence(timeout: 5))
    }

    func testDirectoryShowsVisitCounts() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "kontakter"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kontakter-row-c_vc"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["kontakter-add"].exists)
    }
}

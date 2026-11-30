import XCTest

/// One screen test for Vaccin: finds things by identifier. Launch: -uiTesting -sample -open vaccin.
final class VaccinUITests: XCTestCase {
    func testTheVaccinScreenShowsTheSentenceTheCardAndTheForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "vaccin"]
        app.launch()
        XCTAssertTrue(app.staticTexts["vaccin-summary"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["vaccin-card"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["vaccin-protection"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["vaccin-travel"].exists)
        app.buttons["vaccin-add"].tap()
        XCTAssertTrue(app.textFields["dose-product"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["dose-cancel"].exists)
        XCTAssertFalse(app.buttons["dose-save"].isEnabled, "no day and no disease yet")
        app.buttons["dose-cancel"].tap()
        app.buttons["vaccin-show-card"].tap()
        XCTAssertTrue(app.staticTexts["Personlig kopia — inte ett officiellt intyg"].waitForExistence(timeout: 5))
    }
}

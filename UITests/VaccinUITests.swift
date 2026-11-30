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

    /// "Fyll i flera": tick a whole group, write the product once, Spara. Launch adds -vaccinTodo (doses without a product).
    func testSeveralDosesGetOneProductAtOnce() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "vaccin", "-vaccinTodo", "-person:both"]
        app.launch()
        let many = app.buttons["vaccin-fill-many"]
        XCTAssertTrue(many.waitForExistence(timeout: 10))
        many.tap()
        XCTAssertTrue(app.buttons["bulk-cancel"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["bulk-save"].isEnabled, "nothing ticked, no product yet")
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'bulk-all-'")).firstMatch.tap()
        let product = app.textFields["bulk-product"]
        for _ in 0..<6 where !product.isHittable { app.swipeUp() }
        product.tap(); product.typeText("Shingrix")
        XCTAssertTrue(app.buttons["bulk-save"].isEnabled)
        app.buttons["bulk-save"].tap()
        XCTAssertTrue(app.buttons["bulk-cancel"].waitForNonExistence(timeout: 5), "the page closed after Spara")
    }
}

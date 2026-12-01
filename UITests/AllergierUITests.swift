import XCTest

/// One screen test for Allergier: the page and the "Ny överkänslighet" sheet. Launch: -uiTesting -sample -open allergier.
/// (Written, not run by the lane.)
final class AllergierUITests: XCTestCase {
    func testTheAllergierPageOpensTheNewEntrySheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "allergier"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["allergier-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["allergier-add"].exists, "the main button")
        XCTAssertTrue(app.buttons["allergier-card"].exists, "the card button")

        app.buttons["allergier-add"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["allergi-form-substance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["allergi-form-save"].exists)
        app.buttons["allergi-form-cancel"].tap()
        XCTAssertTrue(app.buttons["allergier-add"].waitForExistence(timeout: 5), "the sheet is closed")
    }

    /// The part's core path for real: a new entry is typed and saved and stands on the page; "Klart, jag har fört över" stamps the day.
    func testANewEntryIsSavedAndMedicalIDIsStamped() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "allergier"]
        app.launch()
        XCTAssertTrue(app.buttons["allergier-add"].waitForExistence(timeout: 10))
        app.buttons["allergier-add"].tap()
        let field = app.textFields["allergi-form-substance"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap(); field.typeText("Latexhandskar")
        app.buttons["allergi-form-save"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Latexhandskar'")).firstMatch.waitForExistence(timeout: 5), "the new entry stands on the page")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Inte förd över än'")).firstMatch.exists)

        sleep(2)   // the form's sheet must be fully gone before the next one can open
        let guide = app.buttons["allergier-medicalid"]
        XCTAssertTrue(guide.waitForExistence(timeout: 5)); XCTAssertTrue(guide.isHittable, "the Medicinskt ID button can be tapped")
        guide.tap()
        XCTAssertTrue(app.buttons["medicalid-done"].waitForExistence(timeout: 5))
        app.buttons["medicalid-done"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Förd över 20'")).firstMatch.waitForExistence(timeout: 5), "the day is stamped")
    }
}

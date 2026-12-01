import XCTest

/// One screen test for Kroppsvård: the page, a picked zone, and the "Ny behandling" sheet. Launch: -uiTesting -sample -open kroppsvard -zone:landrygg.
/// (Written, not run by the lane.)
final class KroppsvardUITests: XCTestCase {
    func testTheKroppsvardPageOpensTheNewTreatmentSheet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "kroppsvard", "-zone:landrygg"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["kroppsvard-screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["kroppsvard-add"].exists, "the main button")
        XCTAssertTrue(app.descendants(matching: .any)["kroppsvard-zone-title"].exists, "the zone Ländrygg is picked")

        app.buttons["kroppsvard-add"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["kroppsvard-form-kind"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["kroppsvard-form-save"].exists)
        app.buttons["kroppsvard-form-cancel"].tap()
        XCTAssertTrue(app.buttons["kroppsvard-add"].waitForExistence(timeout: 5), "the sheet is closed")
    }

    /// 0.7.2: "Visa för behandlaren" opens its screen (pain line + last five treatments) and Klar closes it.
    func testTheTherapistScreenOpensAndCloses() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "kroppsvard"]
        app.launch()
        let open = app.buttons["kroppsvard-therapist-open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        XCTAssertTrue(app.descendants(matching: .any)["kroppsvard-therapist-chart"].waitForExistence(timeout: 5))
        app.buttons["kroppsvard-therapist-done"].tap()
        XCTAssertTrue(open.waitForExistence(timeout: 5), "the screen is closed")
    }
}

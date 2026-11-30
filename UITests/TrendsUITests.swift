import XCTest

/// The screen test of "Kondition och kropp" — written, not run by the enheter lane. It opens Livslängd (the part that holds the
/// entry) and expects its button with the identifier "trends-open" (the lead wires it); then it looks at the five cards and one detail.
final class TrendsUITests: XCTestCase {
    func testFiveCardsADetailAndTheForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "livslangd"]
        app.launch()
        let open = app.buttons["trends-open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        for card in ["restingPulse", "vo2max", "hrv", "weight", "bloodPressure"] {
            XCTAssertTrue(app.otherElements["trend-card-\(card)"].waitForExistence(timeout: 5), "card \(card)")
        }
        XCTAssertTrue(app.staticTexts["trend-summary-restingPulse"].exists)
        XCTAssertTrue(app.staticTexts["trend-summary-restingPulse"].label.contains("år sedan"))
        app.buttons.matching(identifier: "trend-row-weight-p_sample_erik").firstMatch.tap()
        XCTAssertTrue(app.staticTexts["trend-detail-summary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["trend-chart-weight"].exists)
        XCTAssertTrue(app.otherElements["trend-sources"].exists)
        app.buttons["trend-detail-add"].tap()
        XCTAssertTrue(app.buttons["measure-save"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["measure-save"].isEnabled, "nothing typed yet")
        app.textFields["measure-weight"].tap()
        app.textFields["measure-weight"].typeText("78,0")
        XCTAssertTrue(app.buttons["measure-save"].isEnabled)
        app.buttons["measure-cancel"].tap()
    }
}

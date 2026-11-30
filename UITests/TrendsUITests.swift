import XCTest

/// The screen test of "Kondition och kropp" — written, not run by the enheter lane. It opens Livslängd (the part that holds the
/// entry) and expects its button with the identifier "trends-open" (the lead wires it); then it looks at the five cards and one detail.
final class TrendsUITests: XCTestCase {
    func testFiveCardsADetailAndTheForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "livslangd"]
        app.launch()
        // The Kondition och kropp card on Livslängd opens the five cards.
        let open = app.buttons["livslangd-card-kondition"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        for card in ["restingPulse", "vo2max", "hrv", "weight", "bloodPressure"] {
            XCTAssertTrue(app.descendants(matching: .any)["trend-card-\(card)"].firstMatch.waitForExistence(timeout: 5), "card \(card)")
        }
        XCTAssertTrue(app.descendants(matching: .any)["trend-summary-restingPulse"].firstMatch.exists)
        // The row's own identifier is replaced by its children's, so the weight card's sentence is what is tapped.
        app.descendants(matching: .any)["trend-summary-weight"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["trend-detail-summary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["trend-chart-weight"].firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["trend-sources"].firstMatch.exists)
        app.descendants(matching: .any)["trend-detail-add"].firstMatch.tap()
        XCTAssertTrue(app.buttons["measure-save"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["measure-save"].isEnabled, "nothing typed yet")
        app.textFields["measure-weight"].tap()
        app.textFields["measure-weight"].typeText("78,0")
        XCTAssertTrue(app.buttons["measure-save"].isEnabled)
        app.buttons["measure-cancel"].tap()
    }
}

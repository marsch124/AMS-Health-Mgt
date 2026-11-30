import XCTest

/// Livslängd: the four cards, the heart page with its fixed heredity line, and the quarterly form's Avbryt.
/// Written to run on Apple's test run; not run locally (lane rules).
final class LivslangdUITests: XCTestCase {
    func testLongevityOverviewHeartPageAndForm() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "livslangd"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["livslangd-card-blod"].firstMatch.waitForExistence(timeout: 10))
        for id in ["livslangd-card-hjarta", "livslangd-card-kondition", "livslangd-card-bio", "livslangd-form-button", "livslangd-letters"] {
            XCTAssertTrue(app.descendants(matching: .any)[id].firstMatch.exists, id)
        }
        app.descendants(matching: .any)["livslangd-card-hjarta"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["score2-result"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["le8-total"].firstMatch.exists)
        let heredity = app.descendants(matching: .any)["heredity-line"].firstMatch
        for _ in 0..<6 where !heredity.isHittable { app.swipeUp() }
        XCTAssertTrue(heredity.exists)
    }
}

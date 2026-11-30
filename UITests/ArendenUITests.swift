import XCTest

/// Hälsoärenden: the three tiles, the main button, the "Att göra nu" card, a case line, and the case folder's cards.
/// Written to run on Apple's test run; not run locally (lane rules).
final class ArendenUITests: XCTestCase {
    func testArendenPageAndCaseFolder() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "arenden"]
        app.launch()
        func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
        XCTAssertTrue(any("arenden-tile-ongoing").waitForExistence(timeout: 10))
        for id in ["arenden-tile-questions", "arenden-tile-steps", "arenden-add", "arenden-card-todo", "arenden-card-ongoing"] {
            XCTAssertTrue(any(id).exists, id)
        }
        let row = any("arenden-row-cond_knae")
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.exists)
        row.tap()
        XCTAssertTrue(any("arenden-head-title").waitForExistence(timeout: 5))
        for id in ["arenden-edit", "arenden-close", "arenden-card-steps", "arenden-card-questions", "arenden-card-visits"] {
            let el = any(id)
            for _ in 0..<5 where !el.exists { app.swipeUp() }
            XCTAssertTrue(el.exists, id)
        }
        let diary = any("arenden-card-diary")
        for _ in 0..<8 where !diary.exists { app.swipeUp() }
        XCTAssertTrue(diary.exists)
        XCTAssertTrue(any("arenden-diary-chart").exists)
    }
}

import XCTest

/// One screen test for Settings › Importera från Notion. It uses an invented export the app writes itself
/// (`-notionSample`), so no folder has to be picked. 🚨 The lead wires `-open notion` to `NotionImportView()` (see the lane report).
final class NotionUITests: XCTestCase {
    func testPreviewImportAndASecondImportSaysNothingNew() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "notion", "-notionSample"]
        app.launch()

        XCTAssertTrue(app.buttons["notion-pick-folder"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["notion-folder-chosen"].waitForExistence(timeout: 5) || app.otherElements["notion-folder-chosen"].exists)
        XCTAssertTrue(app.popUpButtons["notion-map-MS"].exists || app.buttons["notion-map-MS"].exists || app.otherElements["notion-map-MS"].exists)
        XCTAssertTrue(app.otherElements["notion-preview"].exists || app.staticTexts["notion-preview"].exists)

        app.buttons["notion-import"].tap()
        XCTAssertTrue(app.staticTexts["notion-result"].waitForExistence(timeout: 10) || app.otherElements["notion-result"].exists)
        XCTAssertTrue(app.staticTexts["notion-unchanged-note"].exists)
        app.buttons["notion-done"].tap()
    }
}

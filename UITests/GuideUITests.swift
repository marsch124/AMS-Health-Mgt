import XCTest

/// One screen test for "Så fungerar det" and "Nyheter": opened from Settings by identifier. Written, not run here (the lead runs it).
final class GuideUITests: XCTestCase {
    func testGuideAndWhatsNewOpenFromSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample"]
        app.launch()
        let gear = app.buttons["settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10))
        gear.tap()

        // The guide row is at the bottom of Settings ("Om").
        let guideRow = app.descendants(matching: .any)["settings-guide"]
        for _ in 0..<8 where !guideRow.exists { app.swipeUp() }
        XCTAssertTrue(guideRow.waitForExistence(timeout: 3))
        guideRow.tap()

        XCTAssertTrue(app.descendants(matching: .any)["guide-view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["guide-part-forsta"].waitForExistence(timeout: 3))
        // The two parts that are only words, and the last part with the list of signs.
        let signs = app.descendants(matching: .any)["guide-signs"]
        for _ in 0..<20 where !signs.exists { app.swipeUp() }
        XCTAssertTrue(signs.exists)
        XCTAssertTrue(app.descendants(matching: .any)["guide-part-inte"].exists || { app.swipeUp(); return app.descendants(matching: .any)["guide-part-inte"].exists }())

        // Back to Settings, then Nyheter.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let whatsNew = app.descendants(matching: .any)["settings-whatsnew"]
        XCTAssertTrue(whatsNew.waitForExistence(timeout: 3))
        whatsNew.tap()
        XCTAssertTrue(app.descendants(matching: .any)["whatsnew-view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["whatsnew-0.1"].exists)
    }
}

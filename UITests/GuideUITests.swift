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
        for _ in 0..<25 where !guideRow.exists { app.swipeUp() }
        XCTAssertTrue(guideRow.waitForExistence(timeout: 3))
        guideRow.tap()

        XCTAssertTrue(app.descendants(matching: .any)["guide-view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["guide-part-forsta"].waitForExistence(timeout: 3))
        // The two parts that are only words, and the last part with the list of signs.
        let signs = app.descendants(matching: .any)["guide-signs"]
        // The guide now holds 13 tall pictures, so the list of signs at the end is a long way down.
        for _ in 0..<60 where !signs.exists { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(signs.exists)
        let inte = app.descendants(matching: .any)["guide-part-inte"]
        for _ in 0..<10 where !inte.exists { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(inte.exists)

        // Back to Settings, then Nyheter.
        app.goBack()
        XCTAssertTrue(app.descendants(matching: .any)["guide-view"].firstMatch.waitForNonExistence(timeout: 5), "back in Settings")
        let whatsNew = app.descendants(matching: .any)["settings-whatsnew"].exists ? app.descendants(matching: .any)["settings-whatsnew"] : app.buttons["Nyheter"]
        for _ in 0..<25 where !whatsNew.exists { app.swipeUp() }
        XCTAssertTrue(whatsNew.waitForExistence(timeout: 3))
        whatsNew.tap()
        XCTAssertTrue(app.descendants(matching: .any)["whatsnew-view"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["whatsnew-0.3"].exists)
    }
}

import XCTest

/// 1.6.4: a long list opens with its search, finds while typing, and the row shows what was picked.
final class SearchListsUITests: XCTestCase {
    func testThePlaceOfPainIsFoundBySearching() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:kroppsvard", "-show:kroppPain"]
        app.launch()
        let place = app.buttons["kroppsvard-pain-zone"]
        XCTAssertTrue(place.waitForExistence(timeout: 15))
        place.tap()
        let search = app.textFields["kroppsvard-pain-zone-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        picture("list")
        search.typeText("kna")
        let hit = app.buttons["kroppsvard-pain-zone-row-Knä, vänster"]
        XCTAssertTrue(hit.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["kroppsvard-pain-zone-row-Huvud"].exists)
        picture("typed")
        hit.tap()
        XCTAssertTrue(search.waitForNonExistence(timeout: 5), "one pick closes the list")
        XCTAssertTrue(place.label.contains("Knä, vänster"), place.label)
        XCTAssertTrue(app.buttons["kroppsvard-pain-save"].isEnabled)
        picture("row")
    }

    /// Koppla ett besök: the visits stand there at once; tick, untick, search, Spara.
    func testVisitsAreLinkedFromTheSheetItself() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:arenden", "-show:arendeLink"]
        app.launch()
        let search = app.textFields["arenden-link-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'arenden-link-row-'"))
        XCTAssertGreaterThan(rows.count, 3, "the visits stand there without another tap")
        XCTAssertFalse(app.buttons["visa-save"].isEnabled, "nothing ticked yet")
        rows.element(boundBy: 0).tap(); rows.element(boundBy: 1).tap()
        XCTAssertTrue(rows.element(boundBy: 1).isSelected)
        rows.element(boundBy: 1).tap()
        XCTAssertFalse(rows.element(boundBy: 1).isSelected)
        picture("visits")
        search.tap(); search.typeText("massage")
        XCTAssertTrue(rows.firstMatch.label.contains("Massage"), rows.firstMatch.label)
        rows.firstMatch.tap()
        picture("linked")
        XCTAssertTrue(app.buttons["visa-save"].isEnabled)
        app.buttons["visa-save"].tap()
        XCTAssertTrue(search.waitForNonExistence(timeout: 5), "saved and closed")
    }

    private func picture(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
}

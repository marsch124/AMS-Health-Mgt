import XCTest

/// One screen test for Läkemedel: finds things by identifier. Launch: -uiTesting -sample -open lakemedel. (Written, not run by the lane.)
final class LakemedelUITests: XCTestCase {
    func testTheLakemedelPageShowsTilesTheDayAndAMedicine() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "lakemedel"]
        app.launch()
        XCTAssertTrue(app.staticTexts["lakemedel-tile-inuse"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["lakemedel-tile-left"].exists)
        XCTAssertTrue(app.staticTexts["lakemedel-tile-rx"].exists)
        XCTAssertTrue(app.buttons["lakemedel-add"].exists, "the main button")
        XCTAssertTrue(app.descendants(matching: .any)["lakemedel-today"].exists, "the Idag card")

        // Press "Tagit" on the first open line: its tick shows (a mark with its word) and an "Ångra" appears.
        let taken = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'lakemedel-taken-'"))
        let before = taken.count
        XCTAssertGreaterThan(before, 0, "the sample has open moments today")
        let undoBefore = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'lakemedel-undo-'")).count
        taken.firstMatch.tap()
        XCTAssertEqual(taken.count, before - 1, "the line now shows its mark instead of the three buttons")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'lakemedel-undo-'")).count, undoBefore + 1)
        XCTAssertTrue(app.descendants(matching: .any)["mark-done"].exists)

        // Open a medicine.
        let row = app.buttons["lakemedel-row-med_rx1"]
        for _ in 0..<6 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.staticTexts["lakemedel-detail-name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["lakemedel-edit"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["lakemedel-fass"].exists)
    }
}

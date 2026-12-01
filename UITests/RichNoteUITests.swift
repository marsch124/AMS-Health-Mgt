import XCTest

/// 0.8.1 rich notes, typed for real: a diary note with two lines, a bold word, a bullet and an action line; Return never
/// saves; Spara does, and the Dagbok card shows the note with its "Lägg i PARAGON" button.
final class RichNoteUITests: XCTestCase {
    func testTypingARichDiaryNote() {
        // Day and night: the same typing in both looks, with a picture of the sheet and of the Dagbok card each time.
        for look in ["light", "dark"] { typeANote(look: look) }
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    private func typeANote(look: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open", "sinne", "-look:\(look)"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["sinne-screen"].waitForExistence(timeout: 15))
        app.buttons["sinne-add-diary"].tap()

        let box = app.textViews["sinne-note-text"]
        XCTAssertTrue(box.waitForExistence(timeout: 5), "the note box")
        for b in ["bold", "italic", "underline", "strike", "heading", "bullet", "action"] {
            XCTAssertTrue(app.buttons["sinne-note-text-\(b)"].exists, "format button \(b)")
        }
        XCTAssertTrue(app.staticTexts["sinne-note-text-keys"].exists, "the grey key line")
        box.tap()
        box.typeText("Första raden\nAndra raden med ")
        XCTAssertTrue(app.textViews["sinne-note-text"].exists, "Return made a new line and did not save")
        app.buttons["sinne-note-text-bold"].tap()
        box.typeText("fet")
        app.buttons["sinne-note-text-bold"].tap()
        box.typeText(" text\n")
        app.buttons["sinne-note-text-bullet"].tap()
        box.typeText("mjölk\nbröd\n\n")
        app.buttons["sinne-note-text-action"].tap()
        box.typeText("Ring vårdcentralen")
        let typed = (box.value as? String) ?? ""
        shot("diary-sheet-\(look)")
        XCTAssertTrue(typed.contains("• mjölk\n• bröd\n"), "Return continued the list: \(typed.debugDescription)")
        XCTAssertTrue(typed.contains("\n☐ Ring vårdcentralen"), "the action line: \(typed.debugDescription)")
        XCTAssertFalse(typed.contains("• \n"), "Return on an empty bullet ended the list: \(typed.debugDescription)")

        app.buttons["sinne-note-save"].tap()
        XCTAssertTrue(box.waitForNonExistence(timeout: 5), "Spara closed the sheet")
        XCTAssertTrue(app.buttons["sinne-add-diary"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Första raden"].waitForExistence(timeout: 5), "the Dagbok card shows the note")
        XCTAssertTrue(app.staticTexts["Andra raden med fet text"].exists, "the bold word is part of its line")
        XCTAssertTrue(app.staticTexts["mjölk"].exists && app.staticTexts["bröd"].exists, "the bullets")
        XCTAssertTrue(app.staticTexts["Ring vårdcentralen"].exists, "the action line")
        XCTAssertTrue(app.buttons["richnote-paragon-4"].exists, "the action has its Lägg i PARAGON button")
        if !app.buttons["richnote-paragon-4"].isHittable { app.swipeUp() }
        shot("diary-card-\(look)")
        app.terminate()
    }
}

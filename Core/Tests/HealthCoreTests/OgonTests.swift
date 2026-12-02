import XCTest
@testable import HealthCore

final class OgonTests: XCTestCase {
    func testPrescriptionWords() {
        XCTAssertEqual(EyeRules.dioptre(-1.75), "−1,75")
        XCTAssertEqual(EyeRules.dioptre(0.5), "+0,50")
        XCTAssertNil(EyeRules.dioptre(EyeTest.missing))
        XCTAssertEqual(EyeRules.prescription(sphere: -1.75, cyl: -0.5, axis: 90), "−1,75 (cyl −0,50 × 90°)")
        XCTAssertEqual(EyeRules.prescription(sphere: EyeTest.missing, cyl: 0, axis: -1), "ej mätt")
    }
    func testChangeSinceFirstAndNextCheck() {
        let d = Sample.make()
        let c = EyeRules.sinceFirst(d, person: Sample.erik)
        XCTAssertEqual(c.count, 2)
        XCTAssertTrue(c[0].contains("mer minus"))
        XCTAssertEqual(EyeRules.tests(d, person: Sample.erik, own: true).count, 1)
        XCTAssertNotNil(EyeRules.nextCheckNote(d, person: Sample.erik, today: Day.today))
    }
    func testRecordsSurviveRoundTrip() throws {
        let d = Sample.make()
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.eyeTests.count, d.eyeTests.count)
        XCTAssertEqual(back.glasses.first?.care.count, 1)
        XCTAssertEqual(back.screenNotes.count, 2)
        XCTAssertEqual(AppData.currentFormat, 13)
    }
    func testQuietNotesAndSummaries() {
        let g = Glasses(replaceBy: "2026-12-20")
        XCTAssertEqual(EyeRules.replaceNote(g, today: "2026-12-02"), "Ses över om 18 dagar")
        XCTAssertNil(EyeRules.replaceNote(Glasses(replaceBy: "2028-01-01"), today: "2026-12-02"))
        let d = Sample.make()
        XCTAssertTrue(EyeRules.screenSummary(d, person: Sample.erik, today: Day.today).contains("1 utan pauser"))
    }
    func testSightCheckAndDoctorPage() {
        XCTAssertEqual(SightCheck.letterHeightMM(visus: 1.0, distanceCM: 40), 2 * 400 * tan(2.5 / 60 * .pi / 180), accuracy: 0.0001)
        XCTAssertGreaterThan(SightCheck.letterHeightMM(visus: 0.1, distanceCM: 40), SightCheck.letterHeightMM(visus: 1.0, distanceCM: 40) * 9)
        XCTAssertEqual(SightCheck.test(person: "p", day: "2026-12-02", left: 0.5, right: nil).visusRight, -1)
        let p = EyeRules.doctorPage(Sample.make(), person: Sample.erik, today: Day.today)
        XCTAssertFalse(p.isEmpty); XCTAssertEqual(p.latestRows.count, 3); XCTAssertEqual(p.glasses.count, 2)
    }
}

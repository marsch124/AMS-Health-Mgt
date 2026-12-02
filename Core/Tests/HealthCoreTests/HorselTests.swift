import XCTest
@testable import HealthCore

final class HorselTests: XCTestCase {
    func testAverageUsesFourFrequenciesAndNeedsThree() {
        XCTAssertEqual(HearingRules.average([10, 20, 30, 40, 50, 60]), 35)   // 20,30,40,50 → 35
        let m = HearingTest.missing
        XCTAssertEqual(HearingRules.average([m, 20, 30, 40, m, m]), 30)
        XCTAssertNil(HearingRules.average([m, 20, 30, m, m, m]))
        XCTAssertEqual(HearingRules.earWord([10, 10, 10, 10, 10, 10]), "normal hörsel")
        XCTAssertEqual(HearingRules.earWord([10, 40, 40, 40, 40, 10]), "måttlig nedsättning")
    }
    func testChangeAndFirstTest() {
        var d = AppData(); d = Sample.make()
        let c = HearingRules.sinceFirst(d, person: Sample.erik)
        XCTAssertEqual(c.count, 2)
        XCTAssertTrue(c[0].contains("sämre"))
        XCTAssertEqual(HearingRules.tests(d, person: Sample.erik, own: true).count, 1)
    }
    func testRecordsSurviveRoundTripAndMerge() throws {
        let d = Sample.make()
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.hearingTests.count, d.hearingTests.count)
        XCTAssertEqual(back.hearingAids.first?.care.count, 3)
        XCTAssertEqual(back.noiseNotes.count, 2)
        XCTAssertTrue(AppData.currentFormat >= 12)
    }
    func testWarrantyNoteIsAQuietNote() {
        let a = HearingAid(warrantyTo: "2026-12-20")
        XCTAssertEqual(HearingRules.warrantyNote(a, today: "2026-12-02"), "Garantin går ut om 18 dagar")
        XCTAssertNil(HearingRules.warrantyNote(HearingAid(warrantyTo: "2028-01-01"), today: "2026-12-02"))
    }
    func testToneCheckAndDoctorPage() {
        XCTAssertEqual(ToneCheck.thresholds(quietestHeard: [10, nil, 0]).count, 6)
        XCTAssertEqual(ToneCheck.thresholds(quietestHeard: [nil])[0], ToneCheck.notHeard)
        let d = Sample.make()
        let p = HearingRules.doctorPage(d, person: Sample.erik, today: Day.today)
        XCTAssertFalse(p.isEmpty); XCTAssertEqual(p.latestRows.count, 3); XCTAssertEqual(p.aids.count, 1)
    }
}

import XCTest
@testable import HealthCore

final class SomnTests: XCTestCase {
    let today = "2026-12-02"
    var data: AppData { var d = AppData(); d.people = Sample.make().people; Sample.addSomn(to: &d, today: today); return d }

    func testDurationWordsAndGoalBar() {
        XCTAssertEqual(SleepRules.duration(380), "6 tim 20 min"); XCTAssertEqual(SleepRules.duration(420), "7 tim"); XCTAssertEqual(SleepRules.duration(45), "45 min")
        let n = SleepNight(day: today, minutes: 380)
        XCTAssertEqual(SleepRules.goalLine(n, goal: 420), "6 tim 20 min av 7 tim")
        XCTAssertEqual(SleepRules.goalFraction(SleepNight(day: today, minutes: 600), goal: 420), 1)
        XCTAssertEqual(SleepRules.goalMinutes(data, person: Sample.maria), SleepRules.defaultGoalMinutes)
    }
    func testSummaryAndWeekNoteArePlain() {
        let ns = Sample.nights(today: today)
        let s = SleepRules.summary(SleepRules.nights(ns, from: "2026-11-01", to: today))
        XCTAssertTrue(s[0].hasPrefix("Sömn i snitt")); XCTAssertTrue(s.contains { $0.contains("syresättning") })
        let note = SleepRules.weekNote(ns, today: today)
        XCTAssertNotNil(note); XCTAssertTrue(note!.contains("kortast")); XCTAssertNil(SleepRules.weekNote(Array(ns.prefix(2)), today: today))
        XCTAssertFalse(note!.lowercased().contains("bör"))
    }
    func testListsPerPersonAndDoctorPage() {
        let d = data
        XCTAssertEqual(SleepRules.problems(d, person: Sample.erik).count, 1); XCTAssertEqual(SleepRules.problems(d, person: Sample.maria).count, 1)
        let page = SleepRules.doctorPage(d, person: Sample.erik, nights: Sample.nights(today: today), today: today)
        XCTAssertEqual(page.nights, 8); XCTAssertEqual(page.snoring.count, 2); XCTAssertEqual(page.aids.count, 2)
        XCTAssertTrue(page.problems[0].contains("Provat: Melatonin"))
    }
    func testDataSurvivesSaveAndLoad() throws {
        let d = data
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.sleepProblems.count, 2); XCTAssertEqual(back.snoreNotes.count, 2); XCTAssertEqual(back.sleepAids.count, 2)
        XCTAssertEqual(back.person(Sample.erik)?.sleepGoalMinutes, 420)
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 11)
    }
}

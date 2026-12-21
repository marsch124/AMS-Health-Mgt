import XCTest
@testable import HealthCore

final class WalkGlanceTests: XCTestCase {
    let today = "2026-11-30"
    func at(_ time: String) -> Date { LakemedelRules.moment(day: today, time: time)! }

    func testTheBoardFileCountsDosesAndNeverNamesAnything() {
        let a = Medicine(id: "a", meta: Meta(personID: Sample.erik), name: "Exempeltablett", inUse: true, slots: ["08:00", "20:00"])
        let b = Medicine(id: "b", meta: Meta(personID: Sample.maria), name: "Testspray", inUse: true, slots: ["Efter frukost"])
        var d = AppData()
        d.people = [Person(id: Sample.erik, name: "Erik Testsson", order: 0), Person(id: Sample.maria, name: "Maria Testsson", order: 1)]
        d.medicines = [a, b]
        let f1 = WalkGlanceFile.make(d, today: today, now: at("09:30"))
        XCTAssertEqual(f1.figure, "0 of 3")
        XCTAssertEqual(f1.dots, [3, 0])
        XCTAssertTrue(f1.needsYou, "08:00 has come and is not ticked")
        XCTAssertFalse(f1.doneToday)
        XCTAssertEqual(f1.line, "1 overdue")
        d.intakes = [LakemedelRules.makeIntake(medicine: a, slot: "08:00", day: today, status: "tagit"),
                     LakemedelRules.makeIntake(medicine: b, slot: "Efter frukost", day: today, status: "hoppat")]
        let f2 = WalkGlanceFile.make(d, today: today, now: at("09:30"))
        XCTAssertEqual(f2.figure, "1 of 3")
        XCTAssertFalse(f2.needsYou, "the 20:00 dose has not come")
        XCTAssertEqual(f2.line, "Next 20:00")
        XCTAssertEqual(f2.needsYouFrom, ISO8601DateFormatter().string(from: at("20:00")))
        XCTAssertEqual(f1.needsYouFrom, f2.needsYouFrom, "the next timed dose still ahead is 20:00")
        XCTAssertTrue(f2.details.contains("Skipped today: 1"))
        let text = String(data: try! JSONEncoder().encode(f2), encoding: .utf8)!
        XCTAssertFalse(text.contains("Exempeltablett") || text.contains("Testspray") || text.contains("Testsson"))
        XCTAssertEqual(WalkGlanceFile.make(AppData(), today: today).figure, "Nothing due")
    }
}

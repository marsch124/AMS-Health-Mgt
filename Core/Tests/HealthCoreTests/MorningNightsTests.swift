import XCTest
@testable import HealthCore

// INVENTED nights only.
final class MorningNightsTests: XCTestCase {
    let utc = TimeZone(identifier: "UTC")!
    func data(_ s: String) -> Data { Data(s.utf8) }

    func testFullMissingFieldsNewerAndBadFile() {
        let full = MorningNights.parse(data("""
        {"version":1,"written":"2026-12-02T07:00:00Z","nights":[
         {"day":"2026-12-01","bed":"2026-11-30T22:10:00Z","wake":"2026-12-01T06:40:00Z","quality":4,"minutesToSleep":20,"wakings":1,"noDream":false,"dreams":[{"text":"Ett hus vid vatten"}]},
         {"day":"2026-12-02","bed":null,"wake":null,"quality":0,"minutesToSleep":-1,"wakings":-1,"noDream":true,"dreams":[]}]}
        """), zone: utc)
        XCTAssertFalse(full.newerFormat)
        XCTAssertEqual(full.nights.map(\.day), ["2026-12-02", "2026-12-01"])
        let a = full.nights[1]
        XCTAssertEqual(MorningNights.timesLine(a), "Till sängs 22:10 · Vaknade 06:40")
        XCTAssertEqual(MorningNights.feel(a.quality), "Bra")
        XCTAssertEqual(MorningNights.detailLine(a), "Somnade på 20 min · vaknade 1 gång")
        XCTAssertEqual(a.dreams, ["Ett hus vid vatten"])
        let b = full.nights[0]
        XCTAssertEqual(b.quality, 0); XCTAssertNil(b.minutesToSleep); XCTAssertNil(b.wakings); XCTAssertTrue(b.noDream)
        XCTAssertEqual(MorningNights.timesLine(b), ""); XCTAssertEqual(MorningNights.feel(b.quality), "")
        // The doctor page carries a count only.
        XCTAssertEqual(MorningNights.doctorLine(full.nights, today: "2026-12-02"), "Drömmar i appen: 1 av 30 nätter")
        XCTAssertEqual(MorningNights.doctorLine([], today: "2026-12-02"), "")

        // Missing fields and junk: a night needs only a valid day; no version = format 1.
        let thin = MorningNights.parse(data(#"{"nights":[{"day":"2026-11-30"},{"day":"nope"},{"quality":3},{"day":"2026-11-29","quality":9,"dreams":["Ord"," "]}]}"#), zone: utc)
        XCTAssertEqual(thin.nights.map(\.day), ["2026-11-30", "2026-11-29"])
        XCTAssertEqual(thin.nights[1].quality, 0); XCTAssertEqual(thin.nights[1].dreams, ["Ord"])

        // Newer version: nothing shown, the calm line is for the page.
        let newer = MorningNights.parse(data(#"{"version":2,"nights":[{"day":"2026-12-01"}]}"#), zone: utc)
        XCTAssertTrue(newer.newerFormat); XCTAssertTrue(newer.nights.isEmpty)

        // Bad file: empty, no crash.
        XCTAssertEqual(MorningNights.parse(data("not json"), zone: utc), MorningNightsFile())
        XCTAssertEqual(MorningNights.parse(data("[]"), zone: utc), MorningNightsFile())

        // Choose: newest 14, none after today.
        let many = (1...20).map { MorningNight(day: String(format: "2026-11-%02d", $0)) } + [MorningNight(day: "2026-12-09")]
        let c = MorningNights.choose(many, today: "2026-11-30")
        XCTAssertEqual(c.count, 14); XCTAssertEqual(c.first?.day, "2026-11-20"); XCTAssertEqual(c.last?.day, "2026-11-07")
    }
}

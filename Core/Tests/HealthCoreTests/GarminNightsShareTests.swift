import XCTest
@testable import HealthCore

// INVENTED nights only.
final class GarminNightsShareTests: XCTestCase {
    func night(_ day: String, _ min: Int = 420) -> SleepNight {
        SleepNight(day: day, minutes: min, deep: 55, light: 137, rem: 46, awake: 41, bed: "01:21", wake: "06:00", hrv: 50.4, resting: nil, stress: 30)
    }
    func parse(_ d: Data) -> [String: Any] { (try! JSONSerialization.jsonObject(with: d)) as! [String: Any] }

    func testRoundTripNewestFirstLast30AndOnlyStageFigures() throws {
        let days = (1...40).map { String(format: "2026-11-%02d", min($0, 30)) } + ["2026-12-01", "2026-12-02"]
        let all = Array(Set(days)).map { night($0) }
        let data = try XCTUnwrap(GarminNightsShare.encode(all, written: Date(timeIntervalSince1970: 0)))
        let root = parse(data)
        XCTAssertEqual(root["version"] as? Int, 1)
        XCTAssertEqual(root["written"] as? String, "1970-01-01T00:00:00Z")
        let rows = try XCTUnwrap(root["nights"] as? [[String: Any]])
        XCTAssertEqual(rows.count, 30)
        XCTAssertEqual(rows.first?["day"] as? String, "2026-12-02")
        let first = rows[0]
        XCTAssertEqual(Set(first.keys), ["day", "minutes", "deep", "light", "rem", "awake", "bed", "wake", "hrv", "resting"])
        XCTAssertEqual(first["hrv"] as? Int, 50); XCTAssertTrue(first["resting"] is NSNull)
        XCTAssertEqual(first["bed"] as? String, "01:21")
        let thin = try XCTUnwrap(GarminNightsShare.encode([SleepNight(day: "2026-12-02", minutes: 300)]))
        let r = try XCTUnwrap((parse(thin)["nights"] as? [[String: Any]])?.first)
        XCTAssertTrue(r["deep"] is NSNull); XCTAssertTrue(r["bed"] is NSNull)
    }

    func testEmptyNeverOverwritesAndHigherVersionIsKept() throws {
        let have = try XCTUnwrap(GarminNightsShare.encode([night("2026-12-02")]))
        XCTAssertNil(GarminNightsShare.payload(nights: [], existing: have))
        XCTAssertNil(GarminNightsShare.payload(nights: [], existing: nil))
        XCTAssertNotNil(GarminNightsShare.payload(nights: [night("2026-12-01")], existing: have))
        XCTAssertNotNil(GarminNightsShare.payload(nights: [night("2026-12-01")], existing: nil))
        XCTAssertNotNil(GarminNightsShare.payload(nights: [night("2026-12-01")], existing: Data("junk".utf8)))
        let newer = Data(#"{"version":2,"nights":[]}"#.utf8)
        XCTAssertNil(GarminNightsShare.payload(nights: [night("2026-12-01")], existing: newer))
    }

    func testIdagLineOnlyFromThreeShortNightsOfSeven() {
        let today = "2026-12-02"
        let short = ["2026-12-02", "2026-12-01", "2026-11-30"].map { night($0, 360) }
        XCTAssertEqual(SleepRules.idagLine(short, goal: 420, today: today), "Sömn: 3 av senaste 7 nätterna under 7 h")
        XCTAssertEqual(SleepRules.idagLine(short, goal: 450, today: today), "Sömn: 3 av senaste 7 nätterna under 7,5 h")
        XCTAssertNil(SleepRules.idagLine(Array(short.prefix(2)), goal: 420, today: today))
        // A short night older than 7 days does not count.
        XCTAssertNil(SleepRules.idagLine(Array(short.prefix(2)) + [night("2026-11-20", 300)], goal: 420, today: today))
        XCTAssertNil(SleepRules.idagLine(short.map { night($0.day, 480) }, goal: 420, today: today))
        XCTAssertNil(SleepRules.idagLine([], goal: 420, today: today))
    }

    func testIdagLineIsCountedFromTodayAndNeverStale() {
        let held = ["2026-12-02", "2026-12-01", "2026-11-30"].map { night($0, 360) }
        // Held since 2 Dec: on 3 Dec the newest night is one day old, still shown; the window moves with today.
        XCTAssertNotNil(SleepRules.idagLine(held, goal: 420, today: "2026-12-03"))
        // On 4 Dec the newest night is two days old: nothing instead of a stale count.
        XCTAssertNil(SleepRules.idagLine(held, goal: 420, today: "2026-12-04"))
        // Nights that fell out of the 7 days (counted from today) do not count.
        let old = ["2026-12-02", "2026-11-25", "2026-11-24"].map { night($0, 360) }
        XCTAssertNil(SleepRules.idagLine(old, goal: 420, today: "2026-12-03"))
    }
}

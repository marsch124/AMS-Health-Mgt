import XCTest
@testable import HealthCore

// INVENTED Garmin replies only.
final class SomnReadTests: XCTestCase {
    // 2026-12-01 22:50 → 2026-12-02 06:30 local, written as "local" milliseconds (wall clock as if UTC).
    static let start = 1_796_165_400_000.0, end = 1_796_193_000_000.0
    let sleep: [String: Any] = ["dailySleepDTO": [
        "calendarDate": "2026-12-02", "sleepTimeSeconds": 27_000, "deepSleepSeconds": 4_800, "lightSleepSeconds": 13_200, "remSleepSeconds": 6_000, "awakeSleepSeconds": 1_200,
        "sleepStartTimestampLocal": SomnReadTests.start, "sleepEndTimestampLocal": SomnReadTests.end,
        "averageSpO2Value": 94.4, "lowestSpO2Value": 88, "averageRespirationValue": 14.2, "avgOvernightHrv": 52, "restingHeartRate": 51, "bodyBatteryChange": 61,
        "sleepScores": ["overall": ["value": 80]]]]

    func testWrappedNightGivesAllFieldsAndNoScore() {
        let n = SeriesSleep.nights(sleep: [sleep], zone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(n.count, 1)
        let x = n[0]
        XCTAssertEqual(x.day, "2026-12-02"); XCTAssertEqual(x.minutes, 450)
        XCTAssertEqual([x.deep, x.light, x.rem, x.awake], [80, 220, 100, 20])
        XCTAssertEqual(x.bed, "22:50"); XCTAssertEqual(x.wake, "06:30")
        XCTAssertEqual(x.hrv, 52); XCTAssertEqual(x.resting, 51); XCTAssertEqual(x.batteryGain, 61)
        XCTAssertEqual(x.spo2, 94.4); XCTAssertEqual(x.spo2Low, 88); XCTAssertEqual(x.breaths, 14.2)
    }

    func testSummariesAndHrvFillWhatTheNightLacks() {
        let bare: [[String: Any]] = [["calendarDate": "2026-12-02", "sleepTimeSeconds": 21_600.0]]
        let summaries: [String: Any] = ["data": [["calendarDate": "2026-12-02", "heartRate": ["restingValue": 49], "stress": ["avgLevel": 23],
                                                  "bodyBattery": ["chargedValue": 55, "latestValue": 71]]]]
        let n = SeriesSleep.nights(sleep: bare, summaries: summaries, hrv: ["2026-12-02": 47])[0]
        XCTAssertEqual(n.minutes, 360); XCTAssertEqual(n.hrv, 47); XCTAssertEqual(n.resting, 49)
        XCTAssertEqual(n.stress, 23); XCTAssertEqual(n.batteryGain, 55); XCTAssertEqual(n.batteryMorning, 71)
        XCTAssertNil(n.deep); XCTAssertNil(n.spo2); XCTAssertEqual(n.bed, "")
    }

    func testForgivingAboutJunk() {
        let rows: [[String: Any]] = [
            ["calendarDate": "2026-12-01", "sleepTimeSeconds": 0],                         // no sleep → left out
            ["calendarDate": "not a day", "sleepTimeSeconds": 3_600],                      // no day → left out
            ["calendarDate": "2026-11-30", "sleepTimeSeconds": "25200", "lowestSpO2Value": "n/a"],   // numbers as text, junk → nil
            ["calendarDate": "2026-11-30", "sleepTimeSeconds": 900]]                       // a nap on the same day: the night stays
        let n = SeriesSleep.nights(sleep: ["dailySleepSummaries": rows])
        XCTAssertEqual(n.map(\.day), ["2026-11-30"]); XCTAssertEqual(n[0].minutes, 420); XCTAssertNil(n[0].spo2Low)
        XCTAssertTrue(SeriesSleep.nights(sleep: nil).isEmpty); XCTAssertTrue(SeriesSleep.nights(sleep: "oops").isEmpty)
        XCTAssertNil(SeriesSleep.summaryDays(["data": [["calendarDate": "2026-12-02", "stress": ["avgLevel": -1]]]])["2026-12-02"]?.stress)
    }

    func testNewestFirstAndFeedsTheRules() {
        let rows: [[String: Any]] = (1...4).map { ["calendarDate": "2026-11-0\($0)", "sleepTimeSeconds": 21_600 + $0 * 600] }
        let n = SeriesSleep.nights(sleep: rows)
        XCTAssertEqual(n.first?.day, "2026-11-04")
        XCTAssertNotNil(SleepRules.weekNote(n, today: "2026-11-04"))
    }
}

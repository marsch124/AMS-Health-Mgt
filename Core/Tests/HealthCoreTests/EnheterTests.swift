import XCTest
@testable import HealthCore

final class EnheterTests: XCTestCase {
    private func series(_ vals: [String: Double], _ source: String = "Garmin", _ kind: MeasureKind = .restingPulse, at: Double = 100) -> Series {
        Series(person: "p1", kind: kind, source: source, values: vals, at: Date(timeIntervalSince1970: at))
    }
    private func pts(_ v: [(String, Double)]) -> [TrendPoint] { v.map { TrendPoint(day: $0.0, value: $0.1) } }

    func testMergeKeepsTheUnionAndTheNewestWritePerDay() {
        let old = series(["2026-11-01": 50, "2026-11-02": 51], at: 100)
        let new = series(["2026-11-02": 47, "2026-11-03": 48], at: 200)
        let m = Series.merged(old, new)
        XCTAssertEqual(m.points.map(\.day), ["2026-11-01", "2026-11-02", "2026-11-03"])
        XCTAssertEqual(m.value(on: "2026-11-02"), 47)
        // The other way round, an older write never replaces a newer one.
        XCTAssertEqual(Series.merged(new, old).value(on: "2026-11-02"), 47)
        // A tie goes to the incoming copy.
        XCTAssertEqual(Series.merged(series(["2026-11-02": 1], at: 5), series(["2026-11-02": 2], at: 5)).value(on: "2026-11-02"), 2)
    }
    func testASeriesSurvivesTolerantDecoding() throws {
        let raw = Data(#"{"person":"p1","kind":"hrv","source":"Garmin","points":[{"day":"2026-11-01","value":55},{"day":"bad","value":1}],"extra":1}"#.utf8)
        let s = try JSONDecoder.app.decode(Series.self, from: raw)
        XCTAssertEqual(s.days, 1)
        XCTAssertEqual(s.coveredTo, "")
    }
    func testAYearAgoIsTheNearestWithinThirtyDays() {
        let p = pts([("2025-10-20", 49), ("2025-11-25", 50), ("2026-11-30", 46)])
        XCTAssertEqual(Trend.yearAgo(p, from: "2026-11-30")?.value, 50)       // 2025-11-30: 5 days from the 25th, 41 from the 20th
        XCTAssertNil(Trend.yearAgo(pts([("2025-09-01", 49)]), from: "2026-11-30"))
        XCTAssertEqual(SeriesDay.yearBefore("2024-02-29"), "2023-02-28")
        XCTAssertEqual(SeriesDay.text(SeriesDay.number("2026-11-30")!), "2026-11-30")
    }
    func testTheSentenceInAllThreeDirections() {
        func s(_ now: Double, _ then: Double?) -> String { Trend.sentence(name: "Vilopuls", unit: "slag/min", decimals: 0, now: now, nowDay: "2026-11-30", today: "2026-11-30", then: then) }
        XCTAssertEqual(s(46, 49), "Vilopuls 46 slag/min · 3 lägre än för ett år sedan")
        XCTAssertEqual(s(50, 47), "Vilopuls 50 slag/min · 3 högre än för ett år sedan")
        XCTAssertEqual(s(46, 46), "Vilopuls 46 slag/min · oförändrat mot för ett år sedan")
        XCTAssertTrue(s(46, nil).contains("inget värde från för ett år sedan"))
        XCTAssertEqual(Trend.sentence(name: "Vikt", unit: "kg", decimals: 1, now: 78.4, nowDay: "2026-11-30", today: "2026-11-30", then: 79.0), "Vikt 78,4 kg · 0,6 lägre än för ett år sedan")
        for w in ["bättre", "sämre", "bra", "dåligt"] { XCTAssertFalse(s(46, 49).contains(w)) }
        XCTAssertEqual(Trend.pressureSentence(upper: 124, lower: 78, day: "2026-11-30", today: "2026-11-30", thenUpper: 126, thenLower: 78),
                       "Blodtryck 124/78 mmHg · övre 2 lägre, undre oförändrat mot för ett år sedan")
        XCTAssertTrue(Trend.sentence(name: "Vilopuls", unit: "slag/min", decimals: 0, now: 46, nowDay: "2026-11-01", today: "2026-11-30", then: 46).contains("(2026-11-01)"))
    }
    func testThinningGivesWeeklyMediansBeyondOneYear() {
        var all: [TrendPoint] = []
        for back in stride(from: 800, through: 0, by: -1) { all.append(TrendPoint(day: SeriesDay.text(SeriesDay.number("2026-11-30")! - back), value: Double(back % 10))) }
        let t = Trend.thinned(all, newest: "2026-11-30")
        XCTAssertEqual(t.filter { !$0.weekly }.count, 366)
        XCTAssertTrue(t.filter(\.weekly).count >= 60 && t.filter(\.weekly).count <= 66)
        XCTAssertTrue(t.filter(\.weekly).allSatisfy { $0.day < "2025-12-01" })
        XCTAssertEqual(t.map(\.day), t.map(\.day).sorted())
    }
    func testDifferentSourcesAndSettingsNeverShareALine() {
        let garmin = series(["2026-11-01": 60], "Garmin", .hrv), apple = series(["2026-11-01": 40], "Apple Hälsa", .hrv)
        let two = Trend.lines(kind: .hrv, measurements: [], series: [garmin, apple])
        XCTAssertEqual(two.count, 2)
        XCTAssertEqual(two.map { $0.points.count }, [1, 1])
        // Typed weights beside a device line, and typed home and clinic pressure apart.
        var home = Measurement(id: "a", meta: Meta(personID: "p1"), kind: "systolic", value: 124, unit: "mmHg", day: "2026-11-01", time: "08:00", setting: "Hemma")
        var homeLow = home; homeLow.id = "b"; homeLow.kind = "diastolic"; homeLow.value = 78
        var clinic = home; clinic.id = "c"; clinic.setting = "Mottagning"; clinic.value = 134
        var clinicLow = homeLow; clinicLow.id = "d"; clinicLow.setting = "Mottagning"; clinicLow.value = 84
        home.meta = Meta(personID: "p1")
        let lines = Trend.pressureLines(measurements: [home, homeLow, clinic, clinicLow], systolic: [], diastolic: [])
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(Set(lines.map(\.name)), ["Skrivet av mig · Hemma", "Skrivet av mig · Mottagning"])
        XCTAssertEqual(lines.first { $0.setting == "Hemma" }?.points.first?.value2, 78)
        let w = Measurement(id: "w", meta: Meta(personID: "p1"), kind: "weight", value: 78, unit: "kg", day: "2026-11-02", setting: "")
        let mixed = Trend.lines(kind: .weight, measurements: [w], series: [series(["2026-11-01": 77.8], "Apple Hälsa", .weight)])
        XCTAssertEqual(mixed.count, 2)
        XCTAssertEqual(mixed.filter(\.isDevice).count, 1)
    }
    func testTheDefaultSourceIsOnePerMeasure() {
        XCTAssertEqual(SeriesChoice.defaultSource(kind: .hrv, hasGarminKey: true, heldFromGarmin: false), "Garmin")
        XCTAssertEqual(SeriesChoice.defaultSource(kind: .hrv, hasGarminKey: false, heldFromGarmin: false), "Apple Hälsa")
        XCTAssertEqual(SeriesChoice.defaultSource(kind: .systolic, hasGarminKey: true, heldFromGarmin: true), "Apple Hälsa")
        var c = SeriesChoices(); c.choose("Apple Hälsa", person: "p1", kind: .hrv, at: Date(timeIntervalSince1970: 5))
        var d = SeriesChoices(); d.choose("Garmin", person: "p1", kind: .hrv, at: Date(timeIntervalSince1970: 9))
        XCTAssertEqual(SeriesChoices.merged(c, d).chosen(person: "p1", kind: .hrv), "Garmin")
    }
    func testGarminAnswersAreReadForgivingly() {
        let daily: [String: Any] = ["data": [["calendarDate": "2026-11-01", "heartRate": ["restingValue": 47]], ["calendarDate": "2026-11-02"]]]
        XCTAssertEqual(SeriesGarmin.restingDays(daily), ["2026-11-01": 47])
        XCTAssertEqual(SeriesGarmin.hrvDays(["hrvSummaries": [["calendarDate": "2026-11-01", "lastNightAvg": 58.0]]]), ["2026-11-01": 58])
        XCTAssertEqual(SeriesGarmin.weightDays(["dailyWeightSummaries": [["summaryDate": "2026-11-01", "latestWeight": ["weight": 78450.0]]]])["2026-11-01"] ?? 0, 78.5, accuracy: 0.01)
        let acts = SeriesGarmin.activities([["activityId": 9, "startTimeLocal": "2026-11-01 07:12:00", "duration": 3600.0, "vO2MaxValue": 52.0], ["activityId": 8, "startTimeLocal": "2026-11-01 18:00:00", "duration": 1800.0, "vO2MaxValue": 53.0]])
        XCTAssertEqual(acts.vo2max["2026-11-01"], 53)
        XCTAssertEqual(acts.sessions.count, 2)
        XCTAssertTrue(SeriesGarmin.restingDays("nonsense").isEmpty)
    }
    func testOnlyMissingDaysAreFetchedAndInGentlePieces() {
        let first = SeriesPlan.pieces(coveredTo: "", today: "2026-11-30", piece: 31)
        XCTAssertEqual(first.first?.from, SeriesDay.text(SeriesDay.number("2026-11-30")! - 730))
        XCTAssertEqual(first.last?.to, "2026-11-30")
        XCTAssertTrue(first.allSatisfy { (SeriesDay.between($0.from, $0.to) ?? 99) < 31 })
        let next = SeriesPlan.pieces(coveredTo: "2026-11-28", today: "2026-11-30", piece: 31)
        XCTAssertEqual(next, [SeriesPlan.Piece(from: "2026-11-26", to: "2026-11-30")])
    }
    func testFilesMergeOnDiskAndTheSampleIsSteady() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("enheter-\(UUID().uuidString)")
        let f = SeriesFolder(home: dir)
        f.save(series(["2026-11-01": 50], at: 100)); f.save(series(["2026-11-02": 51], at: 200))
        XCTAssertEqual(f.all().count, 1)
        XCTAssertEqual(f.all().first?.days, 2)
        var c = SeriesChoices(); c.choose("Garmin", person: "p1", kind: .hrv); f.save(c)
        XCTAssertEqual(f.loadChoices().chosen(person: "p1", kind: .hrv), "Garmin")
        try? FileManager.default.removeItem(at: dir)
        XCTAssertEqual(SeriesSample.make(today: "2026-11-30").series, SeriesSample.make(today: "2026-11-30").series)
        XCTAssertEqual(SeriesSample.make(today: "2026-11-30").series.count, 14)
        // The sample reads as a complete screen: every card has its sentence.
        let sm = SeriesSample.make(today: "2026-11-30").series.filter { $0.person == Sample.erik }
        for card in [Trend.Card.restingPulse, .vo2max, .hrv, .weight] {
            let kind = try XCTUnwrap(card.kinds.first)
            let line = try XCTUnwrap(Trend.lines(kind: kind, measurements: [], series: sm.filter { $0.kind == kind.rawValue }).first)
            let text = Trend.summary(card: card, line: line, today: "2026-11-30") ?? ""
            XCTAssertTrue(text.contains("år sedan"), text)
        }
        let bp = Trend.pressureLines(measurements: [], systolic: sm.filter { $0.kind == "systolic" }, diastolic: sm.filter { $0.kind == "diastolic" })
    }
    func testTrainingBeforeABloodDraw() {
        let s = [TrainingSession(id: "1", day: "2026-11-27", start: "09:00", minutes: 90), TrainingSession(id: "2", day: "2026-11-28", start: "18:00", minutes: 100),
                 TrainingSession(id: "3", day: "2026-11-20", start: "07:00", minutes: 60)]
        XCTAssertEqual(TrainingBefore.summary(sessions: s, drawDay: "2026-11-30", drawTime: "08:00"), "Träning 72 timmar före provet: 2 pass, 3 tim 10 min")
        XCTAssertEqual(TrainingBefore.summary(sessions: s, drawDay: "2026-12-15"), "Träning 72 timmar före provet: inget pass")
        XCTAssertNil(TrainingBefore.summary(sessions: [], drawDay: "2026-11-30"))
        let sample = SeriesSample.make(today: "2026-11-30")
        XCTAssertNotNil(SeriesPrefill.sleepHours(sample.series.first { $0.kind == "sleepHours" }, endingOn: "2026-11-30"))
        XCTAssertNotNil(SeriesPrefill.trainingMinutesPerWeek(sample.training.first, endingOn: "2026-11-30"))
        XCTAssertNil(SeriesPrefill.sleepHours(series(["2026-11-30": 7], "Garmin", .sleepHours), endingOn: "2026-11-30"))
    }
}

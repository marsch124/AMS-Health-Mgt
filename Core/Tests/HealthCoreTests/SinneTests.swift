import XCTest
@testable import HealthCore

final class SinneTests: XCTestCase {
    let today = "2026-12-01"
    func sample() -> AppData { var d = AppData(); d.people = Sample.make().people; Sample.addSinne(to: &d, today: today); return d }

    func testFeelingsAreWordsAndOnlyRecentDays() {
        let d = sample()
        let f = SinneRules.feelings(d, person: Sample.erik, today: today, days: 7)
        XCTAssertEqual(f.map(\.id), ["mind_f1", "mind_f2", "mind_f3", "mind_f4"])   // 9 days ago is outside a week; newest first
        XCTAssertEqual(Feeling.word("lite-tungt"), "Lite tungt")
        XCTAssertEqual(Feeling.word("ny-nyckel"), "ny-nyckel")
        XCTAssertFalse(Feeling.all.contains { $0.word.contains(where: \.isNumber) })
    }

    func testSessionsSinceLastTalkAndFigure() {
        let d = sample()
        let s = SinneRules.sessions(d, person: Sample.erik, today: today)
        XCTAssertEqual(s.done.map(\.id), ["v_samtal2", "v_samtal1"]); XCTAssertEqual(s.coming.map(\.id), ["v_samtal3"])
        let since = SinneRules.sinceLastTalk(d, person: Sample.erik, today: today)
        XCTAssertEqual(since.lastTalk?.id, "v_samtal2")
        XCTAssertEqual(since.diary.map(\.id), ["mind_d1", "mind_d2", "mind_d3"])
        XCTAssertEqual(since.feelings.count, 5)
        XCTAssertEqual(SinneRules.figure(d, person: Sample.erik, today: today), "2 samtal · 3 i dagboken")
        XCTAssertEqual(SinneRules.figure(AppData(), person: "", today: today), "inget skrivet än")
    }

    func testScoresGroupedNoVerdictAndValidTotals() {
        let d = sample()
        let g = SinneRules.scores(d, person: Sample.erik)
        XCTAssertEqual(g.map(\.form), ["PHQ-9", "GAD-7"])
        XCTAssertEqual(g[0].scores.map(\.total), [11, 7])
        XCTAssertEqual(SinneRules.totalText(g[0].scores[1]), "7 av 27")
        XCTAssertEqual(SinneRules.totalText(FormScore(form: "Eget", total: 3)), "3")
        XCTAssertTrue(SinneRules.totalIsValid(form: "gad-7", total: 21)); XCTAssertFalse(SinneRules.totalIsValid(form: "GAD-7", total: 22))
        XCTAssertFalse(SinneRules.totalIsValid(form: "Eget", total: -1))
    }

    func testHelpLinesComeFromTheFactsFileWithDates() {
        let lines = SinneRules.helpLines
        XCTAssertGreaterThanOrEqual(lines.count, 5)
        XCTAssertEqual(lines.first?.dial, "112")
        XCTAssertTrue(lines.allSatisfy { !$0.checked.isEmpty && $0.url.hasPrefix("https://") && $0.dial.allSatisfy(\.isNumber) })
    }

    func testRoundTripAndFormat() throws {
        let d = sample()
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.mindNotes, d.mindNotes); XCTAssertEqual(back.formScores, d.formScores)
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 5)
    }

    func testSleepLineAveragesOnlyTheLastWeek() {
        let pts = [TrendPoint(day: "2026-11-20", value: 4), TrendPoint(day: "2026-11-29", value: 7), TrendPoint(day: "2026-12-01", value: 7.4)]
        XCTAssertEqual(SinneRules.sleepLine(pts, today: today), "i snitt 7,2 tim per natt de senaste 7 nätterna (2 med mätning)")
        XCTAssertNil(SinneRules.sleepLine([TrendPoint(day: "2026-11-01", value: 7)], today: today))
    }
}

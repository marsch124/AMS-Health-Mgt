import XCTest
@testable import HealthCore

/// "Årligt bevis": when it is due, what a paper check means, and the plain words of the report.
final class ProofTests: XCTestCase {
    private func data(first: String, proved: String? = nil) -> AppData {
        var d = AppData()
        d.people = [Person(id: "p1", meta: Meta(personID: "p1", now: Day.date(first)!), name: "Erik Testsson")]
        if let proved { d.settings.lastRestoreProofAt = Day.date(proved) }
        return d
    }

    func testAPaperIsSameChangedMissingOrNotFetched() {
        XCTAssertEqual(ProofRules.paperState(expected: "ab", actual: "ab", notDownloaded: false), .same)
        XCTAssertEqual(ProofRules.paperState(expected: "ab", actual: "cd", notDownloaded: false), .changed)
        XCTAssertEqual(ProofRules.paperState(expected: "", actual: "cd", notDownloaded: false), .present)
        XCTAssertEqual(ProofRules.paperState(expected: "ab", actual: nil, notDownloaded: false), .missing)
        XCTAssertEqual(ProofRules.paperState(expected: "ab", actual: nil, notDownloaded: true), .notDownloaded, "in iCloud but not here is never called missing")
    }

    func testDueAfterTheFirstMonthAndThenOnceAYear() {
        XCTAssertFalse(ProofRules.due(AppData(), today: "2026-12-02"), "an empty file asks for nothing")
        XCTAssertFalse(ProofRules.due(data(first: "2026-11-20"), today: "2026-12-02"))
        XCTAssertTrue(ProofRules.due(data(first: "2026-10-01"), today: "2026-12-02"))
        XCTAssertFalse(ProofRules.due(data(first: "2025-01-01", proved: "2026-01-10"), today: "2026-12-02"))
        XCTAssertTrue(ProofRules.due(data(first: "2025-01-01", proved: "2025-12-02"), today: "2026-12-02"))
        XCTAssertEqual(ProofRules.daysLeft(data(first: "2025-01-01", proved: "2026-12-01"), today: "2026-12-02"), 364)
    }

    func testTheTodayLineIsThereWhenDueAndNeverMakesTheEveningReminderFire() {
        let d = data(first: "2026-10-01")
        let items = Today.items(d, person: "p1", today: "2026-12-02")
        XCTAssertEqual(items.filter { $0.kind == .restoreProof }.count, 1)
        let other = Today.items(d, person: "", today: "2026-12-03").filter { $0.kind != .restoreProof }
        XCTAssertEqual(Reminders.plan(d, now: Day.date("2026-12-02")!, time: "20:00")?.count ?? 0, other.count, "it sits on the strip; it is not a thing 'tomorrow' — others: \(other.map(\.kind))")
        XCTAssertTrue(Today.items(data(first: "2025-01-01", proved: "2026-11-01"), person: "", today: "2026-12-02").filter { $0.kind == .restoreProof }.isEmpty)
    }

    func testTheReportSaysPlainlyWhatWasAndWasNotRead() {
        let good = ProofReport(day: "2026-12-02", copyReadBack: true, records: 412, papers: 141, same: 130, present: 11)
        XCTAssertTrue(good.passed); XCTAssertTrue(good.whole)
        XCTAssertEqual(ProofRules.headline(good), "Beviset lyckades: allt gick att läsa tillbaka.")
        XCTAssertEqual(ProofRules.advice(good), "")
        XCTAssertEqual(ProofRules.note(good), "2026-12-02: 412 poster och 141 av 141 originalpapper lästa.")

        var cloud = good; cloud.same = 128; cloud.notDownloaded = ["Labbsvar", "Kvitto"]
        XCTAssertTrue(cloud.passed); XCTAssertFalse(cloud.whole)
        XCTAssertTrue(ProofRules.headline(cloud).contains("på den här enheten"))
        XCTAssertEqual(ProofRules.lines(cloud).first { $0.id == "cloud" }?.titles, ["Labbsvar", "Kvitto"])
        XCTAssertFalse(ProofRules.advice(cloud).isEmpty)

        var bad = good; bad.same = 129; bad.missing = ["Remiss"]
        XCTAssertFalse(bad.passed)
        XCTAssertEqual(ProofRules.lines(bad).first { $0.id == "missing" }?.tone, .missing)
        XCTAssertTrue(ProofRules.note(bad).contains("1 stämmer inte"))

        let broken = ProofReport(day: "2026-12-02", copyReadBack: false, records: 0)
        XCTAssertFalse(broken.passed); XCTAssertTrue(ProofRules.headline(broken).contains("misslyckades"))
    }

    func testTheExportLineKnowsNeverAndOlderThanAYear() {
        XCTAssertTrue(ProofRules.exportLine(last: nil, today: "2026-12-02").old)
        XCTAssertTrue(ProofRules.exportLine(last: Day.date("2025-11-01"), today: "2026-12-02").old)
        XCTAssertFalse(ProofRules.exportLine(last: Day.date("2026-11-01"), today: "2026-12-02").old)
    }
}

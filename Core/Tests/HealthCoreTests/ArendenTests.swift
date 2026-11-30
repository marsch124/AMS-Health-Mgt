import XCTest
@testable import HealthCore

final class ArendenTests: XCTestCase {
    let today = "2026-11-30"
    func meta() -> Meta { Meta(personID: "p") }
    func cond(_ id: String, start: String = "2026-10-01", end: String = "") -> Condition { Condition(id: id, meta: meta(), name: id, startDay: start, endDay: end) }
    func note(_ id: String, _ kind: String, cond: String = "c1", day: String = "2026-11-01", level: Int? = nil, due: String = "", done: Bool = false) -> CaseNote {
        CaseNote(id: id, meta: meta(), conditionID: cond, kind: kind, day: day, text: id, level: level, dueDay: due, doneAt: done ? Date() : nil)
    }
    func visit(_ id: String, day: String, status: String = "klar", kind: String = "lakarbesok", cost: Double? = nil, conds: [String] = ["c1"], said: String = "", asked: Bool = false) -> TimelineEntry {
        TimelineEntry(id: id, meta: meta(), day: day, kind: kind, title: id, cost: cost, status: status, conditionIDs: conds, said: said, afterAskedAt: asked ? Date() : nil)
    }
    func data(_ conds: [Condition] = [], notes: [CaseNote] = [], visits: [TimelineEntry] = []) -> AppData {
        var d = AppData(); d.people = [Person(id: "p", name: "Test Testsson")]; d.conditions = conds; d.caseNotes = notes; d.timeline = visits; return d
    }

    func testFigureNamesOngoingCasesAndOpenQuestions() {
        let d = data([cond("c1"), cond("c2"), cond("c3", end: "2026-10-20")], notes: [note("q1", "fraga"), note("q2", "fraga"), note("q3", "fraga", done: true), note("s1", "steg")])
        XCTAssertEqual(ArendenRules.figure(d, person: "p"), "2 pågående · 2 frågor")
        XCTAssertEqual(ArendenRules.figure(data([cond("c1")]), person: "p"), "1 pågående")
    }

    func testOngoingAndClosedAreSplitAndOrdered() {
        let d = data([cond("a", start: "2026-01-01"), cond("b", start: "2026-06-01"), cond("c", start: "", end: ""), cond("x", end: "2026-03-01"), cond("y", end: "2026-09-01")])
        XCTAssertEqual(ArendenRules.ongoing(d, person: "p").map(\.id), ["b", "a", "c"])
        XCTAssertEqual(ArendenRules.closed(d, person: "p").map(\.id), ["y", "x"])
    }

    func testOpenQuestionAndStepCountsIgnoreAnsweredAndDone() {
        let d = data([cond("c1")], notes: [note("q1", "fraga"), note("q2", "fraga", done: true), note("s1", "steg"), note("s2", "steg", done: true), note("s3", "steg")])
        XCTAssertEqual(ArendenRules.openQuestionCount(d, person: "p"), 1)
        XCTAssertEqual(ArendenRules.openStepCount(d, person: "p"), 2)
    }

    func testTodayShowsAVisitInTwoDaysButNotInThree() {
        let near = data([cond("c1")], visits: [visit("v", day: "2026-12-02", status: "bokad")])
        XCTAssertEqual(ArendenRules.todayItems(near, person: "p", today: today).map(\.kind), [.visitPrep])
        XCTAssertEqual(ArendenRules.todayItems(near, person: "p", today: today).first?.text, "Inför besöket: v")
        let far = data([cond("c1")], visits: [visit("v", day: "2026-12-03", status: "bokad")])
        XCTAssertTrue(ArendenRules.todayItems(far, person: "p", today: today).isEmpty)
    }

    func testTodayAsksAfterAVisitOnlyUntilItIsAnsweredOrPutAway() {
        let d = data([cond("c1")], visits: [visit("v1", day: "2026-11-29"), visit("old", day: "2026-11-26"), visit("blood", day: "2026-11-30", kind: "blodprov"),
                                             visit("said", day: "2026-11-30", said: "Bra"), visit("away", day: "2026-11-30", asked: true)])
        let items = ArendenRules.todayItems(d, person: "p", today: today)
        XCTAssertEqual(items.map(\.kind), [.afterVisit])
        XCTAssertEqual(items.first?.text, "Vad sa läkaren? v1")
    }

    func testTodayShowsAStepFromItsDayAndMarksOnlyAPastDayOverdue() {
        let d = data([cond("c1")], notes: [note("s1", "steg", due: "2026-11-30"), note("s2", "steg", due: "2026-11-27"), note("s3", "steg", due: "2026-12-01"), note("s4", "steg"), note("s5", "steg", due: "2026-11-01", done: true)])
        let items = ArendenRules.todayItems(d, person: "p", today: today)
        XCTAssertEqual(items.map(\.recordID), ["s2", "s1"])
        XCTAssertEqual(items.map(\.overdue), [true, false])
    }

    func testCostCountsOnlyVisitsWithAPriceAndSumsThem() {
        let v = [visit("a", day: "2026-11-01", cost: 250), visit("b", day: "2026-11-02"), visit("c", day: "2026-11-03", cost: 1200)]
        XCTAssertEqual(ArendenRules.costs(of: v).count, 2)
        XCTAssertEqual(ArendenRules.costText(of: v), "Besök med kostnad: 2 · Summa \(Sv.kronor(1450))")
    }

    func testChangedSinceTheLastVisitCountsOnlyWhatCameAfterIt() {
        var d = data([cond("c1", start: "2026-09-01")], notes: [note("d0", "dagbok", day: "2026-10-01", level: 8), note("d1", "dagbok", day: "2026-10-10", level: 5), note("d2", "dagbok", day: "2026-10-20", level: 3), note("s1", "steg")],
                      visits: [visit("last", day: "2026-10-02"), visit("next", day: "2026-12-01", status: "bokad")])
        d.medicines = [Medicine(id: "m1", meta: meta(), name: "Testmedicin", startDay: "2026-10-05"), Medicine(id: "m2", meta: meta(), name: "Gammal", startDay: "2025-01-01", endDay: "2026-09-01")]
        let c = ArendenRules.changedSinceLastVisit(for: d.timeline[1], in: d, today: today)
        XCTAssertEqual(c.sinceDay, "2026-10-02"); XCTAssertTrue(c.sinceVisit)
        XCTAssertEqual(c.lines.first { $0.id == "diary" }?.figure, "2 nya rader · senast 3 av 10")
        XCTAssertEqual(c.lines.first { $0.id == "medStart" }?.figure, "Testmedicin")
        XCTAssertNil(c.lines.first { $0.id == "medStop" })
        XCTAssertEqual(c.lines.first { $0.id == "stepsOpen" }?.figure, "1")
    }

    func testNothingNewSaysSoWithTheDayOfTheLastVisit() {
        let d = data([cond("c1")], visits: [visit("last", day: "2026-10-02"), visit("next", day: "2026-12-01", status: "bokad")])
        let c = ArendenRules.changedSinceLastVisit(for: d.timeline[1], in: d, today: today)
        XCTAssertTrue(c.isEmpty)
        XCTAssertEqual(c.emptyText, "Inget nytt sedan förra besöket (2026-10-02).")
    }

    func testTheParagonAddressEncodesTheTextAndTargetsTheInbox() {
        XCTAssertEqual(ArendenRules.paragonURL(text: "Boka tid & ring 011-555")?.absoluteString, "amspara://capture?text=Boka%20tid%20%26%20ring%20011-555&target=inbox")
        XCTAssertNil(ArendenRules.paragonURL(text: "  "))
    }

    func testTheDiarySentenceNeedsThreeLevelsAndComparesWithTheOwnEarlierValue() {
        let three = [note("a", "dagbok", day: "2026-11-28", level: 3), note("b", "dagbok", day: "2026-11-20", level: 5), note("c", "dagbok", day: "2026-11-10", level: 6)]
        XCTAssertEqual(ArendenRules.diarySummary(three), "Senast 3 av 10 (2026-11-28), förra gången 5 av 10.")
        XCTAssertNil(ArendenRules.diarySummary(Array(three.prefix(2))))
        XCTAssertNil(ArendenRules.diarySummary([three[0], three[1], note("n", "dagbok", day: "2026-11-01")]))
    }

    func testTheAfterNoteMakesAStepInTheFirstCaseOnlyWhenAskedAndStopsTheQuestion() {
        let d = data([cond("c1")], visits: [visit("v", day: "2026-11-29")])
        let r = ArendenRules.applyAfterNote(to: d.timeline[0], said: " Vila ", next: "Kom tillbaka om en månad", makeStep: true, now: Date(timeIntervalSince1970: 5), data: d)
        XCTAssertEqual(r.visit.said, "Vila"); XCTAssertNotNil(r.visit.afterAskedAt)
        XCTAssertEqual(r.step?.conditionID, "c1"); XCTAssertEqual(r.step?.kind, "steg"); XCTAssertEqual(r.step?.text, "Kom tillbaka om en månad")
        XCTAssertNil(ArendenRules.applyAfterNote(to: d.timeline[0], said: "x", next: "y", makeStep: false, data: d).step)
        var none = d.timeline[0]; none.conditionIDs = []
        XCTAssertNil(ArendenRules.applyAfterNote(to: none, said: "x", next: "y", makeStep: true, data: d).step)
    }

    func testCaseOwnCareWithoutACaseAndTheCasePapersAreFound() {
        var d = data([cond("c1")], visits: [TimelineEntry(id: "v", meta: meta(), day: "2026-11-01", conditionIDs: ["c1"], paperIDs: ["p1", "p1"], receiptIDs: ["p2", "gone"])])
        d.papers = [Paper(id: "p1", meta: meta(), title: "A"), Paper(id: "p2", meta: meta(), title: "B")]
        d.ownCare = [OwnCare(id: "o1", meta: meta(), day: "2026-11-01", title: "Kyla", conditionIDs: ["c1"]), OwnCare(id: "o2", meta: meta(), day: "2026-11-02", title: "Te")]
        XCTAssertEqual(ArendenRules.ownCareWithoutCase(d, person: "p").map(\.id), ["o2"])
        XCTAssertEqual(ArendenRules.paperIDs(of: "c1", in: d), ["p1", "p2"])
    }

    func testTheSampleHasWhatTheBriefAsks() {
        let d = AppData.sample
        let erik = Sample.erik
        let items = ArendenRules.todayItems(d, person: erik)
        XCTAssertEqual(Set(items.map(\.kind)), [.visitPrep, .afterVisit, .nextStep])
        XCTAssertEqual(ArendenRules.openQuestions(of: "cond_knae", in: d).count, 2)
        XCTAssertEqual(ArendenRules.answeredQuestions(of: "cond_knae", in: d).count, 1)
        XCTAssertEqual(ArendenRules.openSteps(of: "cond_knae", in: d).count, 2)
        XCTAssertEqual(ArendenRules.ownCareWithoutCase(d, person: erik).count, 1)
        XCTAssertNotNil(ArendenRules.diarySummary(ArendenRules.notes(of: "cond_knae", kind: "dagbok", in: d)))
    }
}

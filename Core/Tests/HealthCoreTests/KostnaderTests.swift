import XCTest
@testable import HealthCore

final class KostnaderTests: XCTestCase {
    private func visit(_ id: String, _ day: String, _ kind: String, _ cost: Double?, ceiling: String = "", status: String = "klar", person: String = "p") -> TimelineEntry {
        var e = TimelineEntry(id: id, meta: Meta(personID: person), day: day, kind: kind, title: "", cost: cost, status: status); e.ceiling = ceiling; return e
    }
    private func data(_ visits: [TimelineEntry] = [], payments: [Payment] = [], doses: [VaccineDose] = []) -> AppData {
        var d = AppData(); d.people = [Person(id: "p", name: "Test"), Person(id: "q", name: "Annan")]; d.timeline = visits; d.payments = payments; d.doses = doses; return d
    }

    /// Amounts are written with a narrow space between thousands; compare on plain spaces.
    private func plain(_ s: String?) -> String? { s.map { $0.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ") } }

    func testTheFactsFileIsReadAndHoldsTheCheckedAmounts() {
        let f = KostnaderFacts.shared
        XCTAssertEqual(f.outpatient.ceiling, 1450); XCTAssertEqual(f.medicines.ceiling, 3800)
        XCTAssertEqual(f.countingKinds, ["lakarbesok", "fysioterapi"])
        XCTAssertFalse(f.facts.isEmpty); XCTAssertTrue(f.facts.allSatisfy { $0.url.hasPrefix("https://") && !$0.checked.isEmpty })
    }

    func testWhatCountsByKindAndByTheVisitsOwnSwitch() {
        XCTAssertTrue(KostnaderRules.counts(visit: visit("a", "2026-01-01", "lakarbesok", 250)))
        XCTAssertFalse(KostnaderRules.counts(visit: visit("b", "2026-01-01", "kiropraktor", 650)))
        XCTAssertFalse(KostnaderRules.counts(visit: visit("c", "2026-01-01", "vaccination", 400)), "vaccinations never count by default")
        XCTAssertFalse(KostnaderRules.counts(visit: visit("d", "2026-01-01", "lakarbesok", 1200, ceiling: "nej")), "a private doctor can be marked")
        XCTAssertTrue(KostnaderRules.counts(visit: visit("e", "2026-01-01", "naprapat", 250, ceiling: "ja")))
        XCTAssertTrue(KostnaderRules.counts(payment: Payment(kind: "apotek")))
        XCTAssertFalse(KostnaderRules.counts(payment: Payment(kind: "apotek", counts: "nej")))
        XCTAssertFalse(KostnaderRules.canSave(Payment(day: "2026-01-01")))
        XCTAssertTrue(KostnaderRules.canSave(Payment(day: "2026-01-01", amount: 120.5)))
    }

    func testItemsLeaveOutPlannedVisitsAndNeverCountAVaccineTwice() {
        let d = data([visit("v1", "2026-03-04", "vaccination", 400), visit("v2", "2027-01-10", "lakarbesok", 250, status: "bokad")],
                     doses: [VaccineDose(id: "d1", meta: Meta(personID: "p"), product: "Ticovac", day: "2026-03-04", cost: 400),
                             VaccineDose(id: "d2", meta: Meta(personID: "p"), product: "Ticovac", day: "2026-04-04", cost: 380)])
        let items = KostnaderRules.items(d, person: "p", today: "2026-12-01")
        XCTAssertEqual(items.map(\.recordID), ["d2", "v1"])
        XCTAssertEqual(KostnaderRules.total(items), 780)
    }

    func testTheOutpatientPeriodStartsAtTheFirstPaymentAndEndsInFrikort() {
        let v = (1...7).map { visit("v\($0)", String(format: "2026-%02d-10", $0), "lakarbesok", 250) } + [visit("late", "2027-03-01", "lakarbesok", 250)]
        let items = KostnaderRules.items(data(v), person: "p", today: "2027-06-01")
        let periods = KostnaderRules.periods(items, kind: .vard)
        XCTAssertEqual(periods.count, 2, "a new period starts after the old one ended")
        XCTAssertEqual(periods[0].start, "2026-01-10"); XCTAssertEqual(periods[0].end, "2027-01-09")
        XCTAssertEqual(periods[0].paid, 1450, "capped at the ceiling")
        XCTAssertEqual(periods[0].reachedDay, "2026-06-10")
        XCTAssertTrue(periods[0].isFree(on: "2026-12-24"))
        XCTAssertEqual(periods[1].start, "2027-03-01")
        XCTAssertEqual(plain(KostnaderRules.ceilingLine(items, kind: .vard, today: "2026-12-01")), "Frikort till 2027-01-09, ungefär. Betalt 1 450 kr från 2026-01-10.")
        XCTAssertEqual(plain(KostnaderRules.ceilingLine(items, kind: .vard, today: "2027-04-01")),
                       "Betalt 250 kr av 1 450 kr · 1 200 kr kvar till frikort · perioden 2027-03-01 – 2028-02-29")
        XCTAssertEqual(KostnaderRules.left(items, kind: .lakemedel, today: "2027-04-01"), 3800, "no purchases = the whole ceiling left")
    }

    func testPharmacyPurchasesFillTheMedicineCeilingPerPerson() {
        let pays = [Payment(id: "a", meta: Meta(personID: "p"), day: "2026-02-01", kind: "apotek", amount: 1200),
                    Payment(id: "b", meta: Meta(personID: "p"), day: "2026-05-01", kind: "apotek", amount: 300, counts: "nej"),
                    Payment(id: "c", meta: Meta(personID: "q"), day: "2026-05-01", kind: "apotek", amount: 999)]
        let d = data(payments: pays)
        let p = KostnaderRules.current(KostnaderRules.items(d, person: "p", today: "2026-12-01"), kind: .lakemedel, today: "2026-12-01")!
        XCTAssertEqual(p.paid, 1200); XCTAssertEqual(p.left, 2600)
        let years = KostnaderRules.years(KostnaderRules.items(d, person: "", today: "2026-12-01"))
        XCTAssertEqual(plain(years.first?.heading), "2026 · 3 kostnader · 2 499 kr")
        XCTAssertEqual(years.first?.byCategory.first?.category.key, "lakemedel")
    }

    func testTheBandFigureCountsTheLastTwelveMonths() {
        let d = data([visit("old", "2025-11-30", "lakarbesok", 250), visit("new", "2026-11-30", "kiropraktor", 650)])
        XCTAssertEqual(KostnaderRules.figure(d, person: "p", today: "2026-12-01"), "650 kr på ett år")
        XCTAssertEqual(KostnaderRules.figure(AppData(), person: "", today: "2026-12-01"), "")
    }

    func testAPaymentSurvivesTheFileRoundTripAndTheFormatIsEight() throws {
        var d = data([visit("v", "2026-01-01", "lakarbesok", 250, ceiling: "nej")], payments: [Payment(id: "pay1", meta: Meta(personID: "p"), day: "2026-01-02", amount: 89.5, what: "Exempeltablett")])
        d.savedAt = Date(timeIntervalSince1970: 0)
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.payments.first?.amount, 89.5)
        XCTAssertEqual(back.timeline.first?.ceiling, "nej")
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 8)
        XCTAssertEqual(back.counts["payments"], 1)
    }
}

final class SummaryOrderTests: XCTestCase {
    func testProblemsTakenChangesAndQuestions() {
        var d = AppData(); d.people = [Person(id: "p", name: "Test")]
        d.conditions = [Condition(id: "c1", meta: Meta(personID: "p"), name: "Knäsmärta", startDay: "2026-06-01", statedByDoctor: true, icd10: "M25.5"),
                        Condition(id: "c2", meta: Meta(personID: "p"), name: "Gammalt", startDay: "2020-01-01", endDay: "2020-05-01")]
        d.timeline = [TimelineEntry(id: "v", meta: Meta(personID: "p"), day: "2026-10-01", kind: "lakarbesok", status: "klar")]
        var m = Medicine(id: "m1", meta: Meta(personID: "p"), name: "Exempeltablett"); m.inUse = true; m.slots = ["08:00"]; m.startDay = "2026-10-15"
        d.medicines = [m]
        d.intakes = (1...14).compactMap { i -> Intake? in
            guard i != 3, let day = Day.adding("2026-12-01", days: -i) else { return nil }
            return Intake(id: Intake.id(medicine: "m1", day: day, slot: "08:00"), meta: Meta(personID: "p"), medicineID: "m1", day: day, slot: "08:00", status: "tagit")
        }
        d.caseNotes = [CaseNote(id: "q", meta: Meta(personID: "p"), conditionID: "c1", kind: "fraga", day: "2026-11-20", text: "Behöver jag röntgen?")]
        let s = Summary.build(d, person: "p", today: "2026-12-01")
        XCTAssertEqual(s.section("besvar")?.lines.map(\.text), ["Knäsmärta (ICD-10 M25.5)"], "only ongoing cases")
        XCTAssertTrue(s.section("besvar")!.lines[0].detail.contains("angivet av läkare"))
        XCTAssertTrue(s.section("lakemedel")!.lines[0].detail.contains("Tagit 13 av 14 gånger de senaste 14 dagarna"))
        XCTAssertEqual(s.section("andrat")?.title, "Sedan förra läkarbesöket (2026-10-01)")
        XCTAssertEqual(s.section("andrat")?.lines.map(\.text), ["Började: Exempeltablett"])
        XCTAssertEqual(s.section("fragor")?.lines.first?.text, "Behöver jag röntgen?")
        XCTAssertEqual(s.section("fragor")?.lines.first?.detail, "Ärende: Knäsmärta · skriven 2026-11-20")
        for sec in s.sections { for l in sec.lines { XCTAssertFalse(l.detail.isEmpty) } }
    }
}

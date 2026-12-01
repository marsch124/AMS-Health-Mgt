import XCTest
@testable import HealthCore

final class VisaTests: XCTestCase {
    func visit(_ id: String, _ day: String, kind: String = "kiropraktor", cost: Double? = nil, status: String = "klar") -> TimelineEntry {
        TimelineEntry(id: id, meta: Meta(personID: Sample.erik), day: day, kind: kind, title: id, cost: cost, status: status)
    }

    func testYearHeadingCarriesItsFigures() {
        let list = [visit("a", "2021-04-15", cost: 650), visit("b", "2021-06-01", cost: 7150), visit("c", "2020-01-02"), visit("d", "", cost: 100)]
        let years = Visa.years(list, today: "2026-11-30")
        XCTAssertEqual(years.map(\.year), ["2021", "2020", Visa.noDate])
        XCTAssertEqual(years[0].heading, "2021 · 2 besök · 7\u{00A0}800 kr", "year plain, cost with a space as thousands separator")
        XCTAssertEqual(years[1].heading, "2020 · 1 besök", "no cost when no visit has one")
        XCTAssertFalse(years[0].heading.hasPrefix("2 021"))
        XCTAssertEqual(years[0].visits.first?.id, "b", "newest first inside the year")
    }

    func testPlannedAndDone() {
        let today = "2026-11-30"
        XCTAssertTrue(Visa.isPlanned(visit("p", "2026-10-01", status: "planerad"), today: today))
        XCTAssertTrue(Visa.isPlanned(visit("b", "2026-10-01", status: "bokad"), today: today))
        XCTAssertTrue(Visa.isPlanned(visit("f", "2026-12-01"), today: today), "a future day is planned")
        XCTAssertFalse(Visa.isPlanned(visit("t", "2026-11-30"), today: today), "today is done")
        XCTAssertFalse(Visa.isPlanned(visit("o", "2021-04-15"), today: today))
        let list = [visit("o", "2021-04-15"), visit("f2", "2027-03-01"), visit("f1", "2026-12-01")]
        XCTAssertEqual(Visa.upcoming(list, today: today).map(\.id), ["f1", "f2"], "soonest first")
        XCTAssertEqual(Visa.years(list, today: today).flatMap(\.visits).map(\.id), ["o"], "planned visits are not in the year sections")
    }

    func testCostSumsAndFilters() {
        let list = [visit("a", "2021-04-15", cost: 650), visit("b", "2022-01-01", kind: "tandlakare", cost: 1150), visit("c", "2022-02-01", kind: "fystest")]
        XCTAssertEqual(Visa.totalCost(list), 1800)
        XCTAssertEqual(Visa.existingKinds(list).map(\.key), ["kiropraktor", "tandlakare", "fystest"])
        XCTAssertEqual(Visa.filter(list, kinds: ["tandlakare"], query: "").map(\.id), ["b"])
        XCTAssertEqual(Visa.filter(list, kinds: [], query: "fystest").map(\.id), ["c"], "search finds the kind's word")
        XCTAssertEqual(VisitKind.of("finns-inte").key, "annat")
    }

    func testDuplicateContactsAndMerge() {
        var d = AppData.sample
        d.contacts.append(Contact(id: "c_vc2", meta: Meta(), name: "  vårdcentralen exempelgården ", phone: "011-555 99 99", note: "Andra numret"))
        let groups = Visa.duplicateGroups(d.contacts)
        XCTAssertEqual(groups.count, 1); XCTAssertEqual(Set(groups[0].map(\.id)), ["c_vc", "c_vc2"])
        d.timeline.append(TimelineEntry(id: "v_x", meta: Meta(personID: Sample.maria), day: "2024-01-01", contact: "Vårdcentralen Exempelgården"))
        XCTAssertEqual(Visa.visitCount(of: d.contacts.first { $0.id == "c_vc" }!, in: d), 2, "by id and by the name written on the visit")
        let keep = d.contacts.first { $0.id == "c_vc" }!, drop = d.contacts.first { $0.id == "c_vc2" }!
        let plan = Visa.mergePlan(keep: keep, drop: drop, in: d)
        XCTAssertEqual(plan.contact.phone, "011-555 01 20", "the kept contact's own phone stays")
        XCTAssertEqual(plan.contact.note, "Andra numret")
        XCTAssertEqual(Visa.telephoneLink("011-555 01 20"), "tel:0115550120")
    }

    // MARK: the printed page

    func testSummaryOrderAndFixedLines() {
        let s = Summary.build(.sample, person: Sample.erik, today: "2026-11-30")
        XCTAssertEqual(s.sections.map(\.key), ["besvar", "lakemedel", "overkanslighet", "blodprov", "andrat", "fragor", "vaccin"], "the order a GP reads")
        XCTAssertEqual(s.heredity, "Ärftlighet: registreras inte i appen")
        XCTAssertEqual(Summary.statement, "Patientens egen sammanställning — inte en journalhandling")
        XCTAssertEqual(Summary.pageLabel(1, of: 2), "sida 1 (2)")
        XCTAssertEqual(s.headerLine, "Erik Testsson · 19680412-XXXX")
        XCTAssertEqual(s.ageLine, "Född 1968-04-12 (58 år)")
        XCTAssertTrue(s.section("overkanslighet")!.lines.contains { $0.text.contains("Penicillin") })
        for sec in s.sections { for l in sec.lines { XCTAssertFalse(l.detail.isEmpty, "every line has its day and source") } }
    }

    func testSummaryLastThreeValuesAndTrend() {
        let s = Summary.build(.sample, person: Sample.erik, today: "2026-11-30")
        let kol = s.section("blodprov")!.lines.first { $0.text.hasPrefix("P-Kolesterol") }!
        XCTAssertEqual(kol.text, "P-Kolesterol: 5,6 · 5,1 · 5,4 mmol/L (intervall 3,9–7,8)", "newest first, decimal comma, unit and range as printed")
        XCTAssertTrue(kol.detail.contains("2026-10-06 · 2025-03-12 · 2023-03-08"))
        XCTAssertTrue(kol.detail.contains("Uppåt"), "5,6 against 5,1 is higher than last time")
        XCTAssertTrue(kol.detail.contains("från dokument, ej bekräftad"))
        let crp = s.section("blodprov")!.lines.first { $0.text.hasPrefix("P-CRP") }!
        XCTAssertFalse(crp.detail.contains("Uppåt") || crp.detail.contains("Nedåt"), "a '<5' value has no trend")
        XCTAssertEqual(s.section("blodprov")!.lines.count, 9)
    }

    func testSummaryVaccinationsOnlyGivenDoses() {
        let s = Summary.build(.sample, person: Sample.erik, today: "2026-11-30")
        let tbe = s.section("vaccin")!.lines.first { $0.text.hasPrefix("TBE") }!
        XCTAssertEqual(tbe.text, "TBE, dos 4: 2024-06-03, FSME-Immun", "the planned dose 5 is not a vaccination")
    }

    func testSummaryForPersonWithoutPersonnummerAndEmptyLines() {
        var d = AppData.sample
        let i = d.people.firstIndex { $0.id == Sample.maria }!
        d.people[i].personnummer = ""; d.people[i].hypersensitivity = "  "; d.people[i].noKnownDrugAllergies = false
        d.allergies.removeAll { $0.meta.personID == Sample.maria }
        let s = Summary.build(d, person: Sample.maria, today: "2026-11-30")
        XCTAssertFalse(s.hasPersonnummer)
        XCTAssertEqual(s.headerLine, "Maria Testsson · personnummer ____________-____", "a blank to fill in by hand")
        XCTAssertEqual(s.section("overkanslighet")!.lines.count, 0)
        XCTAssertEqual(s.section("overkanslighet")!.emptyNote, "Inget angivet i appen", "an empty field never reads as 'none'")
        XCTAssertEqual(s.section("blodprov")!.lines.count, 0, "nothing of Erik's leaks into Maria's page")
        XCTAssertEqual(s.section("vaccin")!.lines.map { String($0.text.prefix(6)) }, ["bältro", "difter", "hepati", "hepati", "kikhos", "stelkr", "TBE, d"])
    }
}

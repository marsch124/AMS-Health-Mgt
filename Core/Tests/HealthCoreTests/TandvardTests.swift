import XCTest
@testable import HealthCore

final class TandvardTests: XCTestCase {
    private func data(_ works: [DentalWork] = [], teeth: [Tooth] = [], visits: [TimelineEntry] = [], person: Person = Person(id: "p", name: "Test Testsson", born: "1968-04-12")) -> AppData {
        var d = AppData(); d.people = [person]; d.dentalWorks = works; d.teeth = teeth; d.timeline = visits; return d
    }
    private func work(_ id: String, _ day: String, _ kind: String, _ teeth: [Int] = [], price: Double? = nil, ref: Double? = nil, support: Double? = nil) -> DentalWork {
        DentalWork(id: id, meta: Meta(personID: "p"), day: day, kind: kind, teeth: teeth, price: price, referencePrice: ref, support: support)
    }

    func testTheChartHasThirtyTwoTeethAsTheDentistSeesThem() {
        XCTAssertEqual(TandvardRules.all.count, 32)
        XCTAssertEqual(Set(TandvardRules.all).count, 32)
        XCTAssertEqual(TandvardRules.upper.first, 18, "the person's right side stands on the left")
        XCTAssertEqual(TandvardRules.upper.last, 28)
        XCTAssertEqual(TandvardRules.lower.first, 48)
        XCTAssertEqual(TandvardRules.lower.last, 38)
        XCTAssertEqual(TandvardRules.place(36), "underkäke, vänster")
        XCTAssertEqual(TandvardRules.place(11), "överkäke, höger")
        XCTAssertEqual(TandvardRules.sort(13), "hörntand")
        XCTAssertEqual(TandvardRules.sort(48), "visdomstand")
        XCTAssertFalse(TandvardRules.isTooth(19)); XCTAssertFalse(TandvardRules.isTooth(51))
    }

    func testAToothShowsItsHistoryAndItsState() {
        let d = data([work("a", "2019-03-14", "rotfyllning", [36]), work("b", "2024-05-06", "krona", [36]), work("c", "2020-01-01", "bro", [14, 15, 16]),
                      work("d", "2021-01-01", "utdragning", [47]), work("e", "2022-01-01", "implantat", [46]), work("f", "2023-01-01", "rengoring")],
                     teeth: [Tooth(id: Tooth.id(person: "p", fdi: 18), meta: Meta(personID: "p"), fdi: 18, state: "saknas"),
                             Tooth(id: Tooth.id(person: "p", fdi: 47), meta: Meta(personID: "p"), fdi: 47, state: "implantat")])
        let chart = Dictionary(uniqueKeysWithValues: TandvardRules.chart(d, person: "p").map { ($0.fdi, $0) })
        XCTAssertEqual(chart[36]?.count, 2)
        XCTAssertEqual(TandvardRules.works(for: 36, d, person: "p").map(\.id), ["b", "a"], "newest first")
        XCTAssertEqual(chart[15]?.count, 1, "a bridge belongs to every tooth it spans")
        XCTAssertEqual(chart[18]?.state, "saknas"); XCTAssertEqual(chart[18]?.isGone, true)
        XCTAssertEqual(chart[46]?.state, "implantat", "with nothing said, an implant done decides")
        XCTAssertEqual(chart[47]?.state, "implantat", "what the person said wins over an extraction done")
        XCTAssertEqual(chart[11]?.state, ""); XCTAssertEqual(chart[11]?.hasHistory, false)
        XCTAssertEqual(TandvardRules.wholeMouth(d, person: "p").map(\.id), ["f"])
        XCTAssertEqual(TandvardRules.chartLine(TandvardRules.chart(d, person: "p")), "31 tänder · 6 med historik")
        XCTAssertEqual(TandvardRules.spoken(chart[36]!), "Tand 36, underkäke, vänster, kindtand, 2 händelser")
        XCTAssertEqual(TandvardRules.spoken(chart[18]!), "Tand 18, överkäke, höger, visdomstand, saknas, inga händelser")
    }

    func testLinesSayOnlyWhatIsFilledIn() {
        XCTAssertEqual(TandvardRules.teethText([36]), "Tand 36")
        XCTAssertEqual(TandvardRules.teethText([14, 15, 16]), "Tänder 14, 15, 16")
        XCTAssertEqual(TandvardRules.teethText([]), "Hela munnen")
        XCTAssertEqual(TandvardRules.parseTeeth("36, 37 46;99 36"), [36, 37, 46])
        var w = work("a", "2024-05-06", "krona", [36], price: 7900, ref: 7300)
        w.material = "keramik"; w.code = "800"
        XCTAssertEqual(TandvardRules.titleText(w), "Krona · keramik")
        XCTAssertEqual(TandvardRules.detailText(w), "Åtgärd 800 · Pris \(Sv.kronor(7900)) · Referenspris \(Sv.kronor(7300))")
        XCTAssertEqual(TandvardRules.detailText(work("b", "2024-05-06", "rontgen")), "")
    }

    func testDentistVisitsComeFromTheTimelineUnchanged() {
        let v = [TimelineEntry(id: "v1", meta: Meta(personID: "p"), day: "2026-03-01", kind: "tandlakare", title: "Undersökning", cost: 1150),
                 TimelineEntry(id: "v2", meta: Meta(personID: "p"), day: "2025-11-30", kind: "tandlakare", title: "Lagning", cost: 900),
                 TimelineEntry(id: "v3", meta: Meta(personID: "p"), day: "2026-12-14", kind: "tandlakare", title: "Undersökning", status: "bokad"),
                 TimelineEntry(id: "v4", meta: Meta(personID: "p"), day: "2026-05-01", kind: "kiropraktor", title: "Rygg", cost: 650)]
        let d = data([work("a", "2026-03-01", "fyllning", [16])], visits: v)
        XCTAssertEqual(TandvardRules.visits(d, person: "p").map(\.id), ["v3", "v1", "v2"])
        XCTAssertEqual(TandvardRules.coming(d, person: "p", today: "2026-11-30").map(\.id), ["v3"])
        XCTAssertEqual(TandvardRules.past(d, person: "p", today: "2026-11-30").map(\.id), ["v1", "v2"])
        XCTAssertEqual(TandvardRules.paidLastYear(d, person: "p", today: "2026-11-30"), 1150, "a year back is counted from the day after the same date")
        XCTAssertEqual(TandvardRules.figure(d, person: "p"), "3 besök · 1 åtgärd")
        XCTAssertEqual(TandvardRules.costsByYear(d, person: "p").map(\.year), ["2026", "2025"])
        XCTAssertEqual(d.timeline, v, "nothing in the timeline is changed")
    }

    func testTheAllowanceFollowsTheFactsFileByTheYearThePersonTurns() {
        let f = TandvardFacts.shared
        XCTAssertEqual(f.checked, "2026-11-30")
        XCTAssertEqual(TandvardRules.allowance(born: "1968-04-12", today: "2026-11-30", facts: f), 300)
        XCTAssertEqual(TandvardRules.allowance(born: "2003-12-31", today: "2026-01-01", facts: f), 600, "23 this year")
        XCTAssertEqual(TandvardRules.allowance(born: "2002-01-01", today: "2026-11-30", facts: f), 300, "24 this year")
        XCTAssertEqual(TandvardRules.allowance(born: "1960-06-01", today: "2026-11-30", facts: f), 600, "66 in 2026: the temporary rule")
        XCTAssertNil(TandvardRules.allowance(born: "1961-06-01", today: "2027-03-01", facts: f), "66 in 2027: the page names no amount")
        XCTAssertEqual(TandvardRules.allowance(born: "1959-06-01", today: "2026-11-30", facts: f), 600)
        XCTAssertNil(TandvardRules.allowance(born: "2010-06-01", today: "2026-11-30", facts: f))
        XCTAssertTrue(TandvardRules.isFree(born: "2007-12-31", today: "2026-11-30", facts: f))
        XCTAssertFalse(TandvardRules.isFree(born: "2006-01-01", today: "2026-11-30", facts: f))
        XCTAssertTrue(TandvardRules.isSenior(born: "1959-12-31", today: "2026-01-01", facts: f))
        XCTAssertFalse(TandvardRules.isSenior(born: "1968-04-12", today: "2026-11-30", facts: f))
        XCTAssertFalse(TandvardRules.factsMayBeOld(today: "2026-12-31", facts: f))
        XCTAssertTrue(TandvardRules.factsMayBeOld(today: "2027-01-01", facts: f))
        XCTAssertEqual(f.highCost.ownUpTo, 3000); XCTAssertEqual(f.highCost.halfUpTo, 15000)
        XCTAssertEqual(f.highCost.paidShareMid, 50); XCTAssertEqual(f.highCost.paidShareTop, 85)
        for fact in f.facts { XCTAssertFalse(fact.url.isEmpty); XCTAssertEqual(fact.checked, "2026-11-30"); XCTAssertFalse(fact.sourceName.isEmpty) }
    }

    func testSumsAreOnlyAddedUpInsideThePeriod() {
        var p = Person(id: "p", name: "Test Testsson", born: "1968-04-12", dentalPeriodStart: "2026-05-14")
        let works = [work("a", "2026-05-14", "rengoring", price: 1150, ref: 1100, support: 0), work("b", "2026-10-01", "krona", [36], price: 7900, ref: 7300, support: 3450),
                     work("c", "2026-05-13", "fyllning", [16], price: 1650, ref: 1500), work("d", "2026-11-01", "rontgen")]
        var s = TandvardRules.sums(data(works, person: p), person: p, today: "2026-11-30")
        XCTAssertEqual(s, DentalSums(from: "2026-05-14", to: "2027-05-13", typedStart: true, works: 3, price: 9050, reference: 8400, support: 3450, withReference: 2))
        XCTAssertEqual(TandvardRules.stepText(s.reference), "Över \(Sv.kronor(3000)): av det som går över ersätts 50 procent.")
        XCTAssertEqual(TandvardRules.stepText(2600), "Under gränsen \(Sv.kronor(3000)).")
        XCTAssertEqual(TandvardRules.stepText(15001), "Över \(Sv.kronor(15000)): av det som går över ersätts 85 procent.")
        // A period that has run out, or no first day at all: simply the last twelve months.
        p.dentalPeriodStart = "2025-01-10"
        s = TandvardRules.sums(data(works, person: p), person: p, today: "2026-11-30")
        XCTAssertEqual(s.from, "2025-12-01"); XCTAssertEqual(s.to, "2026-11-30"); XCTAssertFalse(s.typedStart); XCTAssertEqual(s.works, 4)
        XCTAssertEqual(TandvardRules.period(start: "", today: "2026-11-30").typed, false)
    }

    func testTheSampleAndAnOlderFile() throws {
        let d = Sample.make()
        XCTAssertEqual(TandvardRules.chartLine(TandvardRules.chart(d, person: Sample.erik)), "28 tänder · 7 med historik")
        XCTAssertEqual(TandvardRules.works(for: 36, d, person: Sample.erik).count, 2)
        XCTAssertEqual(TandvardRules.visits(d, person: Sample.erik).count, 4)
        // A 0.5 file has neither list: it reads, and the new fields are empty.
        let old = #"{"format":2,"people":[{"id":"p1","name":"Erik Testsson"}],"timeline":[{"id":"v1","kind":"tandlakare","day":"2024-05-01","cost":1250}]}"#
        let back = try JSONDecoder.app.decode(AppData.self, from: Data(old.utf8))
        XCTAssertTrue(back.teeth.isEmpty); XCTAssertTrue(back.dentalWorks.isEmpty)
        XCTAssertEqual(back.people.first?.dentalPeriodStart, ""); XCTAssertEqual(back.people.first?.dentalSubscription, false)
        XCTAssertEqual(TandvardRules.visits(back, person: "").count, 1)
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 3)
        // Round trip keeps the new lists.
        let again = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(again.dentalWorks, d.dentalWorks); XCTAssertEqual(again.teeth, d.teeth)
    }
}

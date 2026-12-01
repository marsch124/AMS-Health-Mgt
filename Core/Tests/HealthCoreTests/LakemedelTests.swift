import XCTest
@testable import HealthCore

final class LakemedelTests: XCTestCase {
    let today = "2026-11-30"
    let erik = Sample.erik

    func med(_ id: String, _ name: String, slots: [String] = [], asNeeded: Bool = false, inUse: Bool = true, person: String = Sample.erik, kind: String = "", withdrawals: Int? = nil, valid: String = "") -> Medicine {
        Medicine(id: id, meta: Meta(personID: person), name: name, inUse: inUse, kind: kind, slots: slots, asNeeded: asNeeded, withdrawalsLeft: withdrawals, validUntil: valid)
    }
    func data(_ meds: [Medicine], intakes: [Intake] = []) -> AppData {
        var d = AppData()
        d.people = [Person(id: Sample.erik, name: "Erik Testsson", order: 0), Person(id: Sample.maria, name: "Maria Testsson", order: 1)]
        d.medicines = meds; d.intakes = intakes
        return d
    }
    func tick(_ m: Medicine, _ slot: String, _ status: String, day: String? = nil, why: String = "", at: Date? = nil) -> Intake {
        var i = LakemedelRules.makeIntake(medicine: m, slot: slot, day: day ?? today, status: status, why: why)
        i.at = at; return i
    }

    // MARK: figure, due today, tiles

    // Every question is asked about the test's own day: asked about the real "today" this failed from 1 Dec 2026 on.
    func testFigureAndWhatIsLeftToday() {
        let a = med("a", "A", slots: ["08:00", "20:00"]), b = med("b", "B", slots: ["Efter frukost"]), c = med("c", "C", inUse: false)
        var d = data([a, b, c])
        XCTAssertEqual(LakemedelRules.figure(d, person: "", today: today), "2 används nu · 2 kvar idag")
        d.intakes = [tick(a, "08:00", "tagit"), tick(a, "20:00", "tagit"), tick(b, "Efter frukost", "hoppat", why: "ont i magen")]
        XCTAssertEqual(LakemedelRules.figure(d, person: "", today: today), "2 används nu", "nothing left when every moment is ticked or skipped")
        d.intakes = [tick(a, "08:00", "tagit"), tick(a, "20:00", "senare")]
        XCTAssertEqual(LakemedelRules.leftToday(d, person: "", today: today), 2, "'senare' is still to take; two medicines have something left")
    }

    func testTheDayIsOrderedTimesFirstThenRoutinesAsWritten() {
        let a = med("a", "A", slots: ["Efter middag", "20:00"]), b = med("b", "B", slots: ["Efter frukost", "08:00"]), c = med("c", "C", slots: ["07:30"])
        let lines = LakemedelRules.dueToday(data([a, b, c]), person: "", today: today)
        XCTAssertEqual(lines.map(\.slot), ["07:30", "08:00", "20:00", "Efter middag", "Efter frukost"])
        XCTAssertEqual(lines.map(\.isClock), [true, true, true, false, false])
        XCTAssertEqual(LakemedelRules.orderedSlots(["20:00", "Efter middag", "8:00", "20:00"]), ["08:00", "20:00", "Efter middag"])
    }

    func testAMedicineTakenWhenNeededIsNeverDueAndAFutureStartIsNot() {
        var future = med("f", "F", slots: ["08:00"]); future.startDay = "2026-12-05"
        let d = data([med("v", "V", asNeeded: true), future])
        XCTAssertTrue(LakemedelRules.dueToday(d, person: "", today: today).isEmpty)
        XCTAssertEqual(LakemedelRules.asNeededToday(d, person: "", today: today).map(\.medicineID), ["v"])
    }

    func testTickWordsAndMarks() {
        let m = med("a", "A", slots: ["08:00"])
        let at = LakemedelRules.moment(day: today, time: "08:12")
        XCTAssertEqual(LakemedelRules.statusWord(tick(m, "08:00", "tagit", at: at)), "Klar 08:12")
        XCTAssertEqual(LakemedelRules.statusWord(tick(m, "08:00", "senare")), "Senare")
        XCTAssertEqual(LakemedelRules.statusWord(tick(m, "08:00", "hoppat", why: "ont i magen")), "Hoppade över — ont i magen")
        XCTAssertEqual(LakemedelRules.statusWord(tick(m, "08:00", "hoppat")), "Hoppade över")
        XCTAssertEqual([LakemedelRules.mark(forStatus: "tagit"), LakemedelRules.mark(forStatus: "senare"), LakemedelRules.mark(forStatus: "hoppat")], [.done, .later, .skipped])
        XCTAssertEqual(Intake.id(medicine: "a", day: today, slot: "08:00"), tick(m, "08:00", "tagit").id)
        XCTAssertEqual(LakemedelRules.asNeededSlot(at: LakemedelRules.moment(day: today, time: "07:15")!), "vb-0715")
        XCTAssertEqual(LakemedelRules.momentWord("vb-0715"), "Vid behov 07:15")
    }

    /// "Ångra" removes a tick with a tombstone; ticking again later puts the SAME id back. The new tick must show, and win a merge in both directions.
    func testTickingAgainAfterUndoShowsAndSurvivesAMerge() {
        let m = med("a", "A", slots: ["08:00"])
        let t0 = Date(timeIntervalSince1970: 1_790_000_000)
        var first = tick(m, "08:00", "tagit"); first.meta.modifiedAt = t0
        var undone = first; undone.meta.deletedAt = t0.addingTimeInterval(60); undone.meta.modifiedAt = t0.addingTimeInterval(60)
        var again = tick(m, "08:00", "tagit"); again.meta.modifiedAt = t0.addingTimeInterval(120)
        var onePhone = data([m], intakes: [undone]); onePhone.intakes = mergeRecords(onePhone.intakes, [again])   // what put() does: same id, newer
        var otherPhone = data([m], intakes: [first])                                                           // has not heard of the undo yet
        XCTAssertEqual(LakemedelRules.dueToday(onePhone, person: "", today: today).first?.state, .taken)
        for merged in [AppData.merged(onePhone, otherPhone), AppData.merged(otherPhone, onePhone)] {
            XCTAssertEqual(merged.intakes.count, 1)
            XCTAssertFalse(merged.intakes[0].isRemoved, "the new tick survives the merge")
            XCTAssertEqual(LakemedelRules.dueToday(merged, person: "", today: today).first?.state, .taken)
        }
        // And the undo itself reaches the other phone.
        otherPhone = AppData.merged(otherPhone, data([m], intakes: [undone]))
        XCTAssertEqual(LakemedelRules.dueToday(otherPhone, person: "", today: today).first?.state, .open)
    }

    // MARK: prescriptions

    func testPrescriptionGoingOutOrWithoutWithdrawals() {
        XCTAssertNil(LakemedelRules.prescriptionNote(med("a", "A", valid: "2026-12-31"), today: today), "31 days is not yet")
        XCTAssertEqual(LakemedelRules.prescriptionNote(med("a", "A", valid: "2026-12-30"), today: today), .validUntil(day: "2026-12-30", daysLeft: 30))
        XCTAssertEqual(LakemedelRules.prescriptionNote(med("a", "A", valid: "2026-11-01"), today: today), .validUntil(day: "2026-11-01", daysLeft: -29))
        XCTAssertEqual(LakemedelRules.prescriptionNote(med("a", "A", withdrawals: 0, valid: "2027-06-01"), today: today), .noWithdrawals)
        XCTAssertNil(LakemedelRules.prescriptionNote(med("a", "A", inUse: false, withdrawals: 0), today: today), "a stopped medicine says nothing")
        XCTAssertEqual(LakemedelRules.prescriptionLine(Medicine(withdrawalsLeft: 2, validUntil: "2027-03-14")), "Uttag kvar: 2 · Giltig till 2027-03-14")
        XCTAssertEqual(LakemedelRules.prescriptionLine(Medicine(name: "Gammal")), "")
    }

    // MARK: the Today strip

    func testTheStripHasOneMedicineLinePerPersonAndTheRightPrescriptionWords() {
        let d = data([med("a", "A", slots: ["08:00"]), med("b", "B", slots: ["20:00"]), med("m", "M", slots: ["08:00"], person: Sample.maria),
                      med("r", "Exempeltablett", valid: "2026-12-10"), med("z", "Tom", withdrawals: 0)])
        let items = LakemedelRules.todayItems(d, person: "", today: today)
        XCTAssertEqual(items.filter { $0.kind == .medicine }.map(\.text).sorted(), ["1 läkemedel kvar att ta idag", "2 läkemedel kvar att ta idag"])
        XCTAssertEqual(items.filter { $0.kind == .medicine }.count, 2, "one per person, not one per medicine")
        XCTAssertEqual(items.first { $0.id == "med-rx-r" }?.text, "Recept på Exempeltablett giltigt till 2026-12-10")
        XCTAssertEqual(items.first { $0.id == "med-rx-z" }?.text, "Inga uttag kvar på Tom")
        XCTAssertTrue(items.allSatisfy { !$0.overdue && $0.module == "lakemedel" })
        XCTAssertTrue(LakemedelRules.todayItems(d, person: Sample.maria, today: today).allSatisfy { $0.personID == Sample.maria })
    }

    func testTheListCheckComesBeforeAVisitWhenTheListIsOld() {
        var d = data([med("a", "A")])
        let visit = TimelineEntry(id: "v", meta: Meta(personID: erik), day: "2026-12-02", kind: "lakarbesok", title: "Läkarbesök", status: "bokad")
        d.timeline = [visit]
        func texts() -> [String] { LakemedelRules.todayItems(d, person: erik, today: today).filter { $0.kind == .listCheck }.map(\.text) }
        XCTAssertEqual(texts(), ["Jämför läkemedelslistan inför besöket"], "never compared")
        d.people[0].medicineListCheckedDay = "2026-10-20"; XCTAssertEqual(texts().count, 1, "41 days ago")
        d.people[0].medicineListCheckedDay = "2026-11-02"; XCTAssertTrue(texts().isEmpty, "28 days ago is recent")
        d.people[0].medicineListCheckedDay = ""
        d.timeline[0].day = "2026-12-03"; XCTAssertTrue(texts().isEmpty, "three days ahead is too early")
        d.timeline[0].day = "2026-12-02"; d.timeline[0].kind = "massage"; XCTAssertTrue(texts().isEmpty, "a massage does not ask for the list")
        d.timeline[0].kind = "lakarbesok"; d.medicines[0].inUse = false; XCTAssertTrue(texts().isEmpty, "no medicine in use")
    }

    /// The evening summary says "Du har N saker i morgon": the daily medicine line and a far-off prescription must not make it fire every day.
    func testTheEveningSummaryIgnoresTheDailyMedicineLine() {
        let d = data([med("a", "A", slots: ["08:00"]), med("r", "R", valid: "2026-12-10")])
        XCTAssertFalse(Today.items(d, person: "", today: "2026-12-01").filter { $0.kind == .medicine || $0.kind == .prescription }.isEmpty, "they are on the strip")
        // The count is the same with and without them (other parts, like the quarterly form, may add their own lines).
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        XCTAssertEqual(Reminders.plan(d, now: now, time: "20:00")?.count, Reminders.plan(data([]), now: now, time: "20:00")?.count, "they do not make the summary fire")
    }

    // MARK: reminders, FASS, words, facts

    func testRemindersOnlyForTimeCriticalClockMoments() {
        var a = med("a", "A", slots: ["8:00", "Efter frukost", "20:00"]); a.timeCritical = true
        let b = med("b", "B", slots: ["09:00"])   // no reminder switched on
        var c = med("c", "C", slots: ["10:00"], inUse: false); c.timeCritical = true
        let r = LakemedelRules.reminders(data([a, b, c]))
        XCTAssertEqual(r.map(\.identifier), ["med-a-0800", "med-a-2000"])
        XCTAssertEqual(r.map(\.hour), [8, 20])
        XCTAssertEqual(LakemedelRules.reminderText, "Dags för din påminnelse")
    }

    func testTheFassLinkIsPercentEncoded() {
        XCTAssertEqual(LakemedelRules.fassURL("Alvedon")?.absoluteString, "https://fass.se/search?query=Alvedon")
        XCTAssertEqual(LakemedelRules.fassURL("  D-vitamin 20 µg ")?.absoluteString, "https://fass.se/search?query=D-vitamin%2020%20%C2%B5g")
        XCTAssertEqual(LakemedelRules.fassURL("A&B=C")?.absoluteString, "https://fass.se/search?query=A%26B%3DC")
        XCTAssertNil(LakemedelRules.fassURL("  "))
    }

    func testSortWordsAndTheOrderOfTheList() {
        XCTAssertEqual(MedicineKind.word("recept"), "Receptbelagt läkemedel")
        XCTAssertEqual(MedicineKind.word("kosttillskott"), "Kosttillskott")
        XCTAssertEqual(MedicineKind.word(""), "", "an old record shows no sort word")
        let d = data([med("1", "Zeta", kind: "kosttillskott"), med("2", "Beta"), med("3", "Alfa", kind: "recept"), med("4", "Aska", kind: "kosttillskott")])
        XCTAssertEqual(LakemedelRules.inUse(d, person: "").map(\.name), ["Alfa", "Aska", "Zeta", "Beta"], "by sort, then name; no sort last")
    }

    func testTheFactsCarrySourceAndDate() {
        let f = LakemedelFacts.shared
        for fact in f.facts { XCTAssertTrue(fact.url.hasPrefix("https://"), fact.key); XCTAssertEqual(fact.checked, "2026-11-30", fact.key); XCTAssertFalse(fact.sourceName.isEmpty, fact.key) }
        XCTAssertEqual(f.fact("gic")?.phone, "010-456 67 00", "exactly as 1177 prints it")
        XCTAssertTrue(f.fact("gic")?.text.contains("112") == true)
        XCTAssertEqual(f.fact("janusmed")?.note, "Appen kontrollerar inga krockar mellan läkemedel. Fråga läkare eller apotek.")
        XCTAssertEqual(f.fact("recept1177")?.sourceLine, "Källa: 1177: Se dina läkemedel och recept · kontrollerad 2026-11-30")
    }

    // MARK: the doctor's page and the sample

    func testTheDoctorsPageListsTheRealListAndKeepsTheOldLine() {
        var d = data([med("a", "Exempeltablett", slots: ["08:00"]), med("o", "Gammal", inUse: false)])
        d.medicines[0].strength = "10 mg"; d.medicines[0].dosage = "1 tablett"; d.medicines[0].reason = "mot högt blodtryck"; d.medicines[0].startDay = "2024-02-01"; d.medicines[0].prescriber = "Läkare A. Exempel"
        d.people[0].medicinesNow = "Desloratadin vid behov"
        let section = Summary.build(d, person: erik, today: today).sections[1]
        XCTAssertEqual(section.title, "Läkemedel just nu")
        XCTAssertEqual(section.lines.count, 2, "one medicine in use + the old typed line; the stopped one is not listed")
        XCTAssertEqual(section.lines[0].text, "Exempeltablett 10 mg")
        XCTAssertTrue(section.lines[0].detail.hasPrefix("Dos: 1 tablett · När: 08:00 · Varför: mot högt blodtryck · Start: 2024-02-01 · Skrivet av: Läkare A. Exempel"))
        XCTAssertEqual(section.lines[1].text, "Desloratadin vid behov")
        XCTAssertTrue(section.lines[1].detail.hasPrefix("Egen rad från förr"))
        d.people[0].medicinesNow = ""
        XCTAssertEqual(Summary.build(d, person: erik, today: today).sections[1].lines.count, 1, "no empty old line")
        d.medicines[0].inUse = false
        XCTAssertTrue(Summary.build(d, person: erik, today: today).sections[1].lines.isEmpty)
    }

    func testTheSampleHasWhatTheBriefAsksFor() {
        let d = AppData.sample
        let t = Day.today
        XCTAssertEqual(LakemedelRules.figure(d, person: Sample.erik), "3 används nu · 2 kvar idag")
        let lines = LakemedelRules.dueToday(d, person: Sample.erik, today: t)
        XCTAssertEqual(lines.map(\.slot), ["08:00", "20:00", "Efter frukost"])
        XCTAssertEqual(lines.map(\.state), [.taken, .open, .open])
        XCTAssertEqual(LakemedelRules.statusWord(lines[0].intake!), "Klar 08:12")
        XCTAssertEqual(LakemedelRules.prescriptionsSoon(d, person: Sample.erik, today: t).map(\.id), ["med_rx1"])
        XCTAssertEqual(d.medicines.first { $0.id == "med_rx1" }?.timeCritical, true)
        XCTAssertEqual(LakemedelRules.stopped(d, person: Sample.erik).first?.stopReason, "Besvären gick över")
        XCTAssertEqual(d.intakes.filter { $0.status == "hoppat" }.first?.why, "ont i magen")
        XCTAssertEqual(d.people.first { $0.id == Sample.erik }?.medicineListCheckedDay, Day.adding(t, days: -40))
        XCTAssertEqual(LakemedelRules.inUse(d, person: Sample.maria).map(\.name), ["Magnesium"])
        XCTAssertNotNil(d.medicines.first { $0.id == "med_deslo" }, "the old id still works")
    }
}

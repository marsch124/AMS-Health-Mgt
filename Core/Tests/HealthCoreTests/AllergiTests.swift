import XCTest
@testable import HealthCore

final class AllergiTests: XCTestCase {
    let today = "2026-12-01"
    func sample() -> AppData { var d = AppData(); d.people = Sample.make().people; Sample.addAllergier(to: &d, today: today); return d }

    func testOrderTypesAndEndedKeptApart() {
        let d = sample()
        XCTAssertEqual(AllergiRules.active(d, person: Sample.erik).map(\.id), ["al_geting", "al_pen", "al_bjork", "al_laktos", "al_jord"])   // anaphylaxis first, then type
        XCTAssertEqual(AllergiRules.ended(d, person: Sample.erik).map(\.id), ["al_kodein"])
        XCTAssertEqual(AllergiRules.byType(d, person: Sample.erik).map(\.type.key), ["allergi", "intolerans", "okant"])
        XCTAssertEqual(AllergiRules.onCard(d, person: Sample.erik).map(\.id), ["al_geting", "al_pen", "al_bjork", "al_jord"])   // an intolerance starts off the card
        XCTAssertFalse(AllergiRules.cardDefault(type: "biverkning")); XCTAssertTrue(AllergiRules.cardDefault(type: "allergi"))
        XCTAssertEqual(AllergiRules.title(d.allergies[0]), "Penicillin (penicilliner)")
        XCTAssertEqual(AllergiRules.certaintyLine(d.allergies[0]), "Bekräftad av vården · Exempel Allergimottagning · 2019")
        XCTAssertEqual(AllergiRules.reactionText(d.allergies[1]), "Anafylaxi · andnöd, svullnad i ansiktet")
        XCTAssertEqual(AllergiRules.figure(d, person: Sample.erik, today: today), "5 överkänsligheter")
        XCTAssertEqual(AllergiRules.figure(AppData(), person: "", today: today), "inget inskrivet än")
    }

    func testPenDatesAndTodayLine() {
        XCTAssertEqual(AllergiRules.lastGoodDay("2027-02"), "2027-02-28"); XCTAssertEqual(AllergiRules.lastGoodDay("2028-02"), "2028-02-29")
        XCTAssertEqual(AllergiRules.lastGoodDay("2027-03-15"), "2027-03-15"); XCTAssertNil(AllergiRules.lastGoodDay("mars")); XCTAssertNil(AllergiRules.lastGoodDay("2027-13"))
        XCTAssertTrue(AllergiRules.expiryIsValid("")); XCTAssertFalse(AllergiRules.expiryIsValid("2027"))
        let pen = RescuePen(id: "p", name: "Exempelpenna", expiry: "2027-03")
        XCTAssertEqual(AllergiRules.status(pen, today: "2027-02-28"), .good)
        XCTAssertEqual(AllergiRules.status(pen, today: "2027-03-01"), .soon)      // 30 days before the last good day
        XCTAssertEqual(AllergiRules.status(pen, today: "2027-03-31"), .soon)
        XCTAssertEqual(AllergiRules.status(pen, today: "2027-04-01"), .expired)
        XCTAssertEqual(AllergiRules.status(RescuePen(id: "q"), today: today), .unknown)
        XCTAssertEqual(AllergiRules.expiryText(pen, today: "2027-04-01"), "gick ut mars 2027")
        var d = sample()
        XCTAssertTrue(AllergiRules.todayItems(d, person: Sample.erik, today: today).isEmpty)
        d.pens[0].expiry = "2026-12"
        XCTAssertEqual(AllergiRules.figure(d, person: Sample.erik, today: today), "5 överkänsligheter · penna går ut snart")
        let items = Today.items(d, person: Sample.erik, today: today).filter { $0.kind == .penExpiry }
        XCTAssertEqual(items.map(\.text), ["Exempelpenna 300 mikrogram · går ut december 2026"]); XCTAssertEqual(items.first?.overdue, false)
        d.pens[0].expiry = "2026-11"
        XCTAssertEqual(AllergiRules.todayItems(d, person: Sample.erik, today: today).first?.overdue, true)
    }

    func testCardOrderEmptyWordsAndNoCount() {
        let d = sample()
        let c = AllergiRules.card(d, person: Sample.erik, today: today)
        XCTAssertEqual(c.bornLine, "född 1968-04-12 · 58 år"); XCTAssertEqual(c.personnummer, "")           // off unless switched on
        XCTAssertEqual(c.allergies.first?.line, "Getingstick — allergi — andnöd, svullnad i ansiktet — bekräftad av vården"); XCTAssertEqual(c.allergies.first?.anaphylaxis, true)
        XCTAssertEqual(c.pens, ["Exempelpenna 300 mikrogram · förvaras: röda väskan i hallen"])            // never how many
        XCTAssertTrue(c.hasPlan); XCTAssertEqual(c.thinners.map(\.text), ["Exempelxaban 5 mg"]); XCTAssertEqual(c.bloodLine, "A RhD positiv · enligt blodgivarkort")
        let text = AllergiRules.cardText(c)
        XCTAssertTrue(text[2].hasPrefix("Överkänslighet: ANAFYLAXI: Getingstick")); XCTAssertEqual(text.last, "Blodgrupp: A RhD positiv · enligt blodgivarkort")
        XCTAssertFalse(text.joined().contains("Vid getingstick"))                                             // the plan's text never leaves the lock
        let m = AllergiRules.card(d, person: Sample.maria, today: today)
        XCTAssertEqual(AllergiRules.allergiesText(m), "Katt — allergi — nysningar — misstänkt; Inga kända läkemedelsallergier")
        var blank = AppData(); blank.people = [Person(id: "x", name: "Ny Person")]
        let b = AllergiRules.card(blank, person: "x", today: today)
        // A card that holds only medicines has not been set up: no button on the lock page (every card right after the update).
        var onlyMeds = blank; onlyMeds.medicines = [Medicine(id: "m", meta: Meta(personID: "x"), name: "Exempeltablett", inUse: true)]
        XCTAssertFalse(AllergiRules.card(onlyMeds, person: "x", today: today).hasOwnContent)
        XCTAssertTrue(NodkortLayout.lockPeople(onlyMeds, fileReady: true, today: today).isEmpty)
        XCTAssertEqual(NodkortLayout.lockPeople(d, fileReady: true, today: today).count, 2); XCTAssertTrue(NodkortLayout.lockPeople(d, fileReady: false).isEmpty)
        XCTAssertTrue(b.isBlank); XCTAssertEqual(AllergiRules.allergiesText(b), "Ej ifyllt"); XCTAssertEqual(AllergiRules.notFilledCount(b), 5)
        // "Inga kända läkemedelsallergier" gives way as soon as a medicine entry exists.
        var d2 = d; d2.people[0].noKnownDrugAllergies = true
        XCTAssertFalse(AllergiRules.card(d2, person: Sample.erik, today: today).noKnownDrugAllergies)
    }

    func testMedicalIDPrintFollowsTheCardOnly() {
        var d = sample()
        XCTAssertEqual(AllergiRules.medicalIDState(d, person: Sample.erik), .never)
        d.people[0] = AllergiRules.markedInLine(d.people[0], data: d, today: today)
        XCTAssertEqual(AllergiRules.medicalIDState(d, person: Sample.erik), .inLine(day: today))
        // A save that does not change what the card says (a note, an entry that is off the card, another day) changes nothing.
        d.allergies[1].note = "ny anteckning"; d.allergies[4].reaction = "gaser"; d.people[0].meta.modifiedAt = Date()
        XCTAssertEqual(AllergiRules.print(AllergiRules.card(d, person: Sample.erik, today: "2027-06-01")), d.people[0].medicalIDPrint)
        d.allergies[3].onCard = false
        XCTAssertEqual(AllergiRules.medicalIDState(d, person: Sample.erik), .changed(since: today))
        XCTAssertEqual(AllergiRules.medicalIDLine(.changed(since: today)), "Nödkortet har ändrats sedan 2026-12-01")
        let f = AllergiRules.medicalIDFields(AllergiRules.card(d, person: Sample.erik, today: today), facts: .fallback)
        XCTAssertEqual(f.map(\.key), ["conditions", "notes", "allergies", "medicines", "blood", "language", "contacts"])
        XCTAssertEqual(f[3].text, "Exempelxaban 5 mg (blodförtunnande)"); XCTAssertEqual(f[4].text, "A RhD positiv"); XCTAssertFalse(f[6].copyable)
    }

    func testSummaryListsTheListAndKeepsTheOldLine() {
        let d = Sample.make()
        let s = Summary.attention(d, d.person(Sample.erik))
        XCTAssertEqual(s.lines.first?.text, "Getingstick — allergi — Anafylaxi · andnöd, svullnad i ansiktet")
        XCTAssertTrue(s.lines.last?.detail.hasPrefix(Summary.oldLineLabel) ?? false)
        XCTAssertFalse(s.lines.contains { $0.text.contains("Kodein") })                                       // ended ones are history
    }

    func testFormatSixRoundTripAndMerge() throws {
        let d = sample()
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 6)
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.allergies, d.allergies); XCTAssertEqual(back.pens, d.pens); XCTAssertEqual(back.people[0].emergencyContacts.count, 2)
        XCTAssertEqual(back.counts["allergies"], 7); XCTAssertEqual(AppData.merged(AppData(), d).pens.count, 1)
        XCTAssertFalse(d.holdsNothing)
        // A file from before 0.9 reads with the card open and nothing filled in.
        let old = try JSONDecoder.app.decode(Person.self, from: Data(#"{"id":"p","name":"Gammal"}"#.utf8))
        XCTAssertTrue(old.cardOpen); XCTAssertFalse(old.cardPersonnummer); XCTAssertEqual(old.medicalIDDay, "")
    }
}

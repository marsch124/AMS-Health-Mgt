import XCTest
@testable import HealthCore

final class NodkortTests: XCTestCase {
    let today = "2026-12-01"
    func sample() -> AppData { var d = AppData(); d.people = Sample.make().people; Sample.addAllergier(to: &d, today: today); return d }

    func testSmallCardsInTheCrewsOrderWithoutCountOrDate() {
        let c = AllergiRules.card(sample(), person: Sample.erik, today: today)
        let boxes = NodkortLayout.boxes(c)
        XCTAssertEqual(boxes.map(\.key), ["pen", "conditions", "thinners", "medicines", "implants", "important", "contacts", "blood"])
        XCTAssertEqual(boxes[0].items.map(\.main), ["Ja · Exempelpenna 300 mikrogram · förvaras: röda väskan i hallen", EmergencyCard.planLine])
        XCTAssertFalse(boxes[0].items.contains { $0.main.contains("2 st") || $0.main.contains("går ut") })   // never how many, never the date
        XCTAssertEqual(boxes[3].items.map(\.main), ["Bara det blodförtunnande ovan"])
        XCTAssertEqual(boxes[6].items.first, NodkortItem(main: "Maria Testsson", detail: "maka", phone: "070-555 01 23", bold: true))
        XCTAssertEqual(boxes.last?.items.first?.main, "A RhD positiv"); XCTAssertEqual(boxes.last?.items.first?.detail, "enligt blodgivarkort")
        XCTAssertEqual(NodkortLayout.headLines(c), ["född 1968-04-12 · 58 år", "Språk: svenska"])
        XCTAssertEqual(NodkortLayout.allergyDetail(c.allergies[0]), "allergi · andnöd, svullnad i ansiktet · bekräftad av vården")
        // Maria: what she has not filled in says "Ej ifyllt"; optional cards are left out.
        let m = NodkortLayout.boxes(AllergiRules.card(sample(), person: Sample.maria, today: today))
        XCTAssertEqual(m.map(\.key), ["pen", "conditions", "medicines", "implants", "contacts"])
        XCTAssertEqual(m[0].items, [NodkortItem(main: EmergencyCard.notFilled, grey: true)])
        // Two columns keep the order and end near the same height.
        let cols = NodkortLayout.columns(boxes)
        XCTAssertEqual((cols.left + cols.right).map(\.key), boxes.map(\.key))
        XCTAssertFalse(cols.left.isEmpty); XCTAssertFalse(cols.right.isEmpty)
    }

    func testLockPageButtonsAndPhoneLinks() {
        var d = sample()
        XCTAssertEqual(NodkortLayout.lockPeople(d, fileReady: true, today: today).map(\.id), [Sample.erik, Sample.maria])
        XCTAssertTrue(NodkortLayout.lockPeople(d, fileReady: false, today: today).isEmpty)      // never before the file is read
        if let i = d.people.firstIndex(where: { $0.id == Sample.maria }) { d.people[i].cardOpen = false }
        XCTAssertEqual(NodkortLayout.lockPeople(d, fileReady: true, today: today).map(\.id), [Sample.erik])
        var blank = AppData(); blank.people = [Person(id: "p1", name: "Exempel Person", born: "1970-01-01")]
        XCTAssertTrue(NodkortLayout.lockPeople(blank, fileReady: true, today: today).isEmpty)     // a blank card gets no button
        XCTAssertEqual(NodkortLayout.phoneURL("070-555 01 23")?.absoluteString, "tel:0705550123")
        XCTAssertEqual(NodkortLayout.phoneURL("+46 70 555 01 23")?.absoluteString, "tel:+46705550123")
        XCTAssertNil(NodkortLayout.phoneURL("ring Jonas"))
    }
}

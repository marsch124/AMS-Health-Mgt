import XCTest
@testable import HealthCore

/// 0.11 Kvitto — one small test per rule. Invented receipts only.
final class KvittoTests: XCTestCase {
    /// A receipt as Vision hands it: rows top to bottom, label left, amount right (origin bottom-left).
    private func receipt(_ rows: [(String, String?)]) -> [TextBox] {
        var out: [TextBox] = []
        for (i, r) in rows.enumerated() {
            let y = 0.95 - Double(i) * 0.04
            out.append(TextBox(r.0, x: 0.05, y: y, w: 0.5, h: 0.02))
            if let a = r.1 { out.append(TextBox(a, x: 0.75, y: y, w: 0.2, h: 0.02)) }
        }
        return out
    }

    func testPharmacyReceiptIsReadAndSplit() {
        let r = ReceiptParser.parse(receipt([
            ("Apotek Hjärtat Testgatan", nil), ("2026-11-28 14:02", nil), ("Recept", nil),
            ("Omeprazol 20 mg 56 st", "125,00"), ("Receptfritt", nil), ("Alvedon 500 mg 20 st", "39,90"),
            ("Att betala", "164,90"), ("Ackumulerat belopp högkostnadsskydd", "1 240,00"), ("Moms 12%", "17,67"),
        ]))
        XCTAssertEqual(r.place, "Apotek Hjärtat"); XCTAssertEqual(r.day, "2026-11-28"); XCTAssertEqual(r.kind, "apotek")
        XCTAssertEqual(r.total, 164.9); XCTAssertEqual(r.pharmacyTotal, 1240)
        XCTAssertEqual(r.lines.map(\.type), ["recept", "handkop"]); XCTAssertEqual(r.prescriptionSum, 125)
        XCTAssertTrue(r.sure)
        XCTAssertNotNil(r.spots["total"]); XCTAssertLessThan(r.spots["place"]!.y, r.spots["total"]!.y, "spots are origin top-left")
    }

    func testAmountsAndDays() {
        XCTAssertEqual(ReceiptParser.amount(in: "Totalt 1 250,00 kr"), 1250)
        XCTAssertEqual(ReceiptParser.amount(in: "Summa 189.50"), 189.5)
        XCTAssertEqual(ReceiptParser.amount(in: "Patientavgift 200:-"), 200)
        XCTAssertNil(ReceiptParser.amount(in: "Omeprazol 56 st"))
        XCTAssertEqual(ReceiptParser.day(in: "Datum 28.11.2026"), "2026-11-28")
        XCTAssertEqual(ReceiptParser.day(in: "26-11-28 14:02"), "2026-11-28")
        XCTAssertNil(ReceiptParser.day(in: "2026-13-40"))
    }

    func testKvarTillFrikortBecomesTheRunningTotal() {
        let r = ReceiptParser.parse(receipt([("Kronans Apotek", nil), ("2026-11-28", nil), ("Totalt", "50,00"), ("Kvar till frikort", "800,00")]))
        XCTAssertEqual(r.pharmacyTotal, KostnaderFacts.shared.ceiling(.lakemedel).ceiling - 800)
    }

    func testDentalReceipt() {
        let r = ReceiptParser.parse(receipt([("Tandkliniken Exempel", nil), ("2026-10-02", nil), ("Pris", "1 150,00"), ("Referenspris", "1 050,00"),
                                            ("Tandvårdsstöd", "0,00"), ("Att betala", "1 150,00")]))
        XCTAssertEqual(r.price, 1150); XCTAssertEqual(r.referencePrice, 1050); XCTAssertEqual(r.support, 0); XCTAssertEqual(r.kind, "annat")
    }

    func testOnlyPrescriptionRowsCount() {
        var p = Payment(meta: Meta(personID: "a"), day: "2026-11-28", kind: "apotek", amount: 164.9,
                        lines: [PaymentLine(text: "Omeprazol", amount: 125, type: "recept"), PaymentLine(text: "Alvedon", amount: 39.9, type: "handkop")])
        XCTAssertEqual(KvittoRules.countedAmount(p), 125)
        var d = AppData(); d.payments = [p]
        let item = KostnaderRules.items(d, person: "a", today: "2026-12-01")[0]
        XCTAssertEqual(item.amount, 164.9); XCTAssertEqual(item.countingAmount, 125)
        XCTAssertEqual(KostnaderRules.periods([item], kind: .lakemedel)[0].paid, 125)
        p.counts = "ja"; XCTAssertEqual(KvittoRules.countedAmount(p), 164.9, "the person's own Ja wins")
        p.lines = p.lines.map { var l = $0; l.type = "handkop"; return l }; p.counts = ""
        d.payments = [p]
        XCTAssertNil(KostnaderRules.items(d, person: "a", today: "2026-12-01")[0].counter, "all over the counter = does not count")
    }

    func testMedicineMatchAndWithdrawals() {
        let m = Medicine(meta: Meta(personID: "a"), name: "Omeprazol", withdrawalsLeft: 2)
        XCTAssertEqual(KvittoRules.matchMedicine("Omeprazol Krka 20 mg 56 st", in: [m]), m.id)
        XCTAssertNil(KvittoRules.matchMedicine("Alvedon 500 mg", in: [m]))
        var p = Payment(meta: Meta(personID: "a"), day: "2026-11-28", kind: "apotek", amount: 125, lines: [PaymentLine(text: "Omeprazol", amount: 125, type: "recept", medicineID: m.id)])
        XCTAssertEqual(KvittoRules.withdrawals(for: p, medicines: [m]).map(\.left), [1])
        p.withdrawalsTaken = [m.id]
        XCTAssertTrue(KvittoRules.withdrawals(for: p, medicines: [m]).isEmpty, "an edit never takes a second withdrawal")
    }

    func testDuplicateAndFileTitle() {
        let a = Payment(meta: Meta(personID: "a"), day: "2026-11-28", amount: 164.9, place: "Apotek Hjärtat")
        var d = AppData(); d.payments = [a]
        let b = Payment(meta: Meta(personID: "a"), day: "2026-11-28", amount: 165.2, place: "apotek hjärtat")
        XCTAssertEqual(KvittoRules.duplicate(of: b, in: d)?.id, a.id)
        XCTAssertNil(KvittoRules.duplicate(of: Payment(meta: Meta(personID: "b"), day: "2026-11-28", amount: 164.9), in: d))
        XCTAssertEqual(KvittoRules.fileTitle(day: "2026-12-01", place: "Apotek Hjärtat", amount: 245), "2026-12-01 Apotek Hjärtat 245 kr")
    }

    func testPharmacyCheck() {
        XCTAssertNil(KvittoRules.pharmacyCheck(printed: 1240.5, app: 1240))
        XCTAssertTrue(KvittoRules.pharmacyCheck(printed: 1240, app: 1100)!.hasPrefix("Apoteket har räknat 1"))
        XCTAssertNil(KvittoRules.pharmacyCheck(printed: nil, app: 1100))
    }

    func testClaudeReplyIsCheckedAgain() throws {
        let json = #"{"day":"2026-02-30","place":"Apoteket","isPharmacy":true,"total":{"amount":99.5,"spot":{"x":0.1,"y":0.8,"w":0.5,"h":0.03}},"lines":[{"text":"Ipren","amount":99.5,"type":"handkop","spot":{"x":0.1,"y":0.5,"w":0.5,"h":0.03}}]}"#
        let r = try ReceiptReply.parse(json)
        XCTAssertEqual(r.day, "", "an impossible day is left blank"); XCTAssertEqual(r.total, 99.5); XCTAssertEqual(r.readBy, "claude")
        XCTAssertEqual(r.lines.first?.type, "handkop"); XCTAssertThrowsError(try ReceiptReply.parse("nonsense"))
    }

    func testReimbursementItems() {
        var d = AppData()
        d.payments = [Payment(meta: Meta(personID: "a"), day: "2026-03-01", kind: "annat", amount: 500, paperIDs: ["p1"]),
                      Payment(meta: Meta(personID: "a"), day: "2025-03-01", kind: "annat", amount: 300)]
        let items = ReimbursementRules.items(d, person: "a", from: "2026-01-01", to: "2026-12-31", categories: [], today: "2026-12-01")
        XCTAssertEqual(items.count, 1); XCTAssertEqual(ReimbursementRules.paperIDs(of: items[0], in: d), ["p1"])
        XCTAssertTrue(ReimbursementRules.heading(items, from: "2026-01-01", to: "2026-12-31").hasPrefix("1 kostnad · 500 kr"))
    }

    func testOldPaymentStillReads() throws {
        let json = #"{"id":"pay-1","day":"2026-11-01","kind":"apotek","amount":100}"#
        let p = try JSONDecoder().decode(Payment.self, from: Data(json.utf8))
        XCTAssertTrue(p.lines.isEmpty); XCTAssertEqual(p.readBy, ""); XCTAssertGreaterThanOrEqual(AppData.currentFormat, 8)
    }

    func testSplitOfferAndCountsFooter() {
        XCTAssertFalse(KvittoRules.splitOffer(pages: 1)); XCTAssertTrue(KvittoRules.splitOffer(pages: 3))
        XCTAssertEqual(KvittoRules.splitLine(pages: 3), "PDF med 3 sidor — läst som ett kvitto.")
        XCTAssertEqual(KvittoRules.splitButton(pages: 3), "Dela upp i 3 kvitton")
        XCTAssertTrue(KvittoRules.countsFooter(kind: "apotek", counts: "").hasPrefix("Enligt typ räknas ett apoteksköp"))
        XCTAssertTrue(KvittoRules.countsFooter(kind: "apotek", counts: "ja").hasPrefix("Appen räknar ungefär."))
    }
}

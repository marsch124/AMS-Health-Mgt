import XCTest
@testable import HealthCore

final class ModelTests: XCTestCase {
    func testNewestChangeWinsAndNothingIsLost() {
        let t0 = Date(timeIntervalSince1970: 1_000), t1 = Date(timeIntervalSince1970: 2_000)
        var a = AppData(), b = AppData()
        var dose = VaccineDose(id: "d1", meta: Meta(personID: "p1", now: t0), product: "FSME-Immun", day: "2022-06-30", doseNumber: 1)
        a.doses = [dose, VaccineDose(id: "onlyA", meta: Meta(now: t0), product: "Shingrix")]
        dose.doseNumber = 2; dose.meta.modifiedAt = t1
        b.doses = [dose, VaccineDose(id: "onlyB", meta: Meta(now: t0), product: "Comirnaty")]
        let m = AppData.merged(a, b), back = AppData.merged(b, a)
        XCTAssertEqual(m.doses.first { $0.id == "d1" }?.doseNumber, 2)
        XCTAssertEqual(Set(m.doses.map(\.id)), ["d1", "onlyA", "onlyB"])
        XCTAssertEqual(Set(back.doses.map(\.id)), Set(m.doses.map(\.id)))
        XCTAssertEqual(back.doses.first { $0.id == "d1" }?.doseNumber, 2)
    }

    func testARemovedRecordStaysRemovedAfterMerge() {
        let t0 = Date(timeIntervalSince1970: 1_000), t1 = Date(timeIntervalSince1970: 2_000)
        var a = AppData(), b = AppData()
        let lab = LabValue(id: "l1", meta: Meta(personID: "p1", now: t0), analysis: "B-HbA1c", printed: "36", number: 36, unit: "mmol/mol")
        a.labs = [lab]
        var gone = lab; gone.meta.deletedAt = t1; gone.meta.modifiedAt = t1
        b.labs = [gone]
        XCTAssertTrue(AppData.merged(a, b).labs(for: "p1").isEmpty)
        XCTAssertEqual(AppData.merged(a, b).labs.count, 1, "the tombstone is kept so the removal reaches other devices")
    }

    func testAnOlderFileWithMissingKeysStillReads() throws {
        let old = #"{"doses":[{"id":"d1","product":"Twinrix"}],"labs":[{"id":"l1","analysis":"P-Kolesterol","unknownFutureKey":7}],"somethingNew":[1,2]}"#
        let d = try JSONDecoder.app.decode(AppData.self, from: Data(old.utf8))
        XCTAssertEqual(d.doses.first?.product, "Twinrix")
        XCTAssertEqual(d.doses.first?.given, true)
        XCTAssertEqual(d.labs.first?.analysis, "P-Kolesterol")
        XCTAssertEqual(d.settings.lockMinutes, 5)
        XCTAssertEqual(d.format, 0)
    }

    func testAFileRoundTripsUnchanged() throws {
        var d = AppData()
        d.people = [Person(id: "p1", name: "Erik Testsson", born: "1968-04-12", sex: "man")]
        d.labs = [LabValue(id: "l1", meta: Meta(personID: "p1", provenance: .documentUnconfirmed, source: SourceRef(paperID: "x", page: 2, x: 0.1, y: 0.2, w: 0.3, h: 0.05, printed: "0,5"), now: Date(timeIntervalSince1970: 1_700_000_000)),
                           analysis: "S-TSH", printed: "0,5", number: 0.5, unit: "mIE/L", rangePrinted: "0,4–4,0", rangeLow: 0.4, rangeHigh: 4.0, sampleDay: "2025-03-12")]
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.labs, d.labs)
        XCTAssertEqual(back.people.first?.name, "Erik Testsson")
        XCTAssertEqual(back.counts, d.counts)
    }

    func testALabValueIsJudgedAgainstTheLabsOwnRangeOnly() {
        func v(_ n: Double?, _ cmp: String = "", lo: Double? = nil, hi: Double? = nil) -> LabValue.Position {
            LabValue(printed: "", number: n, comparator: cmp, rangeLow: lo, rangeHigh: hi).position
        }
        XCTAssertEqual(v(5.2, lo: 3.5, hi: 5.0), .over)
        XCTAssertEqual(v(3.0, lo: 3.5, hi: 5.0), .under)
        XCTAssertEqual(v(4.0, lo: 3.5, hi: 5.0), .within)
        XCTAssertEqual(v(4.0), .unknown, "no range printed = no judgement")
        XCTAssertEqual(v(5, "<", hi: 5), .within, "CRP <5 with range <5 is within")
        XCTAssertEqual(v(5, "<", hi: 3), .unknown, "<5 against an upper limit of 3 cannot be judged")
        XCTAssertEqual(v(nil, lo: 1, hi: 2), .unknown)
    }

    func testDaysAsText() {
        XCTAssertTrue(Day.isExact("2026-11-30")); XCTAssertFalse(Day.isExact("2019-06")); XCTAssertTrue(Day.isValid("2019"))
        XCTAssertFalse(Day.isValid("2026-13-40")); XCTAssertFalse(Day.isValid("i våras"))
        XCTAssertEqual(Day.days(from: "2026-11-30", to: "2026-12-30"), 30)
        XCTAssertEqual(Day.adding("2024-02-29", years: 1), "2025-02-28")
        XCTAssertEqual(Day.adding("2022-06-30", months: 3), "2022-09-30")
        XCTAssertEqual(Day.age(born: "1968-04-12", on: "2026-04-11"), 57)
        XCTAssertEqual(Day.age(born: "1968-04-12", on: "2026-04-12"), 58)
        XCTAssertEqual(Day.shown("2019-06"), "juni 2019"); XCTAssertEqual(Day.shown("2026-11-30"), "2026-11-30")
    }

    func testTheChangeLogSaysWhatChangedAndCanPutAVersionBack() {
        let before = VaccineDose(id: "d1", meta: Meta(personID: "p1"), product: "FSME-Immun", day: "2022-06-30", doseNumber: 1, batch: "VNR1A23")
        var after = before; after.day = "2022-07-01"; after.batch = "VNR1A28"; after.meta.modifiedAt = Date()
        let line = ChangeLog.line(before: before, after: after, by: "Erik", device: "Eriks Mac")
        XCTAssertEqual(line?.action, "ändrad")
        XCTAssertEqual(line?.changes, ["batch: VNR1A23 → VNR1A28", "day: 2022-06-30 → 2022-07-01"])
        XCTAssertEqual(ChangeLog.restore(VaccineDose.self, from: line!, useBefore: true)?.day, "2022-06-30")
        XCTAssertNil(ChangeLog.line(before: before, after: before, by: "Erik", device: "Eriks Mac"), "no change, no line")
        XCTAssertEqual(ChangeLog.line(before: nil, after: before, by: "Erik", device: "x")?.action, "ny")
        var gone = before; gone.meta.deletedAt = Date()
        XCTAssertEqual(ChangeLog.line(before: before, after: gone, by: "Erik", device: "x")?.action, "borttagen")
        XCTAssertEqual(ChangeLog.fileName(device: "Erik's iPhone", at: Day.date("2026-11-30")!), "Erik-s iPhone 2026-11.jsonl")
    }
}

/// Safety review D4 and W1: a damaged entry is never dropped or replaced by defaults, and ties are settled the same way on every device.
final class SafeReadingTests: XCTestCase {
    func testOneDamagedEntryDoesNotEmptyTheListAndIsWrittenBackUntouched() throws {
        let file = #"{"doses":[{"id":"d1","product":"Twinrix","meta":{"personID":"p1"}},null,{"product":"no id"},{"id":"d3","product":"Shingrix","doseNumber":"two"},{"id":"d4","product":"Comirnaty"}],"labs":"not a list"}"#
        let d = try JSONDecoder.app.decode(AppData.self, from: Data(file.utf8))
        XCTAssertEqual(d.doses.map(\.id), ["d1", "d4"], "the readable doses stay")
        XCTAssertEqual(d.unreadable["doses"]?.count, 2, "the one without an id and the one with a wrong kind of value are kept as they are")
        XCTAssertEqual(d.unreadable["labs"]?.count, 1)
        XCTAssertEqual(d.unreadableCount, 3)
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.doses.map(\.id), ["d1", "d4"])
        XCTAssertEqual(back.unreadable, d.unreadable, "written back and read again: still there, unchanged")
        let text = String(data: try JSONEncoder.app.encode(d), encoding: .utf8)!
        XCTAssertTrue(text.contains("no id") && text.contains("Shingrix") && text.contains("not a list"))
    }

    func testAnEntryWithoutBookkeepingNeverWinsAMergeAndNeverMovesToBoth() throws {
        let old = try JSONDecoder.app.decode(AppData.self, from: Data(#"{"doses":[{"id":"d1","product":"From an old file"}]}"#.utf8))
        XCTAssertEqual(old.doses[0].meta.modifiedAt, .distantPast)
        var mine = AppData(); mine.doses = [VaccineDose(id: "d1", meta: Meta(personID: "p1"), product: "Mine")]
        XCTAssertEqual(AppData.merged(mine, old).doses[0].product, "Mine")
        XCTAssertEqual(AppData.merged(old, mine).doses[0].product, "Mine")
        XCTAssertThrowsError(try JSONDecoder.app.decode(VaccineDose.self, from: Data(#"{"id":"d1","meta":"broken"}"#.utf8)), "a broken meta makes the entry unreadable, not shared")
    }

    func testUnreadableEntriesSurviveAMergeFromEitherSide() throws {
        let a = try JSONDecoder.app.decode(AppData.self, from: Data(#"{"doses":[{"product":"x"}]}"#.utf8))
        let b = try JSONDecoder.app.decode(AppData.self, from: Data(#"{"doses":[{"product":"x"},{"product":"y"}]}"#.utf8))
        XCTAssertEqual(AppData.merged(a, b).unreadable["doses"]?.count, 2)
        XCTAssertEqual(AppData.merged(b, a).unreadable["doses"]?.count, 2)
        XCTAssertEqual(AppData.merged(AppData(), a).unreadableCount, 1)
    }

    func testTwoVersionsWithTheSameTimeEndUpTheSameOnEveryDevice() {
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        var a = AppData(), b = AppData()
        a.doses = [VaccineDose(id: "d1", meta: Meta(now: t), product: "Encepur")]
        b.doses = [VaccineDose(id: "d1", meta: Meta(now: t), product: "FSME-Immun")]
        XCTAssertEqual(AppData.merged(a, b).doses[0].product, AppData.merged(b, a).doses[0].product)
    }

    func testMomentsKeepTheirMillisecondsAndComeBackEqual() throws {
        let m = Date(timeIntervalSince1970: 1_800_000_000.123456).toMillisecond
        var d = AppData(); d.doses = [VaccineDose(id: "d1", meta: Meta(now: m), product: "x")]
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.doses[0].meta.modifiedAt, m)
        XCTAssertEqual(back, d, "what is read back equals what was in memory — the proof of a safety copy depends on it")
        let older = try JSONDecoder.app.decode(Meta.self, from: Data(#"{"modifiedAt":"2026-11-30T09:00:00Z"}"#.utf8))
        XCTAssertEqual(older.modifiedAt, Date(timeIntervalSince1970: 1_796_029_200), "a file from before, without parts of a second, still reads")
    }
}

extension SafeReadingTests {
    func testOneOddSettingNeverMakesTheWholeFileUnreadable() throws {
        let file = #"{"format":1,"settings":{"lockMinutes":"five","summaryTime":7,"boosterNoticeDays":14},"savedAt":"yesterday","erasedPersonIDs":["p9",3],"doses":[{"id":"d1","product":"Twinrix"}]}"#
        let d = try JSONDecoder.app.decode(AppData.self, from: Data(file.utf8))
        XCTAssertEqual(d.doses.count, 1, "the health records are read")
        XCTAssertEqual(d.settings.lockMinutes, 5); XCTAssertEqual(d.settings.summaryTime, "20:00"); XCTAssertEqual(d.settings.boosterNoticeDays, 14)
        XCTAssertEqual(d.erasedPersonIDs, ["p9"])
        XCTAssertThrowsError(try JSONDecoder.app.decode(AppData.self, from: Data(#"{"format":"one"}"#.utf8)), "only an unreadable format number stops the reading")
    }
}

extension SafeReadingTests {
    func testEveryMillisecondStampReadsBackExactlyEqual() throws {
        struct Box: Codable, Equatable { var at: Date }
        var wrong = 0
        let start = Date(timeIntervalSince1970: 1_796_029_200)
        for i in 0..<3000 {
            let m = start.addingTimeInterval(Double(i) * 0.001 + (i % 7 == 0 ? 0.0004 : 0)).toMillisecond
            let back = try JSONDecoder.app.decode(Box.self, from: JSONEncoder.app.encode(Box(at: m)))
            if back.at != m { wrong += 1 }
        }
        XCTAssertEqual(wrong, 0, "a record read back from the file must equal the one in memory, for every millisecond")
        for odd in [Date.distantPast, Date(timeIntervalSince1970: 0), Date(timeIntervalSince1970: -1234.567).toMillisecond, Date(timeIntervalSince1970: 4_102_444_800.999).toMillisecond] {
            XCTAssertEqual(try JSONDecoder.app.decode(Box.self, from: JSONEncoder.app.encode(Box(at: odd))).at, odd.toMillisecond)
        }
        XCTAssertEqual(Moment.text(Date(timeIntervalSince1970: 1_796_029_200.163)), "2026-11-30T09:00:00.163Z")
    }

    func testAnEntryThatCannotEvenBeKeptMakesTheFileDamagedNotShorter() {
        let file = #"{"format":1,"doses":[{"id":"d1","product":"a"},{"x":1e400},{"id":"d2","product":"b"}]}"#
        XCTAssertThrowsError(try JSONDecoder.app.decode(AppData.self, from: Data(file.utf8)), "never read as a list that silently lost d2")
    }

    func testAnErasedPersonsUnreadableEntriesAreDroppedToo() throws {
        let file = #"{"format":1,"erasedPersonIDs":["p2"],"doses":[{"id":"x1","meta":{"personID":"p2"},"doseNumber":"two","product":"Shingrix"},{"id":"x2","meta":{"personID":"p1"},"doseNumber":"two","product":"Kept"}]}"#
        let d = try JSONDecoder.app.decode(AppData.self, from: Data(file.utf8))
        XCTAssertEqual(d.unreadableCount, 2)
        let e = DataGuard.enforceErased(d)
        XCTAssertTrue(e.changed); XCTAssertEqual(e.data.unreadableCount, 1)
        let text = String(data: try JSONEncoder.app.encode(e.data), encoding: .utf8)!
        XCTAssertFalse(text.contains("Shingrix")); XCTAssertTrue(text.contains("Kept"))
    }

    func testADraggedBandTakesTheTargetsPlaceAndStaysInItsGroup() {
        let order = Modules.all.map(\.key)
        // From above: "arenden" dropped on "kroppsvard" lands just under it.
        XCTAssertEqual(Array(Modules.moved(order, dragged: "arenden", onto: "kroppsvard").prefix(3)), ["vaccin", "kroppsvard", "arenden"])
        // From below: "livslangd" dropped on "arenden" lands just over it.
        XCTAssertEqual(Modules.moved(order, dragged: "livslangd", onto: "arenden").first, "livslangd")
        // A big band never moves into the small ones, and a band dropped on itself changes nothing.
        XCTAssertEqual(Modules.moved(order, dragged: "vaccin", onto: "dokument"), order)
        XCTAssertEqual(Modules.moved(order, dragged: "vaccin", onto: "vaccin"), order)
    }
}

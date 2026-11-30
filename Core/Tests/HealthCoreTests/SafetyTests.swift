import XCTest
@testable import HealthCore

/// The safety fixes from Docs/research/safety-review-1.md. Invented values only ("19680412-XXXX" style, Testsson).
final class SafetyTests: XCTestCase {
    // A personnummer that passes the check digit, invented: 680412 + 1236 (Luhn-valid).
    private let pnr = "19680412-1236"

    // MARK: L3 — masking fails closed and hides more

    func testAPageWithAlmostNoTextIsNotReadable() {
        XCTAssertFalse(Masking.pageReadable([]))
        XCTAssertFalse(Masking.pageReadable([TextBox("Sida 1"), TextBox("~ ~")]))
        XCTAssertFalse(Masking.pageReadable([TextBox("Provsvar Exempel Klinisk kemi"), TextBox("fP-Glukos 5,6 mmol/L")]), "a header and one line are not enough to trust that the whole page was read")
        XCTAssertTrue(Masking.pageReadable([TextBox("Provsvar Exempel Klinisk kemi"), TextBox("Patient Erik Testsson"), TextBox("fP-Glukos 5,6 mmol/L referensintervall 4,2-6,0"), TextBox("B-HbA1c 36 mmol/mol referensintervall 31-46")]))
    }

    func testAMisreadDigitIsStillHidden() {
        XCTAssertEqual(Masking.hidden([TextBox("Pat 1968O412-1236")]), ["1968O412-1236"])
        XCTAssertEqual(Masking.hidden([TextBox("680Al2-I236 x")]), [], "letters that are not digit look-alikes are left")
        XCTAssertEqual(Masking.hidden([TextBox("19680412-I236")]), ["19680412-I236"])
        XCTAssertEqual(Masking.hidden([TextBox("Vitamin B12 450 pmol/L")]), [], "a lab name is not a number")
    }

    func testTheRestOfALabelledLineIsHidden() {
        XCTAssertEqual(Masking.hidden([TextBox("Pnr: 6804 12 xx 1236")]), ["6804 12 xx 1236"])
        // The number in the next box on the same line.
        let boxes = [TextBox("Personnummer", x: 0.1, y: 0.8, w: 0.2, h: 0.02), TextBox("19680412 1236 (osäker)", x: 0.35, y: 0.801, w: 0.3, h: 0.02),
                     TextBox("fP-Glukos 5,6", x: 0.1, y: 0.5, w: 0.2, h: 0.02)]
        XCTAssertEqual(Masking.hidden(boxes), ["19680412 1236 (osäker)"])
    }

    func testANumberSplitOverTwoBoxesIsHidden() {
        let boxes = [TextBox("19680412-", x: 0.1, y: 0.7, w: 0.15, h: 0.02), TextBox("1236", x: 0.26, y: 0.7, w: 0.06, h: 0.02),
                     TextBox("1236", x: 0.26, y: 0.3, w: 0.06, h: 0.02)]
        XCTAssertEqual(Masking.hidden(boxes), ["19680412-", "1236"], "the box on another line stays")
    }

    func testTheAddressIsHiddenButTheNameStays() {
        let boxes = [TextBox("Erik Testsson", x: 0.1, y: 0.80, w: 0.3, h: 0.02),
                     TextBox("Exempelvägen 7", x: 0.1, y: 0.77, w: 0.3, h: 0.02),
                     TextBox("600 00 Exempelstad", x: 0.1, y: 0.74, w: 0.3, h: 0.02),
                     TextBox("Folkbokföringsadress: Exempelgatan 1", x: 0.1, y: 0.6, w: 0.5, h: 0.02),
                     TextBox("B-Hb 135 g/L", x: 0.1, y: 0.4, w: 0.3, h: 0.02)]
        let hidden = Masking.hidden(boxes)
        XCTAssertEqual(Set(hidden), ["Exempelvägen 7", "600 00 Exempelstad", "Exempelgatan 1"])
        XCTAssertFalse(hidden.contains("Erik Testsson"), "the name tells the reader whose paper it is")
        // A postcode and place in two boxes.
        XCTAssertEqual(Masking.hidden([TextBox("602 22", x: 0.1, y: 0.5, w: 0.1, h: 0.02), TextBox("Exempelby", x: 0.25, y: 0.5, w: 0.2, h: 0.02)]), ["602 22", "Exempelby"])
    }

    func testOverlappingSpotsInOneBoxBecomeOne() {
        let text = "Personnummer: \(pnr)"
        let hits = Masking.hits(in: [TextBox(text)])
        XCTAssertEqual(hits.count, 1)
        XCTAssertEqual(hits.first?.kind, .personnummer)
    }

    func testAPaperThatCouldNotBeMaskedWaitsForAChoice() {
        var p = Paper(status: .failed, failure: Paper.unmaskedNote(pages: [2]))
        XCTAssertTrue(p.couldNotMask); XCTAssertFalse(p.keptUnread)
        XCTAssertTrue(p.failure.contains("sidan 2"))
        p.failure = Paper.keptUnreadNote
        XCTAssertTrue(p.keptUnread); XCTAssertFalse(p.couldNotMask)
        XCTAssertFalse(Paper(status: .waiting, failure: Paper.keptUnreadNote).keptUnread, "only a failed reading carries the choice")
        XCTAssertEqual(Mark.unmasked.word, "Kunde inte maskeras")
    }

    func testTheSendLogSaysInWordsWhenNothingWasHidden() {
        var l = SentLine(at: Date(), paperTitle: "x", pages: 1, model: "m", bytes: 1, masked: 0, inputTokens: 0, outputTokens: 0, kronor: 0, device: "d")
        XCTAssertEqual(l.maskedWords, "inget maskerat")
        l.masked = 3
        XCTAssertEqual(l.maskedWords, "3 rutor svärtade")
    }

    // MARK: M1 — a sending leaves a trace first, and the ceiling counts what is on its way

    func testASendingLineIsCompletedAndTheCeilingCountsTheEstimate() throws {
        let at = Date()
        let pending = SentLine(id: "s1", at: at, paperTitle: "x", pages: 1, model: "m", bytes: 1, masked: 1, inputTokens: 0, outputTokens: 0, kronor: 2, device: "d", done: false)
        var done = pending; done.done = true; done.kronor = 1.5
        XCTAssertEqual(SentLine.deduplicated([done, pending]).map(\.done), [true])
        XCTAssertEqual(SentLine.deduplicated([pending]).map(\.done), [false], "a crash leaves the line")
        let old = try JSONDecoder.app.decode(SentLine.self, from: Data(#"{"id":"a","paperTitle":"x"}"#.utf8))
        XCTAssertTrue(old.done, "lines from before were always written after the answer")
        XCTAssertTrue(SentLine.wouldPass(spent: 9, adding: 2, ceiling: 10))
        XCTAssertFalse(SentLine.wouldPass(spent: 7, adding: 2, ceiling: 10))
        XCTAssertFalse(SentLine.wouldPass(spent: 99, adding: 2, ceiling: 0), "0 = no ceiling")
    }

    // MARK: L4 — erasing reaches the sent log, the series files and the synced erased list

    func testErasingTheSentLogMatchesOldLinesByThePaper() throws {
        let mine = Paper(id: "paper_e", meta: Meta(personID: Sample.erik), title: "Labbsvar Erik")
        let hers = Paper(id: "paper_m", meta: Meta(personID: Sample.maria), title: "Labbsvar Maria")
        func line(_ title: String, person: String = "", paper: String = "") -> String {
            let l = SentLine(at: Date(), paperTitle: title, pages: 1, model: "m", bytes: 1, masked: 0, inputTokens: 0, outputTokens: 0, kronor: 0, device: "d", personID: person, paperID: paper)
            return String(data: try! JSONEncoder.line.encode(l), encoding: .utf8)!
        }
        let text = [line("Labbsvar Erik"), line("Labbsvar Maria"), line("Annat", person: Sample.erik), line("Y", paper: "paper_e"), line("Z", person: Sample.maria)].joined(separator: "\n") + "\n"
        let out = try XCTUnwrap(SentLine.without(Sample.erik, papers: [mine, hers], in: text))
        XCTAssertEqual(out.removed, 3)
        XCTAssertFalse(out.text.contains("Labbsvar Erik")); XCTAssertTrue(out.text.contains("Labbsvar Maria"))
        XCTAssertNil(SentLine.without("nobody", papers: [mine, hers], in: text), "nothing removed = the file is not rewritten")
    }

    func testErasedIDsAreRememberedAndSeriesFilesFound() {
        let d = Erase.blanked(Sample.make(), personID: Sample.erik)
        XCTAssertEqual(d.erasedPersonIDs, [Sample.erik])
        XCTAssertEqual(Erase.blanked(d, personID: Sample.erik).erasedPersonIDs, [Sample.erik], "never twice")
        XCTAssertTrue(Erase.isSeriesFile("p_1__restingPulse__garmin.json", safeID: "p_1"))
        XCTAssertTrue(Erase.isSeriesFile(".p_1__pass__garmin.json.icloud", safeID: "p_1"))
        XCTAssertFalse(Erase.isSeriesFile("p_10__hrv__garmin.json", safeID: "p_1"))
        XCTAssertFalse(Erase.isSeriesFile("Val.json", safeID: ""))
        let names = Erase.covers(d, personID: Sample.erik, places: Erase.Places(seriesFiles: 4, sentLines: 2, garminKey: true)).map(\.count)
        XCTAssertEqual(Array(names.suffix(3)), [4, 2, 1])
    }

    func testSeriesFolderRemovesOnePersonsFiles() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("safety-series-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let f = SeriesFolder(home: dir)
        f.save(Series(person: "p1", kind: "hrv", source: SeriesSource.garmin, points: [SeriesPoint(day: "2026-11-30", value: 50, at: Date())]))
        f.save(Series(person: "p2", kind: "hrv", source: SeriesSource.garmin, points: [SeriesPoint(day: "2026-11-30", value: 40, at: Date())]))
        XCTAssertEqual(f.remove(person: "p1"), 1)
        XCTAssertEqual(f.all().map(\.person), ["p2"])
    }

    // MARK: M2 — a series file that cannot be read is never written over

    func testAnUnreadableSeriesFileIsLeftAlone() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("safety-m2-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let f = SeriesFolder(home: dir)
        let u = f.fileURL(person: "p1", kind: "hrv", source: SeriesSource.garmin)
        let junk = Data("not json".utf8)
        try junk.write(to: u)
        f.save(Series(person: "p1", kind: "hrv", source: SeriesSource.garmin, points: [SeriesPoint(day: "2026-11-30", value: 50, at: Date())]))
        XCTAssertEqual(try Data(contentsOf: u), junk)
    }

    // MARK: M3 — the export is packed entry by entry, the same bytes as before

    func testThePackerWritesTheSameLayoutAsPack() throws {
        let entries = [Export.Entry(path: "health.json", data: Data("{}".utf8)), Export.Entry(path: "serier/a.json", data: Data([1, 2, 3])),
                       Export.Entry(path: "skickat/d 2026-11.jsonl", data: Data())]
        var p = Export.Packer()
        for e in entries { p.add(path: e.path, data: e.data) }
        XCTAssertEqual(p.data, Export.pack(entries))
        XCTAssertEqual(try Export.unpack(p.data), entries)
        XCTAssertEqual(try Export.unpack(Export.Packer().data), [])
    }

    // MARK: M6 — "changed in Notion" keeps what only the app knows

    func testNotionChangeKeepsTheAppsOwnFacts() {
        var existing = Meta(personID: "p", provenance: .documentConfirmed, origin: "Notion", source: SourceRef(paperID: "paper_x"), now: Date(timeIntervalSince1970: 10))
        existing.confirmedAt = Date(timeIntervalSince1970: 20)
        let planned = Meta(personID: "p", provenance: .typed, origin: "Notion", now: .distantPast)
        let m = NotionImport.keptMeta(planned, from: existing)
        XCTAssertEqual(m.createdAt, Date(timeIntervalSince1970: 10))
        XCTAssertEqual(m.source?.paperID, "paper_x")
        XCTAssertEqual(m.provenance, .documentConfirmed); XCTAssertEqual(m.confirmedAt, Date(timeIntervalSince1970: 20))
        let unconfirmed = NotionImport.keptMeta(planned, from: Meta(personID: "p", provenance: .typed))
        XCTAssertNil(unconfirmed.confirmedAt); XCTAssertEqual(unconfirmed.provenance, .typed)
    }
}

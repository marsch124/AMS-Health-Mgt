import XCTest
@testable import HealthCore

/// 0.8.1 rich notes: the marking inside ONE stored string. Old plain notes must come back byte for byte.
final class RichNoteTests: XCTestCase {
    private typealias R = RichNote.Run

    func testOldPlainNotesComeBackByteForByte() {
        let old = [
            "", "\n", "\n\n", "Värker i trappor.",
            "Första raden\n\nTredje raden efter en tom rad\n",
            "   två mellanslag först\n\tflik först",
            "Åsa, Örjan och Ängelholm – smörgås.",
            "5 * 3 = 15, och 2*3 är 6", "C++ kurs och 1+1", "a ~ b, ~ungefär", "* stjärna först", "**", "*", "***",
            "- mjölk\n- bröd", "-utan mellanslag", "#hashtag", "# 3 veckor", "  - indraget streck",
            "Windows: C:\\Users\\erik", "e-post: erik@exempel.se", "[länk] och [ ] tom", "- [länk] i en punkt",
            "rad med \r\n windows-radslut", "emoji 🙂 och ü",
        ]
        for s in old {
            XCTAssertEqual(RichNote.text(RichNote.parse(s)), s, "round trip of \(s.debugDescription)")
        }
    }

    func testOldDashLineReadsAsBulletAndWritesTheSameBytes() {
        let lines = RichNote.parse("- mjölk")
        XCTAssertEqual(lines, [RichNote.Line(.bullet, "mjölk")])
        XCTAssertEqual(RichNote.text(lines), "- mjölk")
        XCTAssertEqual(RichNote.plain("- mjölk"), "• mjölk")
    }

    func testALoneStarIsLiteralButHuggingStarsAreItalic() {
        XCTAssertEqual(RichNote.parse("5 * 3 * 2").first?.runs, [R("5 * 3 * 2")])
        XCTAssertEqual(RichNote.parse("jag var *väldigt* trött").first?.runs,
                       [R("jag var "), R("väldigt", italic: true), R(" trött")])
        XCTAssertEqual(RichNote.parse("C++ kurs").first?.runs, [R("C++ kurs")])
    }

    func testLineKinds() {
        let s = "# Rubrik\n- punkt\n- [ ] ring vården\n- [x] boka tid\nvanlig"
        XCTAssertEqual(RichNote.parse(s).map(\.kind), [.heading, .bullet, .action, .actionSent, .plain])
        XCTAssertEqual(RichNote.text(RichNote.parse(s)), s)
    }

    func testNestedMarksRoundTrip() {
        let line = RichNote.Line(kind: .plain, runs: [
            R("fet ", bold: true), R("och kursiv", bold: true, italic: true), R(" sen "),
            R("under", underline: true), R("struken", underline: true, strike: true), R(" slut"),
        ])
        let s = RichNote.text([line])
        XCTAssertEqual(s, "**fet *och kursiv*** sen ++under~~struken~~++ slut")
        XCTAssertEqual(RichNote.parse(s), [line])
    }

    func testEdgeSpacesMoveOutsideTheMarks() {
        let line = RichNote.Line(kind: .plain, runs: [R("a"), R(" fet ", bold: true), R("b")])
        let s = RichNote.text([line])
        XCTAssertEqual(s, "a **fet** b")
        XCTAssertEqual(RichNote.parse(s).first?.plainText, "a fet b")
    }

    func testTypedMarkCharactersAreEscapedOnlyWhenNeeded() {
        let lines = [
            RichNote.Line(.plain, "*inte kursiv*"), RichNote.Line(.plain, "- inte en punkt"), RichNote.Line(.plain, "# inte en rubrik"),
            RichNote.Line(.bullet, "[ ] inte en åtgärd"), RichNote.Line(.plain, "a\\*b"), RichNote.Line(.plain, "5 * 3"),
        ]
        let s = RichNote.text(lines)
        XCTAssertEqual(RichNote.parse(s), lines)
        XCTAssertTrue(s.contains("5 * 3"), "a lone star needs no backslash")
        XCTAssertTrue(s.hasPrefix("\\*inte kursiv\\*"))
    }

    func testFormattedTextRoundTripsThroughTheString() {
        let lines = [
            RichNote.Line(kind: .heading, runs: [R("Inför samtalet")]),
            RichNote.Line(kind: .bullet, runs: [R("sov "), R("dåligt", bold: true), R(" tre nätter")]),
            RichNote.Line(kind: .action, runs: [R("Fråga om "), R("sömn", italic: true)]),
            RichNote.Line(kind: .actionSent, runs: [R("Boka tid")]),
            RichNote.Line(.plain, ""),
            RichNote.Line(kind: .plain, runs: [R("2 * 3 ++ "), R("x", strike: true)]),
        ]
        XCTAssertEqual(RichNote.parse(RichNote.text(lines)), lines)
    }

    func testPlainHasNoMarks() {
        XCTAssertEqual(RichNote.plain("# Rubrik\n**fet** och *kursiv*\n- punkt\n- [ ] gör\n- [x] gjort\n\\*stjärna\\*"),
                       "Rubrik\nfet och kursiv\n• punkt\n☐ gör\n☑ gjort\n*stjärna*")
    }

    func testActionsAndMarkSent() {
        let s = "Dagen var lång.\n- [ ] Ring *vårdcentralen*\n- punkt\n- [x] Boka tid\n  - [ ] indraget räknas inte"
        let a = RichNote.actions(s)
        XCTAssertEqual(a.map(\.index), [1, 3])
        XCTAssertEqual(a.map(\.text), ["Ring vårdcentralen", "Boka tid"])
        XCTAssertEqual(a.map(\.sent), [false, true])
        let sent = RichNote.markSent(s, line: 1)
        XCTAssertEqual(sent, s.replacingOccurrences(of: "- [ ] Ring", with: "- [x] Ring"))
        XCTAssertEqual(RichNote.markSent(sent, line: 1), sent, "already sent: unchanged")
        XCTAssertEqual(RichNote.markSent(s, line: 2), s, "a bullet is not an action")
        XCTAssertEqual(RichNote.markSent(s, line: 99), s)
    }

    func testParagonURLEncodesSwedishLettersAndAmpersand() throws {
        let url = try XCTUnwrap(RichNote.paragonURL("Ring vårdcentralen & boka", context: "Sinne · 2026-12-01"))
        XCTAssertEqual(url.absoluteString,
                       "amspara://capture?text=Ring%20v%C3%A5rdcentralen%20%26%20boka%20%C2%B7%20Sinne%20%C2%B7%202026-12-01&target=inbox")
        XCTAssertEqual(RichNote.paragonURL("äö", context: "")?.absoluteString, "amspara://capture?text=%C3%A4%C3%B6&target=inbox")
        XCTAssertNil(RichNote.paragonURL("  ", context: "x"))
    }

    /// 3 000 invented lines with every awkward character: the words and the line kind always survive, and the formatting
    /// survives whenever the marking can say it (the writer falls back to plain words rather than store something wrong).
    func testRandomLinesNeverLoseWords() {
        var rng = SystemRandomNumberGenerator()
        let pool: [Character] = ["a", "ö", " ", "*", "+", "~", "\\", "[", "]", "#", "-", "x", "Å"]
        let kinds: [RichNote.Kind] = [.plain, .heading, .bullet, .action, .actionSent]
        var kept = 0
        for _ in 0..<3000 {
            let runs = (0..<Int.random(in: 0...4, using: &rng)).map { _ in
                R(String((0..<Int.random(in: 1...5, using: &rng)).map { _ in pool.randomElement(using: &rng)! }),
                  bold: Bool.random(using: &rng), italic: Bool.random(using: &rng), underline: Bool.random(using: &rng), strike: Bool.random(using: &rng))
            }
            let line = RichNote.Line(kind: kinds.randomElement(using: &rng)!, runs: runs)
            let back = RichNote.parse(RichNote.text([line]))
            XCTAssertEqual(back.count, 1)
            XCTAssertEqual(back.first?.kind, line.kind, "\(line)")
            XCTAssertEqual(back.first?.plainText, line.plainText, "\(line) -> \(RichNote.text([line]))")
            if back.first?.runs == RichNote.normalized(line.runs) { kept += 1 }
        }
        XCTAssertGreaterThan(kept, 2400, "formatting kept in most lines")
    }
}

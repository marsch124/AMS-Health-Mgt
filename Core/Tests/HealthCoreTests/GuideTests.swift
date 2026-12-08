import XCTest
@testable import HealthCore

final class GuideTests: XCTestCase {
    func testEveryMarkIsListedExactlyOnce() {
        for mark in Mark.allCases {
            let n = Guide.signs.filter { $0.mark == mark }.count
            XCTAssertEqual(n, 1, "\(mark) must appear once in Tecken i appen")
        }
        XCTAssertEqual(Set(Guide.signs.map(\.id)).count, Guide.signs.count, "no sign twice")
        for s in Guide.signs { XCTAssertFalse(s.meaning.isEmpty, s.name) }
    }

    func testEveryPartColourAndTheOneRedAreListed() {
        for m in Modules.all {
            XCTAssertEqual(Guide.signs.filter { $0.kind == .colour && $0.dayHex == m.dayHex }.count, 1, m.key)
            XCTAssertNotNil(Guide.colourWords[m.key], "a colour word for \(m.key)")
        }
        let red = Guide.signs.filter { $0.dayHex == Modules.overdueDayHex }
        XCTAssertEqual(red.count, 1)
        XCTAssertTrue(red[0].meaning.contains("Försenad"))
    }

    /// Most parts have 2–6 lines; Sinne and Allergier have a picture with nine circles, Nödkort seven.
    static func maxLines(_ key: String) -> Int { ["sinne": 9, "allergier": 9, "nodkort": 7, "trygg": 8, "forsta": 7][key] ?? 6 }

    func testEveryShownPartHasTwoToSixLinesOfOneShortSentence() {
        // A full stop, ! or ? (maybe inside a quote) followed by a new capital letter would be a second sentence.
        let second = try! NSRegularExpression(pattern: #"[.!?][”"]?\s+[A-ZÅÄÖ”"]"#)
        for p in Guide.shownParts {
            XCTAssertTrue((2...Self.maxLines(p.key)).contains(p.lines.count), "\(p.key): \(p.lines.count) lines")
            for l in p.lines {
                XCTAssertLessThanOrEqual(l.count, 140, "\(p.key): \(l)")
                XCTAssertNil(second.firstMatch(in: l, range: NSRange(l.startIndex..., in: l)), "one sentence: \(l)")
                XCTAssertTrue(".”!?".contains(l.last!) , "ends like a sentence: \(l)")
            }
        }
    }

    func testPartsAreUnique() {
        XCTAssertEqual(Set(Guide.parts.map(\.key)).count, Guide.parts.count)
        XCTAssertTrue(Guide.parts.allSatisfy(\.ready))
        for p in Guide.parts where p.module != "" { XCTAssertTrue(Modules.all.contains { $0.key == p.module }, p.key) }
        // One picture per part, except the two that are only words.
        XCTAssertEqual(Guide.parts.filter { !$0.hasPicture }.map(\.key), ["tecken", "inte"])
    }

    func testVersionMatchesTheNewestRelease() {
        XCTAssertEqual(Guide.appVersion, "1.5.7")
        XCTAssertEqual(Guide.releases.first?.version, Guide.appVersion)
        XCTAssertEqual(Set(Guide.releases.map(\.version)).count, Guide.releases.count)
        for r in Guide.releases { for g in r.groups where g.ready { XCTAssertFalse(g.lines.isEmpty, g.title) } }
    }

    func testNoLineSaysYouShouldOrJudgesAValue() {
        let all = Guide.parts.flatMap(\.lines) + Guide.releases.flatMap { $0.groups.flatMap(\.lines) } + Guide.signs.map(\.meaning)
        for l in all {
            XCTAssertFalse(l.lowercased().contains("du bör"), l)
            XCTAssertFalse(l.lowercased().contains("farlig"), l)
        }
    }
}

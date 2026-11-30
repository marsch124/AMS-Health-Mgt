import XCTest
@testable import HealthCore

final class BlodTests: XCTestCase {
    func lab(_ name: String, _ printed: String, _ unit: String, _ day: String, range: String = "", person: String = "p1", id: String? = nil, time: String = "") -> LabValue {
        var v = LabValue(id: id ?? "l_\(name)_\(day)", meta: Meta(personID: person), analysis: name, key: LabNames.key(for: name, unit: unit), printed: printed, unit: unit,
                         rangePrinted: range, sampleDay: day, sampleTime: time)
        v = LabAnalysis.filled(v)
        return v
    }

    func testNamesKeepTheirPrefix() {
        XCTAssertEqual(LabNames.key(for: "fP-Glukos", unit: "mmol/L"), "glukos")
        XCTAssertEqual(LabNames.key(for: "P-Glukos", unit: "mmol/L"), "glukos-p")
        XCTAssertNotEqual(LabNames.key(for: "fP-Glukos", unit: ""), LabNames.key(for: "P-Glukos", unit: ""))
        XCTAssertEqual(LabNames.key(for: "Glukos", unit: "mmol/L"), "", "no prefix = unknown, never a guess")
        XCTAssertEqual(LabNames.key(for: "B-HbA1c", unit: "mmol/mol"), "hba1c")
        XCTAssertEqual(LabNames.key(for: " p-ldl-kolesterol ", unit: ""), "ldl")
        XCTAssertEqual(LabNames.key(for: "S-LDL-kolesterol", unit: ""), "ldl")
        XCTAssertEqual(LabNames.key(for: "Pt-eGFR", unit: "mL/min/1,73 m²"), "egfr")
        XCTAssertEqual(LabNames.key(for: "P–CRP", unit: "mg/L"), "crp", "an en dash is read as a hyphen")
        XCTAssertEqual(LabNames.key(for: "Någonting nytt", unit: ""), "")
        XCTAssertEqual(LabNames.group(for: ""), "Övrigt"); XCTAssertEqual(LabNames.name(for: "ldl"), "LDL-kolesterol")
        XCTAssertEqual(LabNames.group(for: "tsh"), "Sköldkörtel")
    }
    func testTheTableCoversWhatTheSampleAndOtherLanesNeed() {
        XCTAssertGreaterThanOrEqual(LabNames.all.count, 55)
        for k in ["kolesterol", "ldl", "hdl", "hba1c", "glukos", "kreatinin", "crp", "hb", "tsh", "triglycerider", "albumin", "alp", "lymfocyter-procent", "mcv", "rdw", "lpk", "apob", "lpa", "egfr"] {
            XCTAssertFalse(LabNames.name(for: k).isEmpty, k)
        }
        // The sample's printed names resolve to the sample's own keys.
        for v in Sample.make().labs { XCTAssertEqual(LabNames.key(for: v.analysis, unit: v.unit), v.key, v.analysis) }
        // One printed name belongs to one key — except the two lymphocyte forms, which the unit tells apart.
        var seen: [String: String] = [:]
        for a in LabNames.all { for v in Set(a.variants.map(LabNames.normalise)) {
            if let other = seen[v], other != a.key { XCTAssertTrue(v.contains("lymfocyter"), "\(v) is in \(other) and \(a.key)") }
            seen[v] = a.key } }
        XCTAssertEqual(LabNames.key(for: "B-Lymfocyter", unit: "%"), "lymfocyter-procent")
        XCTAssertEqual(LabNames.key(for: "B-Lymfocyter", unit: "10^9/L"), "lymfocyter")
        XCTAssertEqual(LabNames.key(for: "B-Lymfocyter", unit: ""), "")
        XCTAssertTrue(LabNames.all.allSatisfy { LabNames.groups.contains($0.group) })
        XCTAssertTrue(LabNames.researchRanges(for: "ldl").isEmpty, "no research range ships unverified")
        XCTAssertTrue(LabNames.needsDoctorTarget("ldl")); XCTAssertTrue(LabNames.isSingleMeasure("lpa"))
    }
    func testADifferentUnitIsADifferentSeries() {
        let labs = [lab("P-Glukos", "5,1", "mmol/L", "2025-01-01"), lab("P-Glukos", "92", "mg/dL", "2026-01-01"), lab("P-Glukos", "5,3", "mmol/l", "2026-06-01")]
        let s = LabAnalysis.series(labs, key: "glukos-p")
        XCTAssertEqual(s.count, 2)
        XCTAssertEqual(s.first { $0.unitKey == "mmol/l" }?.values.count, 2, "mmol/L and mmol/l are one unit")
        XCTAssertEqual(s.first { $0.unitKey == "mg/dl" }?.values.count, 1)
        XCTAssertNil(LabAnalysis.previous(of: labs[1], in: labs), "never compared across units")
        XCTAssertEqual(LabAnalysis.previous(of: labs[2], in: labs)?.id, labs[0].id)
    }
    func testPreviousIsPerPerson() {
        let a = lab("B-HbA1c", "36", "mmol/mol", "2025-01-01", person: "p1"), b = lab("B-HbA1c", "40", "mmol/mol", "2026-01-01", person: "p2")
        XCTAssertNil(LabAnalysis.previous(of: b, in: [a, b]))
    }
    func testTrendWord() {
        func t(_ a: String, _ b: String) -> LabTrend? {
            LabAnalysis.trend(lab("P-LDL-kolesterol", a, "mmol/L", "2026-01-01"), previous: lab("P-LDL-kolesterol", b, "mmol/L", "2025-01-01"))
        }
        XCTAssertEqual(t("3,6", "3,1"), .up); XCTAssertEqual(t("3,1", "3,6"), .down)
        XCTAssertEqual(t("3,2", "3,1"), .steady, "one step of the last printed digit")
        XCTAssertEqual(t("150", "148"), .steady, "within 2 %")
        XCTAssertEqual(t("150", "140"), .up)
        XCTAssertEqual(LabTrend.steady.word, "oförändrat"); XCTAssertEqual(LabTrend.up.word, "uppåt"); XCTAssertEqual(LabTrend.down.word, "nedåt")
        XCTAssertNil(LabAnalysis.trend(lab("P-CRP", "<5", "mg/L", "2026-01-01"), previous: lab("P-CRP", "8", "mg/L", "2025-01-01")))
    }
    func testSummarySentence() {
        let old = lab("P-LDL-kolesterol", "3,1", "mmol/L", "2025-03-12", range: "2,0–5,3"), new = lab("P-LDL-kolesterol", "3,6", "mmol/L", "2026-10-06", range: "2,0–5,3")
        XCTAssertEqual(LabAnalysis.summary(new, previous: old), "P-LDL-kolesterol 3,6 mmol/L den 2026-10-06 · 0,5 högre än 2025-03-12 · inom labbets intervall 2,0–5,3")
        let high = lab("P-LDL-kolesterol", "5,6", "mmol/L", "2026-10-06", range: "2,0–5,3")
        XCTAssertTrue(LabAnalysis.summary(high, previous: nil).contains("över referens"))
        XCTAssertTrue(LabAnalysis.summary(high, previous: nil).contains("ingen tidigare mätning"))
        XCTAssertFalse(LabAnalysis.summary(high, previous: old).lowercased().contains("farlig"))
    }
    func testLessThanValuesAreNeverDrawnOrOutside() {
        let crp = lab("P-CRP", "<5", "mg/L", "2026-01-01", range: "<5"), crp2 = lab("P-CRP", "<10", "mg/L", "2026-06-01", range: "<5")
        XCTAssertEqual(crp.position, .within)
        XCTAssertNotEqual(crp2.position, .over, "<10 against <5 is unknown, never outside")
        XCTAssertFalse(crp2.isOutside)
        let s = LabAnalysis.series([crp, crp2, lab("P-CRP", "7", "mg/L", "2026-09-01", range: "<5")], key: "crp")[0]
        XCTAssertEqual(s.dots.count, 1); XCTAssertEqual(s.notDrawn.count, 2)
    }
    func testLatestDrawSentenceAndGroups() throws {
        let d = Sample.make()
        let draws = LabAnalysis.latestDraws(d.labs)
        XCTAssertEqual(draws.count, 1)
        let draw = try XCTUnwrap(draws.first)
        XCTAssertEqual(draw.day, "2026-10-06")
        XCTAssertEqual(draw.values.count, 9)
        let out = draw.outside
        XCTAssertEqual(draw.sentence, "Senaste provet 2026-10-06: 9 värden, \(out) utanför labbets intervall")
        let g = LabAnalysis.grouped(draw.values)
        XCTAssertEqual(g.map(\.values.count).reduce(0, +), 9)
        let unknown = LabAnalysis.grouped([lab("S-Konstig analys", "1", "x", "2026-01-01")])
        XCTAssertEqual(unknown.first?.group, "Övrigt", "an unknown test is kept under Övrigt")
    }
    func testSpokenSwedish() {
        XCTAssertEqual(LabSpeech.number("3,6"), "tre komma sex"); XCTAssertEqual(LabSpeech.number("0,5"), "noll komma fem")
        XCTAssertEqual(LabSpeech.number("<5"), "mindre än fem"); XCTAssertEqual(LabSpeech.number("Negativ"), "Negativ")
        XCTAssertEqual(LabSpeech.unit("mmol/L"), "millimol per liter"); XCTAssertEqual(LabSpeech.unit("µkat/L"), "mikrokatal per liter")
        var v = lab("P-LDL-kolesterol", "3,6", "mmol/L", "2026-10-06", range: "2,0–5,3"); v.meta.provenance = .documentUnconfirmed
        XCTAssertEqual(LabSpeech.row(v), "P-LDL-kolesterol, tre komma sex millimol per liter, inom labbets intervall, ej bekräftad")
    }
}

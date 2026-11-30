import XCTest
@testable import HealthCore

/// The three published formulas, each against its publication; every validity limit; every unit conversion.
final class PoangTests: XCTestCase {
    let f = Poang.facts

    // MARK: SCORE2 against the publication

    /// The paper's own example (abstract): 50 years, smoker, SBP 140, total cholesterol 5.5, HDL 1.3 →
    /// men 5.9 % (low-risk region) to 14.0 % (very high), women 4.2 % to 13.7 %.
    func testScore2PublishedExample() {
        func r(_ male: Bool, _ scales: [Double]) -> Double { 100 * Poang.score2Risk(male: male, age: 50, smoker: true, sbp: 140, tchol: 5.5, hdl: 1.3, scales: scales) }
        XCTAssertEqual(r(true, f.score2.lowScales["men"]!), 5.9, accuracy: 0.05)
        XCTAssertEqual(r(true, f.score2.veryHighScales["men"]!), 14.0, accuracy: 0.05)
        XCTAssertEqual(r(false, f.score2.lowScales["women"]!), 4.2, accuracy: 0.05)
        XCTAssertEqual(r(false, f.score2.veryHighScales["women"]!), 13.7, accuracy: 0.05)
    }

    /// Cells of the published chart for the MODERATE region (Figure 3B), the region Sweden is in. The chart's cells
    /// are reproduced at the band middles (age 42,5, 47,5 … 67,5; SBP 110 … 170; non-HDL 3.5 … 6.5) with HDL 1.2 (men) and
    /// 1.4 (women): 287 of 288 cells matched on 2026-11-30; the one left is a rounding tie (6.50 → 7).
    func testScore2ModerateRegionChartCells() {
        func cell(_ male: Bool, _ age: Double, _ smoker: Bool, _ sbp: Double, _ nonHdl: Double) -> Int {
            let hdl = male ? 1.2 : 1.4
            return Int((100 * Poang.score2Risk(male: male, age: age, smoker: smoker, sbp: sbp, tchol: nonHdl + hdl, hdl: hdl)).rounded())
        }
        XCTAssertEqual(cell(true, 67.5, true, 170, 6.5), 25)
        XCTAssertEqual(cell(true, 67.5, false, 110, 3.5), 8)
        XCTAssertEqual(cell(true, 52.5, false, 130, 4.5), 5)
        XCTAssertEqual(cell(true, 42.5, false, 110, 3.5), 2)
        XCTAssertEqual(cell(true, 57.5, true, 150, 5.5), 14)
        XCTAssertEqual(cell(false, 67.5, true, 170, 6.5), 18)
        XCTAssertEqual(cell(false, 52.5, false, 130, 4.5), 2)
        XCTAssertEqual(cell(false, 62.5, true, 150, 5.5), 11)
        XCTAssertEqual(cell(false, 42.5, false, 110, 3.5), 1)
    }

    func testScore2OnTheSamplePersonShowsItsParts() {
        let r = Poang.score2(.sample, person: Sample.erik, today: "2026-11-30")
        XCTAssertEqual(r.status, .value)
        XCTAssertEqual(r.age, 58)
        XCTAssertNotNil(r.percent)
        XCTAssertTrue(r.unconfirmed, "the newest draw is not confirmed yet")
        XCTAssertEqual(r.inputs.first { $0.name.hasPrefix("Systoliskt") }?.source, "Hemma")
        XCTAssertEqual(r.inputs.first { $0.name == "Totalkolesterol" }?.day, "2026-10-06")
    }

    // MARK: SCORE2 validity limits — never a number outside them

    func testScore2NotValidAt70OrOver() {
        let r = Poang.score2(.sample, person: Sample.erik, today: "2038-04-12")
        guard case .notValid(let why) = r.status else { return XCTFail() }
        XCTAssertTrue(why.contains("70 år eller äldre")); XCTAssertNil(r.percent)
    }
    func testScore2NotValidUnder40() {
        let r = Poang.score2(.sample, person: Sample.erik, today: "2007-04-12")
        guard case .notValid = r.status else { return XCTFail() }; XCTAssertNil(r.percent)
    }
    func testScore2NotValidWithDiabetesCvdKidneyOrFH() {
        for key in ["diabetes", "cvd", "ckd", "fh"] {
            var d = AppData.sample
            d.forms[0].answers[key] = "ja"
            let r = Poang.score2(d, person: Sample.erik, today: "2026-11-30")
            guard case .notValid = r.status else { return XCTFail(key) }
            XCTAssertNil(r.percent, key)
        }
    }
    func testScore2MissingAnswerIsSaidNotGuessed() {
        var d = AppData.sample
        d.forms[0].answers["fh"] = nil
        guard case .missing(let m) = Poang.score2(d, person: Sample.erik, today: "2026-11-30").status else { return XCTFail() }
        XCTAssertTrue(m.contains { $0.contains("ärftligt") })
    }

    // MARK: Life's Essential 8 (Table 1)

    func testLE8BandsAsPublished() {
        let t = f.le8
        XCTAssertEqual(PoangFacts.points(t.activityMinutes, 150), 100); XCTAssertEqual(PoangFacts.points(t.activityMinutes, 149), 90)
        XCTAssertEqual(PoangFacts.points(t.activityMinutes, 1), 20); XCTAssertEqual(PoangFacts.points(t.activityMinutes, 0), 0)
        XCTAssertEqual(PoangFacts.points(t.sleepHours, 7), 100); XCTAssertEqual(PoangFacts.points(t.sleepHours, 9.5), 90)
        XCTAssertEqual(PoangFacts.points(t.sleepHours, 10), 40); XCTAssertEqual(PoangFacts.points(t.sleepHours, 3.9), 0)
        XCTAssertEqual(PoangFacts.points(t.bmi, 24.9), 100); XCTAssertEqual(PoangFacts.points(t.bmi, 25), 70); XCTAssertEqual(PoangFacts.points(t.bmi, 40), 0)
        XCTAssertEqual(PoangFacts.points(t.nonHdlMgDl, 129.9), 100); XCTAssertEqual(PoangFacts.points(t.nonHdlMgDl, 130), 60)
        XCTAssertEqual(PoangFacts.points(t.hba1cDiabetesPercent, 6.9), 40); XCTAssertEqual(PoangFacts.points(t.hba1cDiabetesPercent, 10), 0)
        XCTAssertNil(PoangFacts.points(t.glucoseNoDiabetesMgDl, 126), "the table has no row for that")
        XCTAssertEqual(t.nicotine["slutat-5"], 75); XCTAssertEqual(t.nicotine["e-cigarett"], 25); XCTAssertEqual(t.nicotine["roker"], 0)
    }

    func testLE8PartialTotalIsLabelledAndDietIsOwnLine() {
        let r = Poang.le8(.sample, person: Sample.erik)
        XCTAssertEqual(r.covered, 7)
        XCTAssertTrue(r.label.hasPrefix("7 av 8 delar"))
        XCTAssertTrue(r.label.contains("inte den publicerade totalen"))
        XCTAssertNil(r.parts.first { $0.key == "kost" }?.points, "diet is never scored from the own rating")
        XCTAssertEqual(r.dietSelf, "4 av 5")
        // 420 min → 100, never smoked → 100, 7,4 h → 100, BMI 23,6 → 100, non-HDL 4,1 mmol/L = 159 mg/dL → 60,
        // fP-Glukos 5,3 mmol/L = 95 mg/dL → 100, 120/76 → 75.
        XCTAssertEqual(r.parts.map(\.points), [nil, 100, 100, 100, 100, 60, 100, 75])
        XCTAssertEqual(r.partialMean!, 635.0 / 7, accuracy: 0.001)
    }

    func testLE8TreatedBloodPressureLosesTwenty() {
        var d = AppData.sample
        d.forms[0].answers["bpTreated"] = "ja"
        XCTAssertEqual(Poang.le8(d, person: Sample.erik).parts.first { $0.key == "blodtryck" }?.points, 55)
    }

    // MARK: Unit conversions (each once, each tested)

    func testUnitConversions() {
        XCTAssertEqual(Units.cholesterolMgDl(1), 38.67, accuracy: 0.001)
        XCTAssertEqual(Units.glucoseMgDl(5.55), 99.99, accuracy: 0.01)
        XCTAssertEqual(Units.hba1cPercent(53), 7.0, accuracy: 0.01)   // NGSP table: 7,0 % = 53 mmol/mol
        XCTAssertEqual(Units.hba1cPercent(64), 8.0, accuracy: 0.03)   // 8,0 % = 64 mmol/mol
        XCTAssertEqual(Units.alpUL(1.5), 90, accuracy: 0.0001)
        XCTAssertEqual(Units.crpMgDl(2), 0.2, accuracy: 0.0001)
        XCTAssertEqual(Units.wbcThousandPerMicroL(5.6), 5.6)
        XCTAssertEqual(Units.key("µmol/L"), "µmol/l"); XCTAssertEqual(Units.key("umol/L"), "µmol/l"); XCTAssertEqual(Units.key("\u{03BC}kat/L"), "µkat/l")
        XCTAssertEqual(Units.key("x10^9/L"), "109/l"); XCTAssertEqual(Units.key("×10⁹/L"), "109/l"); XCTAssertEqual(Units.key("fL"), "fl")
    }

    // MARK: PhenoAge

    /// Against the independent published implementation BioAge (Kwon & Belsky 2021, phenoage_calc.R, orig = TRUE),
    /// run on five NHANES example people: 63.217, 35.801, 61.279, 76.736, 48.803 years. The paper's rounded constants
    /// (supplement table S1) stay within 0.2 years of BioAge's unrounded ones.
    func testPhenoAgeAgainstIndependentImplementation() {
        let rows: [([Double], Double)] = [
            ([36.0, 45.968884, 5.8830, 1.98, 20.0, 92.1, 13.4, 113.0, 8.5, 62], 63.217),
            ([42.0, 63.649224, 5.4945, 0.02, 46.4, 87.6, 12.1, 78.0, 5.1, 52], 35.801),
            ([45.0, 61.881190, 7.9365, 0.40, 22.3, 89.4, 12.4, 85.0, 9.4, 64], 61.279),
            ([35.0, 120.226312, 5.9940, 1.49, 24.0, 85.3, 14.7, 55.0, 9.8, 66], 76.736),
            ([43.0, 54.809054, 6.2160, 0.39, 36.3, 90.7, 11.7, 101.0, 5.6, 61], 48.803),
        ]
        for (v, expected) in rows {
            let y = Poang.phenoAge(albumin: v[0], creatinine: v[1], glucose: v[2], crpMgDl: v[3], lymphocytePercent: v[4], mcv: v[5], rdw: v[6], alpUL: v[7], wbc: v[8], age: v[9])
            XCTAssertEqual(y, expected, accuracy: 0.2)
        }
    }

    func draw(_ crp: String = "19,8", drop: String? = nil, splitKey: String? = nil) -> [LabValue] {
        // The first example person above in Swedish units: CRP 1,98 mg/dL = 19,8 mg/L; ALP 113 U/L = 1,88333 µkat/L.
        let rows: [(String, String, String)] = [("albumin", "36", "g/L"), ("kreatinin", "45,968884", "µmol/L"), ("glukos", "5,883", "mmol/L"), ("crp", crp, "mg/L"),
            ("lymfocyter-procent", "20", "%"), ("mcv", "92,1", "fL"), ("rdw", "13,4", "%"), ("alp", "1,883333", "µkat/L"), ("lpk", "8,5", "x10^9/L")]
        return rows.filter { $0.0 != drop }.map { k, printed, unit in
            let n = Sv.number(printed)
            return LabValue(id: "l_\(k)", meta: Meta(personID: "p", provenance: .documentConfirmed), analysis: k, key: k, printed: printed, number: n.value, comparator: n.comparator,
                            unit: unit, sampleDay: "2026-03-01", drawID: k == splitKey ? "draw_other" : "draw_1")
        }
    }

    func testPhenoAgeFromSwedishUnits() {
        let r = Poang.phenoAge(draw: draw(), born: "1963-06-01")   // 62 on the draw day
        XCTAssertEqual(r.status, .value)
        XCTAssertEqual(r.years, 63)
    }
    func testPhenoAgeRefusesALessThanValue() {
        let r = Poang.phenoAge(draw: draw("<5"), born: "1963-06-01")
        guard case .notValid = r.status else { return XCTFail() }
        XCTAssertNil(r.years)
    }
    func testPhenoAgeRefusesAnIncompleteDraw() {
        guard case .missing(let m) = Poang.phenoAge(draw: draw(drop: "rdw"), born: "1963-06-01").status else { return XCTFail() }
        XCTAssertEqual(m, ["RDW"])
        // Nine values, but from two draws: the formula is never fed a mix.
        var d = AppData()
        d.people = [Person(id: "p", born: "1963-06-01")]
        d.labs = draw(splitKey: "mcv")
        XCTAssertNil(Poang.phenoAge(d, person: "p").years)
    }
    func testPhenoAgeOnTheSampleIsRefused() {
        XCTAssertNil(Poang.phenoAge(.sample, person: Sample.erik).years, "the sample draws lack albumin and more, and CRP is <5")
    }

    // MARK: Own past, the form, Today

    func testYearChangeAgainstOwnPast() {
        let c = Poang.yearChange([("2025-11-30", 124), ("2026-08-31", 121), ("2026-11-28", 120)])!
        XCTAssertEqual(c.words, "ned 4 på ett år"); XCTAssertEqual(c.direction, .down); XCTAssertEqual(c.earlierDay, "2025-11-30")
        XCTAssertNil(Poang.yearChange([("2026-08-31", 121), ("2026-11-28", 120)]), "no value about a year earlier")
        XCTAssertEqual(Poang.yearChange([("2025-12-01", 77.2), ("2026-11-28", 77.2)], decimals: 1)?.words, "oförändrat på ett år")
    }

    func testFormDueOncePerQuarterPerPerson() {
        XCTAssertEqual(Poang.quarter("2026-11-30"), "2026-Q4"); XCTAssertEqual(Poang.quarterStart("2026-11-30"), "2026-10-01")
        let d = AppData.sample   // Erik filled it in 2026-10-01, Maria never
        XCTAssertFalse(Poang.formDue(d, person: Sample.erik, today: "2026-12-31"))
        XCTAssertTrue(Poang.formDue(d, person: Sample.erik, today: "2027-01-01"))
        XCTAssertTrue(Poang.formDue(d, person: Sample.maria, today: "2026-11-30"))
        let items = Poang.todayItems(d, person: "", today: "2026-11-30")
        XCTAssertEqual(items.map(\.personID), [Sample.maria]); XCTAssertEqual(items.first?.kind, .form)
    }

    func testEveryFormulaNamesItsSource() {
        for key in ["score2", "score2op", "le8", "phenoage"] {
            let x = f.formulas[key]!
            XCTAssertTrue(x.url.hasPrefix("https://")); XCTAssertEqual(x.checked, "2026-11-30"); XCTAssertFalse(x.limits.isEmpty)
        }
        XCTAssertFalse(f.formulas["score2op"]!.verified, "SCORE2-OP was not verified and must not ship")
        XCTAssertEqual(f.programmes.count, 5); XCTAssertEqual(f.bloodChecklist.count, 9)
    }
}

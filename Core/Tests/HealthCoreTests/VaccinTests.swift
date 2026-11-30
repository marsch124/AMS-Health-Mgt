import XCTest
@testable import HealthCore

final class VaccinTests: XCTestCase {
    // Invented people; born so the age at the first dose is easy to read.
    func data(born: String, _ doses: [VaccineDose]) -> AppData {
        var d = AppData()
        d.people = [Person(id: "p", name: "Test Testsson", born: born)]
        d.doses = doses.map { var x = $0; x.meta.personID = "p"; return x }
        return d
    }
    func dose(_ id: String, _ product: String, _ dis: [String], _ day: String, n: Int = 0, given: Bool = true, label: String = "") -> VaccineDose {
        VaccineDose(id: id, product: product, diseases: dis, day: day, doseLabel: label.isEmpty && n > 0 ? "Dos \(n)" : label, doseNumber: n, given: given)
    }
    func tbe3(_ product: String, born: String) -> AppData {
        data(born: born, [dose("a", product, ["tbe"], "2022-06-30", n: 1), dose("b", product, ["tbe"], "2022-08-17", n: 2), dose("c", product, ["tbe"], "2023-06-02", n: 3)])
    }
    func suggestions(_ n: NextDose) -> [RuleSuggestion] { if case let .suggestions(s) = n { return s }; return [] }

    func testTheFactsFileReadsAndEveryFactHasASourceAndADate() {
        let f = VaccineFacts.shared
        XCTAssertEqual(f.diseases.map(\.key), ["tbe", "covid19", "baltros", "stelkramp", "difteri", "kikhosta", "polio", "influensa", "pneumokocker", "hepatit-a", "hepatit-b",
                                               "gula-febern", "tyfoid", "mpr", "hpv", "kolera", "rabies", "japansk-encefalit", "meningokocker"])
        let sources = f.diseases.map(\.source) + f.products.map(\.source) + f.schedules.map(\.source) + f.protection.map(\.source)
        XCTAssertTrue(sources.allSatisfy { $0.url.hasPrefix("https://") && $0.checked == "2026-11-30" && !$0.pageDate.isEmpty })
    }

    func testAge49Versus50AtTheFirstTbeDoseChangesTheFourthDose() {
        // Same doses, same brand; only the age on the first dose (2022-06-30) differs: 49 or 50.
        let at49 = suggestions(VaccineRules.next(tbe3("FSME-Immun", born: "1973-07-01"), person: "p", disease: "tbe")).first { $0.scheduleID == "tbe-1177-under50" }
        let at50 = suggestions(VaccineRules.next(tbe3("FSME-Immun", born: "1972-06-30"), person: "p", disease: "tbe")).first { $0.scheduleID == "tbe-1177-50plus" }
        XCTAssertEqual(at49?.label, "Dos 4"); XCTAssertEqual(at49?.from, "2026-06-02"); XCTAssertNil(at49?.to)
        XCTAssertEqual(at50?.label, "Dos 4"); XCTAssertEqual(at50?.from, "2023-11-02"); XCTAssertEqual(at50?.to, "2024-06-02")
    }

    func testAnUnknownBrandGivesNoDayOnlyTheAskWords() {
        let n = VaccineRules.next(tbe3("TBE-Superskydd", born: "1968-04-12"), person: "p", disease: "tbe")
        guard case let .ask(reason) = n else { return XCTFail("expected ask, got \(n)") }
        XCTAssertTrue(reason.contains(vaccinAskWord))
        let noProduct = VaccineRules.next(tbe3("", born: "1968-04-12"), person: "p", disease: "tbe")
        guard case .ask = noProduct else { return XCTFail("a dose without product gives no day") }
    }

    func testFsmeImmunBoosterFollowsTheProductTextAndTwoRulesAreBothShown() {
        let s = suggestions(VaccineRules.next(tbe3("FSME-Immun", born: "1968-04-12"), person: "p", disease: "tbe"))
        XCTAssertEqual(s.first { $0.scheduleID == "tbe-fass-fsme-16-59" }?.from, "2026-06-02")   // 3 years after dose 3, age 58
        XCTAssertEqual(s.first { $0.scheduleID == "tbe-1177-50plus" }?.from, "2023-11-02")        // 1177 asks for a 4th primary dose
        XCTAssertEqual(Set(s.map(\.by)), ["1177", "FASS FSME-IMMUN"])
    }

    func testAt60TheFsmeImmunBoosterIntervalIsThreeYears() {
        let d = data(born: "1960-01-01", [dose("a", "FSME-Immun", ["tbe"], "2018-01-10", n: 1), dose("b", "FSME-Immun", ["tbe"], "2018-03-10", n: 2), dose("c", "FSME-Immun", ["tbe"], "2018-12-10", n: 3),
                                          dose("d", "FSME-Immun", ["tbe"], "2021-12-10", label: "Påfyllnadsdos")])
        XCTAssertEqual(suggestions(VaccineRules.next(d, person: "p", disease: "tbe")).first { $0.scheduleID == "tbe-fass-fsme-60plus" }?.from, "2024-12-10")
    }

    func testEncepurAfterTheFirstBoosterHasNoDay() {
        let d = data(born: "1990-01-01", [dose("a", "Encepur", ["tbe"], "2018-01-10", n: 1), dose("b", "Encepur", ["tbe"], "2018-03-10", n: 2), dose("c", "Encepur", ["tbe"], "2019-01-10", n: 3),
                                          dose("d", "Encepur", ["tbe"], "2022-01-10", label: "Påfyllnadsdos")])
        // The Encepur text says every 5-10 years by immune status: it gives no day. Only the 1177 rule (10 years) does.
        let s = suggestions(VaccineRules.next(d, person: "p", disease: "tbe"))
        XCTAssertEqual(s.map(\.scheduleID), ["tbe-1177-under50"])
        XCTAssertEqual(s.first?.from, "2032-01-10")
    }

    func testAPlannedDoseThatDiffersIsShownBesideTheRuleDayAndNeitherIsWrong() {
        var d = tbe3("FSME-Immun", born: "1980-01-01")
        var plan = dose("plan", "FSME-Immun", ["tbe"], "2026-12-28", n: 4, given: false); plan.meta.personID = "p"
        d.doses.append(plan)
        let u = VaccineRules.upcoming(d, person: "p").first
        XCTAssertEqual(u?.planned.first?.day, "2026-12-28")
        XCTAssertEqual(u?.suggestions.first?.from, "2026-06-02")
        XCTAssertEqual(u?.plannedDiffers, true)
        // A planned dose is never counted as given.
        XCTAssertEqual(VaccineRules.series(d, person: "p", disease: "tbe").text, "dos 3")
    }

    func testYellowFeverIsLifelongAndNeverRemindsAndMonthOnlyIsFine() {
        let d = data(born: "1968-04-12", [dose("g", "Stamaril", ["gula-febern"], "2019-06", n: 1)])
        guard case .noReminder = VaccineRules.next(d, person: "p", disease: "gula-febern") else { return XCTFail("no reminder") }
        XCTAssertTrue(VaccineRules.todayItems(d, person: "p", today: "2040-01-01").isEmpty)
        guard case .lifelong = VaccineRules.protection(d, person: "p", disease: "gula-febern") else { return XCTFail("lifelong") }
    }

    func testAYearOnlyDateNeverMakesAnExactDueDay() {
        let d = data(born: "1968-04-12", [dose("x", "diTeBooster", ["difteri", "stelkramp"], "2015", label: "Påfyllnadsdos")])
        guard case .ask = VaccineRules.next(d, person: "p", disease: "difteri") else { return XCTFail("year only → ask") }
        XCTAssertEqual(VaccineRules.protection(d, person: "p", disease: "difteri").text, "senaste dos 2015")
        let tbe = data(born: "1968-04-12", [dose("a", "FSME-Immun", ["tbe"], "2022-06", n: 1)])
        guard case .ask = VaccineRules.next(tbe, person: "p", disease: "tbe") else { return XCTFail("month only → ask") }
    }

    func testTheTwentyYearBoosterCountsFromTheLatestExactDose() {
        let d = data(born: "1968-04-12", [dose("x", "diTeBooster", ["difteri", "stelkramp"], "2015-03-09", label: "Påfyllnadsdos")])
        let s = suggestions(VaccineRules.next(d, person: "p", disease: "stelkramp"))
        XCTAssertEqual(s.first?.from, "2035-03-09"); XCTAssertEqual(s.first?.by, "Folkhälsomyndigheten")
    }

    func testShingrixIsTwoDosesTwoToSixMonthsApartThenComplete() {
        let one = data(born: "1960-01-01", [dose("a", "Shingrix", ["baltros"], "2026-06-02", n: 1)])
        let s = suggestions(VaccineRules.next(one, person: "p", disease: "baltros")).first
        XCTAssertEqual(s?.from, "2026-08-02"); XCTAssertEqual(s?.to, "2026-12-02")
        let two = data(born: "1960-01-01", [dose("a", "Shingrix", ["baltros"], "2026-06-02", n: 1), dose("b", "Shingrix", ["baltros"], "2026-08-17", n: 2)])
        guard case .complete = VaccineRules.next(two, person: "p", disease: "baltros") else { return XCTFail("complete") }
    }

    func testCovidGivesTheSeasonRuleWithoutADay() {
        let d = data(born: "1968-04-12", [dose("c", "Comirnaty", ["covid19"], "2022-02-16", n: 3)])
        guard case let .info(text, _, source) = VaccineRules.next(d, person: "p", disease: "covid19") else { return XCTFail("info") }
        XCTAssertTrue(text.contains("2026/27")); XCTAssertEqual(source.pageDate, "2026-10-05")
    }

    func testProtectionOnlyWhereARuleGivesAnEnd() {
        let tw = data(born: "1970-09-03", [dose("1", "Twinrix", ["hepatit-a", "hepatit-b"], "2017-03-01", n: 1), dose("2", "Twinrix", ["hepatit-a", "hepatit-b"], "2017-04-03", n: 2),
                                           dose("3", "Twinrix", ["hepatit-a", "hepatit-b"], "2017-10-05", n: 3)])
        guard case let .until(day, atLeast, _, _) = VaccineRules.protection(tw, person: "p", disease: "hepatit-a") else { return XCTFail("until") }
        XCTAssertEqual(day, "2047-10-05"); XCTAssertTrue(atLeast)
        guard case .lifelong = VaccineRules.protection(tw, person: "p", disease: "hepatit-b") else { return XCTFail("lifelong") }
        let two = data(born: "1970-09-03", [dose("1", "Twinrix", ["hepatit-a"], "2017-03-01", n: 1), dose("2", "Twinrix", ["hepatit-a"], "2017-04-03", n: 2)])
        XCTAssertEqual(VaccineRules.protection(two, person: "p", disease: "hepatit-a").text, "senaste dos 2017-04-03", "second dose under six months after the first: no end is claimed")
        let tbe = tbe3("FSME-Immun", born: "1968-04-12")
        XCTAssertEqual(VaccineRules.protection(tbe, person: "p", disease: "tbe").text, "senaste dos 2023-06-02")
    }

    func testTodayItemAppearsThirtyDaysBeforeAndIsOverdueAfter() {
        let d = tbe3("FSME-Immun", born: "1990-01-01")   // age 32: only the FASS rule (3 years after dose 3 = 2026-06-02) and 1177 under 50 (same day)
        XCTAssertTrue(VaccineRules.todayItems(d, person: "p", today: "2026-01-15").isEmpty)
        let soon = VaccineRules.todayItems(d, person: "p", today: "2026-05-03")
        XCTAssertFalse(soon.isEmpty); XCTAssertTrue(soon.allSatisfy { !$0.overdue && $0.day == "2026-06-02" })
        XCTAssertEqual(VaccineRules.todayItems(d, person: "p", today: "2026-05-02").count, soon.count)
        XCTAssertTrue(VaccineRules.todayItems(d, person: "p", today: "2026-06-03").allSatisfy(\.overdue))
        XCTAssertFalse(VaccineRules.todayItems(d, person: "p", today: "2026-06-02").contains(where: \.overdue), "the day itself is not overdue")
    }

    func testBeforeTheTickSeasonTheReminderComesFromFebruary() {
        let d = tbe3("FSME-Immun", born: "1990-01-01")   // due 2026-06-02, inside the season
        XCTAssertTrue(VaccineRules.todayItems(d, person: "p", today: "2026-01-31").isEmpty)
        let feb = VaccineRules.todayItems(d, person: "p", today: "2026-02-01")
        XCTAssertTrue(feb.first?.text.contains("i god tid före fästingsäsongen") ?? false)
        XCTAssertFalse(VaccineRules.todayItems(d, person: "p", today: "2026-02-01").contains { $0.module != "vaccin" })
        // A dose due after the season ends is not reminded early.
        let late = data(born: "1990-01-01", [dose("a", "FSME-Immun", ["tbe"], "2023-11-20", n: 1), dose("b", "FSME-Immun", ["tbe"], "2024-01-20", n: 2), dose("c", "FSME-Immun", ["tbe"], "2024-11-20", n: 3)])
        XCTAssertTrue(VaccineRules.todayItems(late, person: "p", today: "2027-02-01").isEmpty, "due 2027-11-20, after the season")
        XCTAssertFalse(VaccineFacts.shared.season.verified)
    }

    func testSeriesStateAndDayEntryAndFinishingList() {
        let d = tbe3("FSME-Immun", born: "1968-04-12")
        var withTotal = d; withTotal.doses = withTotal.doses.map { var x = $0; x.seriesTotal = 3; return x }
        XCTAssertEqual(VaccineRules.series(withTotal, person: "p", disease: "tbe").text, "dos 3 av 3")
        XCTAssertEqual(VaccineRules.normalizedDay("2019"), "2019"); XCTAssertEqual(VaccineRules.normalizedDay("2019-06"), "2019-06")
        XCTAssertNil(VaccineRules.normalizedDay("2019-13")); XCTAssertNil(VaccineRules.normalizedDay("2019-02-31")); XCTAssertNil(VaccineRules.normalizedDay("19-06"))
        XCTAssertTrue(VaccineRules.needsFinishing(VaccineDose(product: "", day: "2020", doseNumber: 1)))
        XCTAssertTrue(VaccineRules.needsFinishing(VaccineDose(product: "Shingrix", day: "2020")))
        XCTAssertFalse(VaccineRules.needsFinishing(VaccineDose(product: "diTeBooster", day: "2015", doseLabel: "Påfyllnadsdos")))
    }

    func testTheSampleAndItsExtraDosesGiveNoDayWhereTheFactsCannot() {
        var d = AppData.sample
        Sample.addVaccin(to: &d)
        let erik = Sample.erik, maria = Sample.maria
        guard case .suggestions = VaccineRules.next(d, person: erik, disease: "tbe") else { return XCTFail("Erik's three doses of FSME-Immun match two named rules") }
        guard case .ask = VaccineRules.next(d, person: maria, disease: "kikhosta") else { return XCTFail("no adult pertussis rule") }
        XCTAssertFalse(VaccineRules.headline(d, person: "").isEmpty)
    }

    func testOneProductGoesOnManyDosesAndADiseaseOnlyWhereItIsMissing() {
        func dose(_ id: String, _ product: String, _ diseases: [String]) -> VaccineDose {
            VaccineDose(id: id, meta: Meta(personID: "p1", provenance: .typed), product: product, diseases: diseases, day: "2020-05-0\(id.count)", doseLabel: "", doseNumber: 0, seriesTotal: 0,
                        batch: "B7", place: "Exempelkliniken", vaccinator: "", country: "Sverige")
        }
        let doses = [dose("a", "", ["tbe"]), dose("bb", "", []), dose("ccc", "FSME-Immun", ["tbe"]), dose("dddd", "", ["gula-febern"])]
        // A known product and no disease chosen: the product goes on all, the product's disease only on the dose without one.
        let out = VaccineRules.applyProduct("  FSME-Immun ", diseases: [], to: doses)
        XCTAssertEqual(out.map(\.id), ["a", "bb", "dddd"], "the dose that already had this product did not change")
        XCTAssertTrue(out.allSatisfy { $0.product == "FSME-Immun" })
        XCTAssertEqual(out.first { $0.id == "bb" }?.diseases, ["tbe"])
        XCTAssertEqual(out.first { $0.id == "dddd" }?.diseases, ["gula-febern"], "a dose keeps the disease it names")
        XCTAssertEqual(out.first { $0.id == "a" }?.batch, "B7", "nothing else changes")
        // A chosen disease wins over the product's own, still only where the dose has none; an unknown product leaves it empty.
        XCTAssertEqual(VaccineRules.applyProduct("FSME-Immun", diseases: ["stelkramp"], to: doses).first { $0.id == "bb" }?.diseases, ["stelkramp"])
        XCTAssertEqual(VaccineRules.applyProduct("Okänt märke", diseases: [], to: doses).first { $0.id == "bb" }?.diseases, [])
        XCTAssertTrue(VaccineRules.applyProduct("   ", diseases: ["tbe"], to: doses).isEmpty, "no product, no change")
    }
}

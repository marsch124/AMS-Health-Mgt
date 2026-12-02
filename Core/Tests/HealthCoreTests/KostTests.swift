import XCTest
@testable import HealthCore

final class KostTests: XCTestCase {
    let today = "2026-12-02"
    var data: AppData { var d = AppData(); d.people = Sample.make().people; Sample.addKost(to: &d, today: today); return d }

    func testPlanIsTheNewestVersionAndHistoryStays() {
        let d = data
        XCTAssertEqual(KostRules.plan(d, person: Sample.erik)?.id, "plan_erik_2")
        XCTAssertEqual(KostRules.planHistory(d, person: Sample.erik).count, 2)
        XCTAssertNil(KostRules.plan(d, person: Sample.maria))
    }
    func testMealsPerPersonAndPeriod() {
        let d = data
        XCTAssertEqual(KostRules.recent(d, person: Sample.erik, today: today, days: 3).count, 5)
        XCTAssertEqual(KostRules.recent(d, person: Sample.maria, today: today, days: 7).count, 2)
        XCTAssertEqual(KostRules.figure(d, person: Sample.erik, today: today), "6 måltider senaste 7 dagarna")
    }
    func testSymptomLineIsPlainAndNeverCountsDays() {
        let d = data
        let line = KostRules.symptomLine(KostRules.recent(d, person: Sample.erik, today: today, days: 7))
        XCTAssertTrue(line.contains("Sug efter socker 1")); XCTAssertFalse(line.contains("Mådde bra"))
        XCTAssertFalse(KostRules.planFooter.lowercased().contains("rad") && KostRules.planFooter.contains("räknar") == false)
    }
    func testPlateReplyKeepsOnlyKnownWordsAndOwnPlanLines() {
        let plan = ["Inget socker", "Tre måltider"]
        let json = #"{"foods":["fisk","potatis"],"sweet":"nej tack","plan":[{"line":"Inget socker","status":"stämmer"},{"line":"Påhittad rad","status":"stämmer"},{"line":"Tre måltider","status":"kanske"}]}"#
        let r = PlateReply.parse(json, plan: plan)
        XCTAssertEqual(r?.sweet, "kan inte ses")
        XCTAssertEqual(r?.planCheck, [PlanCheckLine(line: "Inget socker", status: "stämmer"), PlanCheckLine(line: "Tre måltider", status: "kan inte ses")])
    }
    func testDataSurvivesSaveAndLoad() throws {
        let d = data
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.meals.count, d.meals.count); XCTAssertEqual(back.foodPlans.count, 2); XCTAssertEqual(back.diets.count, 1)
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 10)
    }
}

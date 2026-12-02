import XCTest
@testable import HealthCore

final class HudTests: XCTestCase {
    let today = "2026-12-02"
    var data: AppData { var d = AppData(); d.people = Sample.make().people; Sample.addHud(to: &d, today: today); return d }
    let erik = Sample.erik, maria = Sample.maria

    func testFormatAndRoundTripKeepEveryNewList() throws {
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 9)
        let d = data
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.skinMarks, d.skinMarks); XCTAssertEqual(back.skinPhotos, d.skinPhotos); XCTAssertEqual(back.skinFlares, d.skinFlares)
        XCTAssertEqual(back.sunburns, d.sunburns); XCTAssertEqual(back.sunscreens, d.sunscreens)
        XCTAssertEqual(back.person(erik)?.skinType, "2")
        XCTAssertEqual(AppData.merged(AppData(), d).skinPhotos.count, d.skinPhotos.count)
        XCTAssertFalse(d.holdsNothing)
        XCTAssertEqual(d.counts["skinMarks"], 5)
    }

    func testMarksPhotosAndMap() {
        let d = data
        XCTAssertEqual(HudRules.followed(d, person: erik).count, 3)
        XCTAssertEqual(HudRules.ended(d, person: erik).map(\.id), ["mark_gammal"])
        XCTAssertEqual(HudRules.photos(mark: "mark_skuldra", d).map(\.id), ["sp_skuldra1", "sp_skuldra2", "sp_skuldra3"])
        XCTAssertEqual(HudRules.ghost(mark: "mark_skuldra", d)?.id, "sp_skuldra3")
        XCTAssertEqual(HudRules.defaultPair(mark: "mark_skuldra", d)?.old.id, "sp_skuldra1")
        XCTAssertNil(HudRules.defaultPair(mark: "mark_arm", d))
        let map = HudRules.map(d, person: erik, today: today)
        XCTAssertEqual(map["skuldra-v"]?.marks, 1)
        XCTAssertEqual(map["underarm-h"], HudZone(marks: 1, flareNow: true))
        XCTAssertEqual(map["underarm-v"], HudZone(marks: 0, flareNow: true))
        XCTAssertNil(map["fot-h"])   // the removed mark is not on the map
        XCTAssertEqual(HudRules.mapLine(map), "3 märken · besvär på 2 ställen")
        XCTAssertEqual(HudRules.figure(d, person: erik, today: today), "3 märken · 1 besvär")
    }

    func testFlareLinesAndTriggerCountsOnlyCount() {
        let d = data
        let f = d.skinFlares.first { $0.id == "flare_eksem" }!
        XCTAssertEqual(HudRules.flareLine(f, today: today), "Eksem · 5 av 10 · pågår")
        XCTAssertEqual(HudRules.usedLine(f, d), "Mjukgörande kräm morgon och kväll · hjälpte lite")
        let t = HudRules.triggerCounts(d, person: erik)
        XCTAssertEqual(t.first?.key, "kyla"); XCTAssertEqual(t.first?.count, 2)
    }

    func testSunscreenAgeAndSunburnsByYear() {
        let d = data
        let old = d.sunscreens.first { $0.id == "sun2" }!, fresh = d.sunscreens.first { $0.id == "sun1" }!
        XCTAssertTrue(HudRules.isOld(old, today: today)); XCTAssertFalse(HudRules.isOld(fresh, today: today))
        XCTAssertTrue(HudRules.sunscreenLine(old, today: today).contains("öppnad för mer än 12 månader sedan"))
        XCTAssertEqual(HudRules.sunscreens(d, person: maria).map(\.id), ["sun1"])   // the shared one reaches both
        XCTAssertEqual(HudRules.sunburnsByYear(d, person: erik).map(\.count).reduce(0, +), 2)
    }

    func testChecksAndTodayLines() {
        var d = data
        // Checked 20 days ago: nothing due.
        XCTAssertTrue(HudRules.todayItems(d, person: erik, today: today).filter { $0.kind == .skinCheck }.isEmpty)
        // Three months and a day later: due, with the marks whose newest photo is older than three months.
        let later = Day.adding(today, months: 3, days: 1)!
        let due = HudRules.todayItems(d, person: erik, today: later).first { $0.kind == .skinCheck }
        XCTAssertEqual(due?.text, "Dags för hudkollen · 3 märken att fotografera")
        // Doctor: last visit 330 days ago → due after 12 months, not before; a booked visit hides it.
        XCTAssertTrue(HudRules.todayItems(d, person: erik, today: today).filter { $0.kind == .skinDoctor }.isEmpty)
        let docDay = Day.adding(today, days: 40)!
        XCTAssertEqual(HudRules.todayItems(d, person: erik, today: docDay).filter { $0.kind == .skinDoctor }.count, 1)
        d.timeline.append(TimelineEntry(id: "v_book", meta: Sample.meta(erik), day: Day.adding(docDay, days: 10)!, kind: "hudlakare", title: "Hudkoll", status: "bokad"))
        XCTAssertTrue(HudRules.todayItems(d, person: erik, today: docDay).filter { $0.kind == .skinDoctor }.isEmpty)
        // Nobody with no marks gets either line.
        var empty = AppData(); empty.people = d.people
        XCTAssertTrue(HudRules.todayItems(empty, person: "", today: today).isEmpty)
    }

    func testUVScaleFromTheFacts() {
        let f = HudFacts.shared
        XCTAssertEqual(f.uvLevels.count, 5); XCTAssertEqual(f.abcde.count, 5); XCTAssertEqual(f.skinTypes.count, 6)
        XCTAssertEqual(UVRules.line(6.6), "UV 7 · Hög")
        XCTAssertEqual(UVRules.line(2.2), "UV 2 · Låg")
        XCTAssertTrue(UVRules.isStrong(5.6)); XCTAssertFalse(UVRules.isStrong(5.4))
        XCTAssertTrue(UVRules.needsProtection(3))
        let days = [UVDay(day: "2026-12-01", max: 9), UVDay(day: "2026-12-03", max: 7), UVDay(day: "2026-12-02", max: 2)]
        XCTAssertEqual(UVRules.strongDays(days, today: today).map(\.day), ["2026-12-03"])
        XCTAssertFalse(UVRules.morningText(days[1]).contains("Erik"))
        XCTAssertEqual(HudRules.skinTypeWord("2").prefix(12), "Hudtyp II · ")
    }

    func testClaudeReplyIsCleanedAndWrittenOntoThePhoto() {
        let r = SkinCompareReply.parse("Svar: {\"changes\":[\" Större \",\"\"],\"a\":\"JA\",\"b\":\"kanske\",\"c\":\"nej\",\"d\":\"kan inte ses\",\"e\":\"ja\"}")!
        XCTAssertEqual(r.changes, ["Större"])
        XCTAssertEqual(r.abcde, ["a": "ja", "b": "kan inte ses", "c": "nej", "d": "kan inte ses", "e": "ja"])
        let p = r.applied(to: SkinPhoto(id: "n"), comparedTo: "o")
        XCTAssertTrue(p.isCompared); XCTAssertEqual(p.comparedTo, "o")
        XCTAssertNil(SkinCompareReply.parse("inget json"))
    }

    func testDoctorPageHoldsFactsOnly() {
        let page = HudRules.doctorPage(data, person: erik, today: today)
        XCTAssertEqual(page.marks.count, 3)
        let sk = page.marks.first { $0.mark.id == "mark_skuldra" }!
        XCTAssertEqual(sk.first?.id, "sp_skuldra1"); XCTAssertEqual(sk.latest?.id, "sp_skuldra3"); XCTAssertEqual(sk.compared?.id, "sp_skuldra3")
        XCTAssertEqual(page.flares.map(\.flare.id), ["flare_eksem", "flare_utslag", "flare_eksem_old"])
        XCTAssertFalse(page.lastDoctor.isEmpty)
        XCTAssertTrue(page.skinType.hasPrefix("Hudtyp II"))
    }
}

import XCTest
@testable import HealthCore

final class KroppsvardTests: XCTestCase {
    let today = "2026-12-01"
    var data: AppData { var d = AppData(); d.people = [Person(id: Sample.erik, name: "Erik"), Person(id: Sample.maria, name: "Maria")]; Sample.addKroppsvard(to: &d, today: today); return d }

    func testZonesAreUniqueSidedAndInsideTheFigure() {
        XCTAssertEqual(Set(BodyZone.all.map(\.key)).count, BodyZone.all.count)
        for z in BodyZone.all {
            XCTAssertTrue(z.front != nil || z.back != nil, z.key)
            for r in [z.front, z.back].compactMap({ $0 }) { XCTAssertTrue(r.x >= 0 && r.x + r.w <= 100 && r.y >= 0 && r.y + r.h <= 220, z.key) }
        }
        // Front: their right on the viewer's left. Back: their right on the viewer's right.
        let r = BodyZone.of("axel-h")!, l = BodyZone.of("axel-v")!
        XCTAssertLessThan(r.front!.midX, 50); XCTAssertGreaterThan(l.front!.midX, 50)
        XCTAssertGreaterThan(r.back!.midX, 50); XCTAssertLessThan(l.back!.midX, 50)
        XCTAssertEqual(BodyZone.word("axel-h"), "Axel, höger"); XCTAssertEqual(BodyZone.word("landrygg"), "Ländrygg"); XCTAssertEqual(BodyZone.word("ny-zon"), "ny-zon")
    }

    func testPainLineShadeAndMap() {
        let d = data
        let pts = KroppsvardRules.points(zone: "landrygg", d, person: Sample.erik, today: today)
        // 300 days: 6→3, 40: 7→4, 20: note 5, 1: 7→3 — oldest first, before before after.
        XCTAssertEqual(pts.map(\.pain), [6, 3, 7, 4, 5, 7, 3])
        XCTAssertEqual(pts.first?.source, .before)
        XCTAssertEqual(KroppsvardRules.shade(zone: "landrygg", d, person: Sample.erik, today: today), .low)
        XCTAssertEqual(KroppsvardRules.shade(zone: "fot-h", d, person: Sample.erik, today: today), .history)   // 500 days old
        XCTAssertEqual(KroppsvardRules.shade(zone: "huvud", d, person: Sample.erik, today: today), .none)
        XCTAssertEqual(KroppsvardRules.shade(zone: "kna-v", d, person: Sample.erik, today: today), .low)
        // The booked visit is not counted, and Maria's massage is not Erik's.
        XCTAssertEqual(KroppsvardRules.zoneLine(zone: "landrygg", d, person: Sample.erik, today: today), "3 behandlingar · senast 3 av 10 (2026-11-30)")
        XCTAssertEqual(KroppsvardRules.coming(d, person: Sample.erik, today: today).map(\.id), ["v_kropp6"])
        XCTAssertNil(KroppsvardRules.map(d, person: Sample.erik, today: today)["huvud"])
        XCTAssertEqual(KroppsvardRules.painText(d.timeline.first { $0.id == "v_kropp4" }!), "före 7 → efter 4")
        XCTAssertEqual(KroppsvardRules.figure(d, person: Sample.erik, today: today), "5 behandlingar · 1 övning")
    }

    func testExercisesTicksAndReminders() {
        var d = data
        let cat = d.exercises.first { $0.id == "ex_cat" }!
        XCTAssertEqual(KroppsvardRules.weekLine(cat, today: today), "5 av 7 dagar senaste veckan")
        let ticked = KroppsvardRules.toggled(cat, day: today)
        XCTAssertTrue(KroppsvardRules.isDone(ticked, day: today))
        XCTAssertFalse(KroppsvardRules.isDone(KroppsvardRules.toggled(ticked, day: today), day: today))
        XCTAssertEqual(KroppsvardRules.active(d, person: Sample.erik, today: today).map(\.id), ["ex_cat"])
        XCTAssertEqual(KroppsvardRules.ended(d, person: Sample.erik, today: today).map(\.id), ["ex_band"])
        XCTAssertEqual(KroppsvardRules.amountLine(cat), "10 gånger · 2 gånger om dagen")
        XCTAssertTrue(KroppsvardRules.reminders(d, today: today).isEmpty)
        d.people[0].exerciseReminder = "07:30"; d.people[1].exerciseReminder = "25:00"
        XCTAssertEqual(KroppsvardRules.reminders(d, today: today), [.init(personID: Sample.erik, hour: 7, minute: 30, identifier: "ex-" + Sample.erik)])
    }

    func testNextDayQuestionAndFileRoundTrip() throws {
        let d = data
        XCTAssertEqual(KroppsvardRules.askNextDay(d, person: Sample.erik, today: today).map(\.id), ["v_kropp5"])
        XCTAssertEqual(KroppsvardRules.todayItems(d, person: Sample.erik, today: today).map(\.text), ["Hur kändes dagen efter? Kiropraktor, ländrygg"])
        XCTAssertGreaterThanOrEqual(AppData.currentFormat, 4)
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.painNotes, d.painNotes); XCTAssertEqual(back.exercises, d.exercises)
        XCTAssertEqual(back.timeline.first { $0.id == "v_kropp4" }?.bodyZones, ["landrygg", "sate-h"])
        // An old visit without the new fields still reads.
        let old = #"{"id":"v1","day":"2020-01-01","kind":"kiropraktor"}"#
        let v = try JSONDecoder.app.decode(TimelineEntry.self, from: Data(old.utf8))
        XCTAssertEqual(v.bodyZones, []); XCTAssertNil(v.painBefore); XCTAssertEqual(v.nextDay, "")
    }

    func testTherapistViewIsFiveNewestOfThatPerson() {
        let d = data
        let v = KroppsvardRules.therapistView(d, person: Sample.erik, today: today)
        XCTAssertLessThanOrEqual(v.lastFive.count, 5); XCTAssertFalse(v.lastFive.isEmpty)
        XCTAssertEqual(v.lastFive.map(\.day), v.lastFive.map(\.day).sorted(by: >))
        XCTAssertTrue(v.lastFive.allSatisfy { $0.meta.personID == Sample.erik })
        XCTAssertTrue(v.points.allSatisfy { $0.day > "2025-12-01" })
        XCTAssertEqual(Set(v.points.map(\.id)).count, v.points.count)
    }
}

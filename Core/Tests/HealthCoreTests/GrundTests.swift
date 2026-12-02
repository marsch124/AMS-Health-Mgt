import XCTest
@testable import HealthCore

final class GrundTests: XCTestCase {
    private let quick: UInt32 = 1_000   // few rounds so the tests take seconds

    func testSealThenOpenGivesTheSameBytes() throws {
        let plain = Export.pack([Export.Entry(path: "health.json", data: Data("{\"a\":1}".utf8)), Export.Entry(path: "original/Erik Testsson/a.pdf", data: Data((0..<5000).map { UInt8($0 % 251) }))])
        let sealed = try Export.seal(plain, passphrase: "en lång lösenfras", rounds: quick)
        XCTAssertNotEqual(sealed, plain)
        let back = try Export.open(sealed, passphrase: "en lång lösenfras")
        XCTAssertEqual(back, plain)
        XCTAssertEqual(try Export.unpack(back).map(\.path), ["health.json", "original/Erik Testsson/a.pdf"])
    }

    func testAWrongPassphraseFails() throws {
        let sealed = try Export.seal(Data("hemligt".utf8), passphrase: "rätt lösenfras", rounds: quick)
        XCTAssertThrowsError(try Export.open(sealed, passphrase: "fel lösenfras")) { XCTAssertEqual($0 as? Export.Failure, .wrongPassphraseOrChanged) }
    }

    func testAChangedByteFailsAnywhere() throws {
        let sealed = try Export.seal(Data("hemligt innehåll".utf8), passphrase: "rätt lösenfras", rounds: quick)
        for i in [0, 9, 14, 20, 30, sealed.count - 1] {   // magic, rounds, salt, nonce, cipher, tag
            var bad = sealed
            bad[i] ^= 0x01
            XCTAssertThrowsError(try Export.open(bad, passphrase: "rätt lösenfras"), "byte \(i)")
        }
    }

    func testTooShortPassphraseIsRefusedAndTheTwoMustMatch() {
        XCTAssertThrowsError(try Export.seal(Data(), passphrase: "kort", rounds: quick))
        XCTAssertNotNil(Export.problem(with: "kort", again: "kort"))
        XCTAssertNotNil(Export.problem(with: "en lång lösenfras", again: "en lång lösenfraz"))
        XCTAssertNil(Export.problem(with: "en lång lösenfras", again: "en lång lösenfras"))
    }

    func testAPathCannotClimbOutOfTheUnpackFolder() {
        XCTAssertNil(Export.safePath("../x")); XCTAssertNil(Export.safePath("/etc/x")); XCTAssertNil(Export.safePath("a/../../x"))
        XCTAssertEqual(Export.safePath("original/Erik Testsson/a.pdf"), "original/Erik Testsson/a.pdf")
    }

    // MARK: Reminder text

    func testTheNotificationNeverNamesAnythingHealthRelated() {
        let data = Sample.make()
        let words = Set(data.doses.map(\.product) + data.doses.flatMap(\.diseases) + data.labs.map(\.analysis) + data.people.map(\.hypersensitivity)
                        + ["vaccin", "dos", "blod", "läkemedel", "sjuk", "Penicillin"]).filter { !$0.isEmpty }
        for n in [1, 2, 7, 30] {
            let t = Reminders.text(count: n).lowercased()
            for w in words { XCTAssertFalse(t.contains(w.lowercased()), "\(t) contains \(w)") }
        }
        XCTAssertEqual(Reminders.text(count: 1), "Du har 1 sak i morgon.")
        XCTAssertEqual(Reminders.text(count: 2), "Du har 2 saker i morgon.")
    }

    func testOneReminderIsPlannedOnlyForADayThatHasSomething() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let data = Sample.make()
        // The sample has a dose planned for 2026-12-28: the evening before is 2026-12-27 at 20:00.
        let evening = cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 9))!
        let plan = Reminders.plan(data, now: evening, time: "20:00", calendar: cal)
        XCTAssertEqual(plan?.day, "2026-12-28")
        XCTAssertGreaterThanOrEqual(plan?.count ?? 0, 1)
        XCTAssertEqual(cal.component(.hour, from: plan!.fire), 20)
        XCTAssertEqual(Reminders.plan(AppData(), now: evening, time: "20:00", calendar: cal)?.count, nil, "an empty day gives nothing")
        XCTAssertNil(Reminders.plan(data, now: evening, time: "", calendar: cal), "empty time = off")
    }

    // MARK: What "delete a person" covers is built from the data

    func testTheDeleteListComesFromTheData() {
        let d = Sample.make()
        let items = Erase.covers(d, personID: Sample.erik, logLines: 12, safetyCopies: 3)
        XCTAssertEqual(items.map(\.count), [Erase.recordCount(d, personID: Sample.erik), 12, 3, Erase.paperFiles(d, personID: Sample.erik).count, 0, 0, 0])
        XCTAssertEqual(items[3].count, 3)
        XCTAssertGreaterThan(items[0].count, 10)
        XCTAssertEqual(Erase.recordCount(d, personID: "nobody"), 0)
        XCTAssertFalse(Erase.cannotReach.isEmpty)
    }

    func testErasedNameStillListedAsOthersEmergencyContact() {
        var d = Sample.make()
        XCTAssertEqual(Erase.contactMentions(d, personID: Sample.erik), d.people.filter { $0.id != Sample.erik && $0.emergencyContacts.contains { $0.name.lowercased() == "erik testsson" } }.map(\.name))
        guard let i = d.people.firstIndex(where: { $0.id == Sample.maria }), let erik = d.people.first(where: { $0.id == Sample.erik }) else { return XCTFail() }
        d.people[i].emergencyContacts = [EmergencyContact(name: "  " + erik.name.uppercased() + " ", relation: "make", phone: "")]
        XCTAssertEqual(Erase.contactMentions(d, personID: Sample.erik), [d.people[i].name])
        XCTAssertFalse(Erase.contactMentions(d, personID: "nobody").contains("x"))
    }

    func testErasingEmptiesThePersonAndLeavesTheOtherAlone() {
        let d = Sample.make()
        let gone = Erase.blanked(d, personID: Sample.erik)
        XCTAssertNil(gone.person(Sample.erik))
        XCTAssertTrue(gone.of(gone.doses, Sample.erik).isEmpty)
        XCTAssertEqual(gone.doses.count, d.doses.count, "tombstones stay so the removal reaches other devices")
        for t in gone.doses where t.meta.deletedAt != nil { XCTAssertEqual(t.product, "") }
        XCTAssertTrue(gone.papers.allSatisfy { $0.meta.deletedAt == nil || ($0.file.isEmpty && $0.title.isEmpty) })
        XCTAssertEqual(gone.person(Sample.maria)?.name, "Maria Testsson")
        // A device still holding the old data cannot bring it back: the tombstone is newer.
        XCTAssertNil(AppData.merged(d, gone).person(Sample.erik))
        let cut = Erase.stripped(d, personID: Sample.erik)
        XCTAssertEqual(Erase.recordCount(cut, personID: Sample.erik), 0)
        XCTAssertNotNil(cut.person(Sample.maria))
    }

    func testTheLogLosesOnlyThePersonsLines() {
        func line(_ p: String) -> String {
            let l = ChangeLine(by: "Erik", device: "Mac", kind: "Vaccindos", recordID: "r_" + p, personID: p, action: "ny", after: "{}")
            return String(data: try! JSONEncoder.line.encode(l), encoding: .utf8)!
        }
        let text = [line("a"), line("b"), line("a")].joined(separator: "\n") + "\n"
        let r = Erase.filterLog(text, personID: "a")
        XCTAssertEqual(r.removed, 2)
        XCTAssertEqual(r.text.split(separator: "\n").count, 1)
    }

    // MARK: Build expiry and safety words

    func testATestBuildWarnsFromFifteenDaysBefore() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let built = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 12))!
        XCTAssertEqual(Day.text(BuildExpiry.lastDay(built: built, calendar: cal)), "2027-02-28")
        XCTAssertEqual(BuildExpiry.line(built: built, calendar: cal), "Den här versionen fungerar till 2027-02-28.")
        let day = { (n: Int) in cal.date(byAdding: .day, value: n, to: built)! }
        XCTAssertNil(BuildExpiry.warning(built: built, now: day(74), calendar: cal))
        XCTAssertNotNil(BuildExpiry.warning(built: built, now: day(75), calendar: cal))
        XCTAssertTrue(BuildExpiry.warning(built: built, now: day(80), calendar: cal)!.contains("om 10 dagar"))
        XCTAssertTrue(BuildExpiry.warning(built: built, now: day(95), calendar: cal)!.contains("slutat gälla"))
    }

    func testSafetyWords() {
        XCTAssertEqual(Safety.summary(["people": 2, "doses": 9, "labs": 27, "papers": 3]), "2 personer · 9 doser · 27 blodvärden · 3 dokument")
        XCTAssertEqual(Safety.summary(["people": 1, "doses": 1, "labs": 1, "papers": 1]), "1 person · 1 dos · 1 blodvärde · 1 dokument")
        let now = Date(), old = Calendar.current.date(byAdding: .day, value: -400, to: now)!
        XCTAssertTrue(Safety.proofLine(last: old, now: now).contains("mer än ett år"))
        XCTAssertFalse(Safety.proofLine(last: now, now: now).contains("mer än ett år"))
        XCTAssertEqual(ChangeWords.plain("day: 2022-06-30 → 2022-07-01"), "dag: 2022-06-30 → 2022-07-01")
    }
}

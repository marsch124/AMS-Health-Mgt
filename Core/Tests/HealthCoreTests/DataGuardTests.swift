import XCTest
@testable import HealthCore

final class DataGuardTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    func day(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }

    func testARestoreHoldsAgainstTheOtherDevicesNewerVersions() {
        // Yesterday's copy has dose d1 = "FSME-Immun". Since then a wrong change reached every device: d1 changed, d2 added, d0 removed.
        var copy = AppData()
        copy.doses = [VaccineDose(id: "d1", meta: Meta(personID: "p1", now: day(0)), product: "FSME-Immun"), VaccineDose(id: "d0", meta: Meta(personID: "p1", now: day(0)), product: "Twinrix")]
        var bad = copy
        bad.doses[0].product = "WRONG"; bad.doses[0].meta.modifiedAt = day(1)
        bad.doses[1].meta.deletedAt = day(1); bad.doses[1].meta.modifiedAt = day(1)
        bad.doses.append(VaccineDose(id: "d2", meta: Meta(personID: "p1", now: day(1)), product: "Added by mistake"))
        let r = DataGuard.restored(copy: copy, current: bad, now: day(2), by: "Erik")
        XCTAssertEqual(r.removed, 1); XCTAssertEqual(r.broughtBack, 2)
        // The other device still holds the bad versions and merges them in on its next save — the restore must win.
        for merged in [AppData.merged(bad, r.data), AppData.merged(r.data, bad)] {
            let live = merged.doses(for: "p1")
            XCTAssertEqual(Set(live.map(\.product)), ["FSME-Immun", "Twinrix"], "the restored versions win; the mistake stays removed")
            XCTAssertEqual(merged.doses.first { $0.id == "d2" }?.isRemoved, true, "removed with a tombstone, not silently dropped")
        }
    }

    func testARemovedRecordLosesItsContentAfterThirtyDaysButItsTombstoneStays() {
        var d = AppData()
        var gone = LabValue(id: "l1", meta: Meta(personID: "p1", now: day(0)), analysis: "B-HbA1c", printed: "36")
        gone.meta.deletedAt = day(1); gone.meta.modifiedAt = day(1)
        d.labs = [gone, LabValue(id: "l2", meta: Meta(personID: "p1", now: day(0)), analysis: "S-TSH", printed: "2,1")]
        XCTAssertFalse(DataGuard.blankOldTombstones(d, now: day(20)).changed, "within the undo time nothing is touched")
        let after = DataGuard.blankOldTombstones(d, now: day(40))
        XCTAssertTrue(after.changed)
        XCTAssertEqual(after.data.labs[0].analysis, ""); XCTAssertEqual(after.data.labs[0].printed, "")
        XCTAssertEqual(after.data.labs[0].isRemoved, true); XCTAssertEqual(after.data.labs[0].meta.personID, "p1")
        XCTAssertEqual(after.data.labs[1].analysis, "S-TSH", "a live record is never touched")
        XCTAssertFalse(DataGuard.blankOldTombstones(after.data, now: day(41)).changed, "done once — no endless saving")
        // Two devices doing it on different days end up with the very same record, and the old full version cannot win.
        let other = DataGuard.blankOldTombstones(d, now: day(90)).data
        XCTAssertEqual(other.labs[0], after.data.labs[0])
        XCTAssertEqual(AppData.merged(d, after.data).labs[0].analysis, "")
        XCTAssertEqual(AppData.merged(after.data, d).labs[0].analysis, "")
    }

    func testAnErasedPersonStaysErasedWhenAnOldDeviceBringsRecordsBack() {
        var d = AppData()
        d.erasedPersonIDs = ["p2"]
        d.people = [Person(id: "p1", meta: Meta(now: day(0)), name: "Erik Testsson"), Person(id: "p2", meta: Meta(now: day(0)), name: "Maria Testsson")]
        d.doses = [VaccineDose(id: "d1", meta: Meta(personID: "p2", now: day(5)), product: "Shingrix"), VaccineDose(id: "d2", meta: Meta(personID: "p1", now: day(5)), product: "FSME-Immun")]
        let e = DataGuard.enforceErased(d, now: day(6))
        XCTAssertTrue(e.changed)
        XCTAssertEqual(e.data.livePeople.map(\.id), ["p1"])
        XCTAssertEqual(e.data.doses[0].product, ""); XCTAssertTrue(e.data.doses[0].isRemoved); XCTAssertEqual(e.data.doses[0].meta.personID, "")
        XCTAssertEqual(e.data.doses[1].product, "FSME-Immun")
        XCTAssertFalse(DataGuard.enforceErased(e.data, now: day(7)).changed)
        XCTAssertTrue(DataGuard.isErased(VaccineDose(meta: Meta(personID: "p2")), in: d)); XCTAssertFalse(DataGuard.isErased(VaccineDose(meta: Meta(personID: "p1")), in: d))
        // A restore of an old copy does not bring an erased person back either.
        var copy = AppData(); copy.people = d.people; copy.doses = d.doses
        XCTAssertEqual(DataGuard.restored(copy: copy, current: e.data, now: day(8), by: "Erik").data.livePeople.map(\.id), ["p1"])
    }
}

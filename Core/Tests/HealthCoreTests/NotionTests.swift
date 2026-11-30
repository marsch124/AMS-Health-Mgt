import XCTest
@testable import HealthCore

final class NotionTests: XCTestCase {
    let map = ["P1": Sample.erik, "P2": Sample.maria]
    let today = "2026-11-30"

    func fixture() throws -> NotionExport {
        let url = Bundle.module.resourceURL!.appendingPathComponent("Fixtures/notion/notion-export.json")
        return try NotionExport.decode(Data(contentsOf: url))
    }
    func plan(_ e: NotionExport, _ have: AppData = AppData()) -> NotionPlan { NotionImport.plan(e, peopleMap: map, existing: have, today: today) }

    /// Stamps and stores like `Store.putAll`: new createdAt, modifiedAt now, changedBy the operator.
    func apply(_ p: NotionPlan, to d: inout AppData, at now: Date = Date()) {
        func put<T: Record>(_ list: inout [T], _ rs: [T]) {
            for var r in rs {
                r.meta.modifiedAt = now; r.meta.changedBy = "Erik"
                if r.meta.createdAt == .distantPast { r.meta.createdAt = now }
                if let i = list.firstIndex(where: { $0.id == r.id }) { list[i] = r } else { list.append(r) }
            }
        }
        put(&d.timeline, p.visits); put(&d.doses, p.doses); put(&d.conditions, p.conditions); put(&d.medicines, p.medicines); put(&d.ownCare, p.ownCare); put(&d.papers, p.pagePapers)
    }

    // MARK: mapping

    func testVisitKindsAndStatusesAreMapped() throws {
        let p = plan(try fixture())
        func v(_ n: String) -> TimelineEntry { p.visits.first { $0.id == "notion_" + n }! }
        XCTAssertEqual(v("v01").kind, "kiropraktor"); XCTAssertEqual(v("v02").kind, "tandlakare"); XCTAssertEqual(v("v03").kind, "lakarbesok")
        XCTAssertEqual(v("v04").kind, "vaccination"); XCTAssertEqual(v("v11").kind, "samtal"); XCTAssertEqual(v("v12").kind, "massage")
        XCTAssertEqual(v("v13").kind, "halsokontroll"); XCTAssertEqual(v("v14").kind, "blodprov"); XCTAssertEqual(v("v15").kind, "fystest")
        XCTAssertEqual(v("v16").kind, "ansiktsbehandling"); XCTAssertEqual(v("v17").kind, "kinaterapi"); XCTAssertEqual(v("v18").kind, "webbmote"); XCTAssertEqual(v("v19").kind, "annat")
        XCTAssertEqual(v("v01").status, "klar"); XCTAssertEqual(v("v10").status, "planerad"); XCTAssertEqual(v("v20").status, "bokad"); XCTAssertEqual(v("v23").status, "pagar")
        XCTAssertEqual(v("v19").status, "klar", "no status and a past day = klar")
    }
    func testAFutureDayIsPlannedAndItsDoseIsNotGiven() throws {
        let p = plan(try fixture())
        XCTAssertEqual(p.visits.first { $0.id == "notion_v21" }?.status, "planerad")
        XCTAssertEqual(p.doses.first { $0.id == "notion_dose_v10" }?.given, false)
        XCTAssertEqual(p.doses.first { $0.id == "notion_dose_v04" }?.given, true)
    }
    func testVisitFieldsPersonsAndOrigin() throws {
        let p = plan(try fixture())
        let v = p.visits.first { $0.id == "notion_v01" }!
        XCTAssertEqual(v.cost, 650); XCTAssertEqual(v.contact, "Exempel Kiropraktik"); XCTAssertEqual(v.text, "Performed Treatment\n\nJustering av ländrygg.")
        XCTAssertEqual(v.conditionIDs, ["notion_cond_c1"]); XCTAssertEqual(v.meta.personID, Sample.erik)
        XCTAssertEqual(v.meta.provenance, .typed); XCTAssertEqual(v.meta.origin, "Notion")
        XCTAssertEqual(p.visits.first { $0.id == "notion_v02" }?.meta.personID, Sample.maria)
        XCTAssertEqual(p.visits.first { $0.id == "notion_v24" }?.meta.personID, "", "empty user = shared")
    }
    func testConditionsMedicinesOwnCareAndPages() throws {
        let p = plan(try fixture())
        let c = p.conditions.first { $0.id == "notion_cond_c1" }!
        XCTAssertEqual(c.status, "Mild - Treatment successful"); XCTAssertFalse(c.statedByDoctor); XCTAssertEqual(c.meta.origin, "Notion")
        XCTAssertEqual(p.conditions.first { $0.id == "notion_cond_c2" }?.types, ["Allergi"], "emoji stripped")
        let m1 = p.medicines.first { $0.id == "notion_med_m1" }!
        XCTAssertEqual(m1.meta.personID, Sample.erik, "AMS = MS"); XCTAssertEqual(m1.form, "tablett"); XCTAssertEqual(m1.area, "Allergy")
        XCTAssertEqual(m1.conditionIDs, ["notion_cond_c2"]); XCTAssertEqual(m1.visitIDs, ["notion_v03"])
        XCTAssertEqual(p.medicines.first { $0.id == "notion_med_m2" }?.form, "spray"); XCTAssertEqual(p.medicines.first { $0.id == "notion_med_m3" }?.form, "salva")
        XCTAssertEqual(p.medicines.first { $0.id == "notion_med_m4" }?.form, "flytande"); XCTAssertEqual(p.medicines.first { $0.id == "notion_med_m5" }?.form, "ögondroppar")
        let o = p.ownCare.first { $0.id == "notion_care_o1" }!
        XCTAssertEqual(o.conditionIDs, ["notion_cond_c1"]); XCTAssertEqual(o.dosage, ["M = Morning"])
        let page = p.pagePapers.first { $0.id == "notion_page_p1" }!
        XCTAssertEqual(page.kind, "anteckning"); XCTAssertEqual(p.pageTexts[page.id], "Tänder\n\nBorsta två gånger om dagen.\nTandtråd på kvällen.")
    }
    func testFilesBecomeJobsAndReceiptsStayReceipts() throws {
        let p = plan(try fixture())
        let card = p.fileJobs.first { $0.name == "vaccinkort.pdf" }!
        XCTAssertEqual(Set(card.owners.map(\.id)), ["notion_v04", "notion_dose_v04"]); XCTAssertFalse(card.isReceipt); XCTAssertEqual(card.paperKind, "vaccination")
        let receipt = p.fileJobs.first { $0.name == "kvitto.pdf" }!
        XCTAssertTrue(receipt.isReceipt); XCTAssertEqual(receipt.owners.map(\.id), ["notion_v04"]); XCTAssertEqual(receipt.paperKind, "kvitto")
        XCTAssertEqual(card.day, "2023-10-12"); XCTAssertEqual(card.personID, Sample.maria)
    }
    func testCountsPerPersonAndKind() throws {
        let p = plan(try fixture())
        XCTAssertEqual(p.total(.visit).found, 25); XCTAssertEqual(p.total(.dose).found, 7); XCTAssertEqual(p.total(.condition).found, 4)
        XCTAssertEqual(p.total(.medicine).found, 5); XCTAssertEqual(p.total(.ownCare).found, 4); XCTAssertEqual(p.total(.page).found, 3)
        XCTAssertEqual(p.row(Sample.maria, .dose)?.new, 3); XCTAssertEqual(p.totalNew, 48)
    }

    // MARK: vaccine title rules, one by one

    func testRuleBaltros() {
        let r = NotionImport.readVaccine(title: "Vaccination Bältros 1 (3)", body: "")
        XCTAssertEqual(r.diseases, ["baltros"]); XCTAssertEqual(r.doseNumber, 1); XCTAssertEqual(r.seriesTotal, 3); XCTAssertEqual(r.product, ""); XCTAssertEqual(r.doseLabel, "Dos 1")
    }
    func testRuleCovidHash() {
        let a = NotionImport.readVaccine(title: "COVID Vaccin #03", body: "")
        XCTAssertEqual(a.diseases, ["covid19"]); XCTAssertEqual(a.doseNumber, 3); XCTAssertEqual(a.seriesTotal, 0)
        let b = NotionImport.readVaccine(title: "Tagit COVID Vaccin #05", body: "")
        XCTAssertEqual(b.diseases, ["covid19"]); XCTAssertEqual(b.doseNumber, 5)
    }
    func testRuleWordsAndDescription() {
        let a = NotionImport.readVaccine(title: "Hepatit", body: "Tredje dosen av tre för ett långt skydd")
        XCTAssertEqual(a.doseNumber, 3); XCTAssertEqual(a.seriesTotal, 3)
        let b = NotionImport.readVaccine(title: "Säsongsinfluens", body: NotionImport.join(["Vaxigrip", ""]))
        XCTAssertEqual(b.product, "Vaxigrip"); XCTAssertEqual(b.diseases, ["influensa"])
    }
    func testRuleTbe() {
        let a = NotionImport.readVaccine(title: "TBE 2 (3)", body: "")
        XCTAssertEqual(a.diseases, ["tbe"]); XCTAssertEqual(a.doseNumber, 2); XCTAssertEqual(a.seriesTotal, 3)
        let b = NotionImport.readVaccine(title: "TBE-vaccin", body: "")
        XCTAssertEqual(b.diseases, ["tbe"]); XCTAssertEqual(b.doseNumber, 0, "no number written = empty, never guessed")
    }
    func testRuleProductFromBodyLine() {
        let r = NotionImport.readVaccine(title: "COVID Vaccin #03", body: "Pfizer - COMIRNATY Original/Omicron BA.4-5")
        XCTAssertEqual(r.product, "Comirnaty")
        XCTAssertEqual(NotionImport.readVaccine(title: "Vaccin", body: "Spikevax 50 mikrogram").product, "Spikevax")
        XCTAssertEqual(NotionImport.readVaccine(title: "Boostrix idag", body: "").product, "Boostrix")
    }
    func testRuleDiseaseFromProductWhenTitleSaysNone() {
        XCTAssertEqual(NotionImport.readVaccine(title: "Vaccination", body: "Twinrix").diseases, ["hepatit-a", "hepatit-b"])
        XCTAssertEqual(NotionImport.readVaccine(title: "Vaccination", body: "diTeBooster").diseases, ["difteri", "stelkramp"])
        XCTAssertEqual(NotionImport.readVaccine(title: "Vaccination", body: "Något oläsligt").diseases, [])
        XCTAssertEqual(NotionImport.readVaccine(title: "Vaccination", body: "Mot polio och stelkramp").diseases, [], "two diseases in the body = not guessed")
    }
    func testRuleBatchWords() {
        XCTAssertEqual(NotionImport.readVaccine(title: "TBE", body: "Batch: AB12345").batch, "AB12345")
        XCTAssertEqual(NotionImport.readVaccine(title: "TBE", body: "Batchnr FK1234").batch, "FK1234")
        XCTAssertEqual(NotionImport.readVaccine(title: "TBE", body: "FSME-Immun Lot VNR1B07").batch, "VNR1B07")
        XCTAssertEqual(NotionImport.readVaccine(title: "TBE", body: "inget här").batch, "")
    }
    func testRuleYearIsNeverADose() {
        let r = NotionImport.readVaccine(title: "Vaccination 2022 (3)", body: "")
        XCTAssertEqual(r.doseNumber, 0)
    }
    func testRuleBoosterAndDosWords() {
        XCTAssertEqual(NotionImport.readVaccine(title: "Stelkramp påfyllnad", body: "").doseLabel, "Påfyllnadsdos")
        let r = NotionImport.readVaccine(title: "Hepatit B", body: "Dos 2 av 3")
        XCTAssertEqual(r.doseNumber, 2); XCTAssertEqual(r.seriesTotal, 3)
    }
    func testVaccineVisitsBecomeDosesAndOpenTodos() throws {
        let p = plan(try fixture())
        let d = p.doses.first { $0.id == "notion_dose_v05" }!
        XCTAssertEqual(d.product, "Comirnaty"); XCTAssertEqual(d.diseases, ["covid19"]); XCTAssertEqual(d.doseNumber, 3); XCTAssertEqual(d.batch, "FK1234"); XCTAssertEqual(d.place, "Exempelvaccin")
        XCTAssertEqual(d.meta.origin, "Notion"); XCTAssertEqual(d.meta.provenance, .typed)
        let unreadable = p.doses.first { $0.id == "notion_dose_v09" }!
        XCTAssertEqual(unreadable.product, ""); XCTAssertEqual(unreadable.diseases, []); XCTAssertEqual(unreadable.doseNumber, 0)
        let todo = p.todo.first { $0.recordID == "notion_dose_v09" }
        XCTAssertEqual(todo?.missing, ["vaccin", "sjukdom", "dosnummer", "batchnummer"])
        XCTAssertNil(p.todo.first { $0.recordID == "notion_dose_v07" }, "a fully read dose is not listed")
        XCTAssertEqual(p.todo.first { $0.recordID == "notion_v22" }?.missing, ["datum"])
    }

    // MARK: a second import, and the app's own edits

    func testSecondPlanChangesNothing() throws {
        let e = try fixture()
        var data = AppData()
        apply(plan(e), to: &data)
        let again = plan(e, data)
        XCTAssertEqual(again.writeCount, 0); XCTAssertEqual(again.totalNew, 0); XCTAssertEqual(again.totalChanged, 0); XCTAssertEqual(again.totalUntouched, 0)
        XCTAssertEqual(again.total(.visit).unchanged, 25)
    }
    func testAChangeInNotionIsWrittenAndKeepsCreatedAtAndPaperLinks() throws {
        var e = try fixture()
        var data = AppData()
        let first = Date(timeIntervalSince1970: 1_000)
        apply(plan(e), to: &data, at: first)
        let i = data.timeline.firstIndex { $0.id == "notion_v01" }!
        data.timeline[i].paperIDs = ["notion_file_x"]
        guard !e.visits.isEmpty else { return XCTFail("the fixture has no visits") }
        e.visits[0].title = "Rygg och nacke, ny titel"
        let p = plan(e, data)
        XCTAssertEqual(p.visits.map(\.id), ["notion_v01"]); XCTAssertEqual(p.total(.visit).changed, 1)
        let v = try XCTUnwrap(p.visits.first)
        XCTAssertEqual(v.meta.createdAt, first); XCTAssertEqual(v.paperIDs, ["notion_file_x"])
    }
    func testARecordEditedInTheAppIsLeftUntouched() throws {
        var e = try fixture()
        var data = AppData()
        apply(plan(e), to: &data)
        data.timeline[data.timeline.firstIndex { $0.id == "notion_v02" }!].text = "Min egen rad"
        data.doses[data.doses.firstIndex { $0.id == "notion_dose_v09" }!].product = "Havrix"
        e.visits[1].title = "Ändrad i Notion också"
        let p = plan(e, data)
        XCTAssertFalse(p.visits.contains { $0.id == "notion_v02" }); XCTAssertFalse(p.doses.contains { $0.id == "notion_dose_v09" })
        XCTAssertEqual(p.total(.visit).untouched, 1); XCTAssertEqual(p.total(.dose).untouched, 1)
        XCTAssertNil(p.todo.first { $0.recordID == "notion_dose_v09" }, "the person filled it in: no longer to do")
    }
    func testARecordRemovedInTheAppStaysRemoved() throws {
        let e = try fixture()
        var data = AppData()
        apply(plan(e), to: &data)
        data.ownCare[0].meta.deletedAt = Date()
        let p = plan(e, data)
        XCTAssertEqual(p.ownCare.count, 0); XCTAssertEqual(p.total(.ownCare).untouched, 1)
    }
    func testARecordNotWrittenByTheImportIsNeverOverwritten() throws {
        let e = try fixture()
        var data = AppData()
        data.timeline = [TimelineEntry(id: "notion_v01", meta: Meta(personID: Sample.erik, origin: "", now: Sample.t0), day: "2024-02-05", title: "Skrivet för hand")]
        let p = plan(e, data)
        XCTAssertFalse(p.visits.contains { $0.id == "notion_v01" }); XCTAssertEqual(p.total(.visit).untouched, 1)
    }

    // MARK: tolerant decoding

    func testAFileWithMissingKeysStillReads() throws {
        let json = #"{"visits":[{"notionID":"a","title":"Bara rubrik","extra":{"x":1}},{"title":"utan id"},"skräp",{"notionID":"b","types":"Dentist","sek":"1 250","date":"2024-05-01T09:00:00Z"}],"unknownKey":true,"people":{"P1":"E"}}"#
        let e = try NotionExport.decode(Data(json.utf8))
        XCTAssertEqual(e.format, 1); XCTAssertEqual(e.visits.count, 3); XCTAssertTrue(e.conditions.isEmpty); XCTAssertTrue(e.pages.isEmpty)
        let p = plan(e)
        XCTAssertEqual(p.visits.count, 2, "a visit without id is skipped")
        let b = p.visits.first { $0.id == "notion_b" }!
        XCTAssertEqual(b.kind, "tandlakare"); XCTAssertEqual(b.cost, 1250); XCTAssertEqual(b.day, "2024-05-01")
        let a = p.visits.first { $0.id == "notion_a" }!
        XCTAssertEqual(a.day, ""); XCTAssertEqual(a.kind, "annat"); XCTAssertEqual(a.meta.personID, "")
    }
    func testAnEmptyObjectIsAnEmptyExport() throws {
        let e = try NotionExport.decode(Data("{}".utf8))
        XCTAssertEqual(plan(e).writeCount, 0)
    }
}

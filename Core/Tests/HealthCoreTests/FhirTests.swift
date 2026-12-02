import XCTest
@testable import HealthCore

/// "Exportera för vården": the file is a well-formed patient summary, never invents a code and never says "none".
final class FhirTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_796_000_000)

    private func bundle(_ data: AppData, _ person: String, _ options: Fhir.Options = .init()) throws -> [String: Any] {
        let doc = try XCTUnwrap(Fhir.document(data, person: person, now: now, options: options, bundleID: "11111111-2222-4333-8444-555555555555"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: doc.json) as? [String: Any])
    }
    private func resources(_ b: [String: Any]) -> [[String: Any]] { (b["entry"] as? [[String: Any]] ?? []).compactMap { $0["resource"] as? [String: Any] } }
    private func of(_ b: [String: Any], _ type: String) -> [[String: Any]] { resources(b).filter { $0["resourceType"] as? String == type } }
    private func codings(_ any: Any?) -> [[String: Any]] {
        if let d = any as? [String: Any] { return (d["coding"] as? [[String: Any]] ?? []) + d.values.flatMap { codings($0) } }
        if let a = any as? [Any] { return a.flatMap { codings($0) } }
        return []
    }

    func testTheDocumentIsADocumentBundleWithTheCompositionFirstAndEveryReferenceInside() throws {
        let b = try bundle(Sample.make(), Sample.erik)
        XCTAssertEqual(b["resourceType"] as? String, "Bundle")
        XCTAssertEqual(b["type"] as? String, "document")
        XCTAssertNotNil(b["timestamp"]); XCTAssertNotNil(b["identifier"])
        let entries = try XCTUnwrap(b["entry"] as? [[String: Any]])
        XCTAssertEqual((entries[0]["resource"] as? [String: Any])?["resourceType"] as? String, "Composition")
        XCTAssertEqual((entries[1]["resource"] as? [String: Any])?["resourceType"] as? String, "Patient")
        let urls = Set(entries.compactMap { $0["fullUrl"] as? String })
        XCTAssertEqual(urls.count, entries.count, "every entry has its own fullUrl")
        for e in entries { XCTAssertEqual(e["fullUrl"] as? String, "urn:uuid:" + ((e["resource"] as? [String: Any])?["id"] as? String ?? "?")) }
        func refs(_ any: Any?) -> [String] {
            if let d = any as? [String: Any] { return (d["reference"] as? String).map { [$0] } ?? d.values.flatMap { refs($0) } }
            if let a = any as? [Any] { return a.flatMap { refs($0) } }
            return []
        }
        let all = refs(b)
        XCTAssertFalse(all.isEmpty)
        for r in all { XCTAssertTrue(urls.contains(r), "dangling reference \(r)") }
        // The official checker's advice (1.0.1): every entry has its own readable text, in Swedish.
        for r in resources(b) {
            let div = (r["text"] as? [String: Any])?["div"] as? String ?? ""
            XCTAssertTrue(div.contains("lang=\"sv\"") && div.contains("xml:lang=\"sv\""), "\(r["resourceType"] ?? "?") has no Swedish text")
        }
        for o in of(b, "Observation") { XCTAssertNotNil(o["performer"], "every observation names who measured or analysed it") }
        // Every resource besides the two heads is listed in exactly one section.
        let comp = try XCTUnwrap(of(b, "Composition").first)
        let listed = (comp["section"] as? [[String: Any]] ?? []).flatMap { refs($0["entry"]) }
        XCTAssertEqual(Set(listed).count, listed.count)
        XCTAssertEqual(listed.count, entries.count - 2)
    }

    func testTheThreeRequiredSectionsAreAlwaysThereAndAnEmptyOneSaysNoInformationNeverNone() throws {
        var d = AppData()
        d.people = [Person(id: "p1", name: "Erik Testsson", born: "1975-03-02", sex: "man")]
        let b = try bundle(d, "p1")
        let comp = try XCTUnwrap(of(b, "Composition").first)
        let codes = (comp["section"] as? [[String: Any]] ?? []).flatMap { codings($0["code"]) }.compactMap { $0["code"] as? String }
        XCTAssertEqual(codes, ["10160-0", "48765-2", "11450-4"], "medicines, allergies, problems — and no empty optional section")
        let sections = comp["section"] as? [[String: Any]] ?? []
        for sec in sections {
            XCTAssertNil(sec["entry"]); XCTAssertEqual(codings(sec["emptyReason"]).first?["code"] as? String, "unavailable")
            XCTAssertTrue(String(describing: sec["text"]).contains("Ingen uppgift"))
        }
        XCTAssertEqual(resources(b).count, 2, "only the composition and the patient")
        let text = String(decoding: try XCTUnwrap(Fhir.document(d, person: "p1", now: now)).json, as: UTF8.self)
        XCTAssertFalse(text.contains("snomed")); XCTAssertFalse(text.contains("nilknown")); XCTAssertFalse(text.contains("absent-unknown"))
    }

    func testNoKnownMedicineAllergiesIsPassedOnInWordsOnly() throws {
        var d = AppData()
        var p = Person(id: "p1", name: "Maria Testsson"); p.noKnownDrugAllergies = true
        d.people = [p]
        let b = try bundle(d, "p1")
        XCTAssertTrue(of(b, "AllergyIntolerance").isEmpty)
        let sec = try XCTUnwrap((of(b, "Composition").first?["section"] as? [[String: Any]])?.first { codings($0["code"]).first?["code"] as? String == "48765-2" })
        XCTAssertTrue(((sec["text"] as? [String: Any])?["div"] as? String ?? "").contains("Inga kända läkemedelsallergier (personens egen uppgift)"))
        XCTAssertEqual(codings(sec["emptyReason"]).first?["code"] as? String, "unavailable", "the switch is about medicines only — the section is not 'nil known'")
        // One real entry and the switch no longer speaks.
        d.allergies = [Allergy(id: "a1", meta: Meta(personID: "p1"), substance: "Björkpollen", category: "pollen", type: "allergi", reaction: "Rinnande ögon", certainty: "misstankt")]
        let c = try bundle(d, "p1")
        let a = try XCTUnwrap(of(c, "AllergyIntolerance").first)
        XCTAssertEqual(of(c, "AllergyIntolerance").count, 1)
        XCTAssertEqual((a["code"] as? [String: Any])?["text"] as? String, "Björkpollen")
        XCTAssertNil((a["code"] as? [String: Any])?["coding"], "a substance is words, never a made-up code")
        XCTAssertEqual(a["type"] as? String, "allergy")
        XCTAssertEqual(a["category"] as? [String], ["environment"])
        XCTAssertEqual(codings(a["verificationStatus"]).first?["code"] as? String, "unconfirmed")
        XCTAssertNil(a["criticality"], "the app never works out how serious something is")
    }

    func testACodeIsWrittenOnlyWhereOneWasGiven() throws {
        var d = AppData()
        d.people = [Person(id: "p1", name: "Erik Testsson")]
        d.conditions = [Condition(id: "c1", meta: Meta(personID: "p1"), name: "Knäsmärta", startDay: "2024-05", statedByDoctor: true, icd10: "M25.5"),
                        Condition(id: "c2", meta: Meta(personID: "p1"), name: "Trött på eftermiddagen", statedByDoctor: false, icd10: "R53"),
                        Condition(id: "c3", meta: Meta(personID: "p1"), name: "Stukad fot", startDay: "2020-01-03", endDay: "2020-02-01")]
        var m1 = Medicine(id: "m1", meta: Meta(personID: "p1"), name: "Exempeltablett"); m1.inUse = true; m1.atc = "C07AB02"; m1.strength = "50 mg"; m1.startDay = "2023"
        var m2 = Medicine(id: "m2", meta: Meta(personID: "p1"), name: "D-vitamin"); m2.inUse = true
        var m3 = Medicine(id: "m3", meta: Meta(personID: "p1"), name: "Slutad kur"); m3.inUse = false
        d.medicines = [m1, m2, m3]
        let b = try bundle(d, "p1")
        let conds = of(b, "Condition")
        func cond(_ name: String) -> [String: Any] { conds.first { (($0["code"] as? [String: Any])?["text"] as? String) == name } ?? [:] }
        XCTAssertEqual(codings(cond("Knäsmärta")["code"]).first?["code"] as? String, "M25.5")
        XCTAssertEqual(cond("Knäsmärta")["onsetDateTime"] as? String, "2024-05", "a month is kept as a month")
        XCTAssertTrue(codings(cond("Trött på eftermiddagen")["code"]).isEmpty, "my own note never becomes a coded diagnosis")
        XCTAssertEqual(codings(cond("Stukad fot")["clinicalStatus"]).first?["code"] as? String, "inactive")
        XCTAssertEqual(cond("Stukad fot")["abatementDateTime"] as? String, "2020-02-01")
        let meds = of(b, "MedicationStatement")
        XCTAssertEqual(meds.count, 2, "only what is used now")
        let coded = meds.filter { !codings($0["medicationCodeableConcept"]).isEmpty }
        XCTAssertEqual(coded.count, 1)
        XCTAssertEqual(codings(coded[0]["medicationCodeableConcept"]).first?["code"] as? String, "C07AB02")
        XCTAssertEqual((coded[0]["medicationCodeableConcept"] as? [String: Any])?["text"] as? String, "Exempeltablett 50 mg")
    }

    func testABloodValueKeepsItsPrintedFormUnitRangeAndSign() throws {
        var d = AppData()
        d.people = [Person(id: "p1", name: "Erik Testsson")]
        d.labs = [LabValue(id: "l1", meta: Meta(personID: "p1"), analysis: "P-TSH", printed: "<0,5", number: 0.5, comparator: "<", unit: "mIE/L", rangePrinted: "0,4–4,0", rangeLow: 0.4, rangeHigh: 4.0, sampleDay: "2026-06-12", sampleTime: "08:15", lab: "Exempellabbet"),
                  LabValue(id: "l2", meta: Meta(personID: "p1"), analysis: "U-Nitrit", printed: "Negativ", sampleDay: "2026-06-12")]
        let b = try bundle(d, "p1")
        let obs = of(b, "Observation")
        let tsh = try XCTUnwrap(obs.first { (($0["code"] as? [String: Any])?["text"] as? String) == "P-TSH" })
        let q = try XCTUnwrap(tsh["valueQuantity"] as? [String: Any])
        XCTAssertEqual((q["value"] as? NSNumber)?.doubleValue, 0.5); XCTAssertEqual(q["comparator"] as? String, "<"); XCTAssertEqual(q["unit"] as? String, "mIE/L")
        XCTAssertNil(q["system"], "a printed unit is not claimed to be a UCUM unit")
        XCTAssertEqual(tsh["effectiveDateTime"] as? String, "2026-06-12T08:15:00+02:00", "summer time in Sweden")
        XCTAssertEqual(((tsh["referenceRange"] as? [[String: Any]])?.first)?["text"] as? String, "0,4–4,0")
        XCTAssertTrue(String(describing: tsh["note"]).contains("Som tryckt: <0,5 mIE/L"))
        XCTAssertNil(tsh["interpretation"])
        XCTAssertEqual(((tsh["performer"] as? [[String: Any]])?.first)?["display"] as? String, "Exempellabbet")
        let nit = try XCTUnwrap(obs.first { (($0["code"] as? [String: Any])?["text"] as? String) == "U-Nitrit" })
        XCTAssertEqual(nit["valueString"] as? String, "Negativ")
        XCTAssertNotNil(((nit["performer"] as? [[String: Any]])?.first)?["extension"], "no lab on the paper = unknown, never a guess")
    }

    func testThePersonnummerStaysOutUnlessAskedForAndOnlyTheChosenPersonIsInTheFile() throws {
        var d = Sample.make()
        if let i = d.people.firstIndex(where: { $0.id == Sample.erik }) { d.people[i].personnummer = "19750302-1234" }
        let plain = String(decoding: try XCTUnwrap(Fhir.document(d, person: Sample.erik, now: now)).json, as: UTF8.self)
        XCTAssertFalse(plain.contains("197503021234")); XCTAssertFalse(plain.contains("19750302-1234"))
        let with = try bundle(d, Sample.erik, .init(personnummer: true))
        XCTAssertEqual(((of(with, "Patient").first?["identifier"] as? [[String: Any]])?.first)?["value"] as? String, "197503021234")
        XCTAssertFalse(plain.contains("Fråga om vaccination"), "a free note of my own never travels")
        let maria = try XCTUnwrap(d.person(Sample.maria)).name
        XCTAssertFalse(plain.contains(maria), "the other person is not in the file")
        XCTAssertTrue(Fhir.isSamordningsnummer("19750362-1234")); XCTAssertFalse(Fhir.isSamordningsnummer("19750302-1234"))
    }

    /// Writes the sample person's file where FHIR_OUT says, so it can be looked at (and fed to a validator) by hand.
    func testWriteTheSampleFileWhenAsked() throws {
        guard let out = ProcessInfo.processInfo.environment["FHIR_OUT"] else { return }
        try XCTUnwrap(Fhir.document(Sample.make(), person: Sample.erik, now: now)).json.write(to: URL(fileURLWithPath: out))
        // and a person with nothing recorded: the empty-section path
        var d = AppData(); d.people = [Person(id: "p1", name: "Maria Testsson", born: "1980-05-01", sex: "kvinna")]
        try XCTUnwrap(Fhir.document(d, person: "p1", now: now)).json.write(to: URL(fileURLWithPath: out.replacingOccurrences(of: ".json", with: "-tom.json")))
    }

    func testThePageListAndTheFileAgreeAndTheSameRecordKeepsItsIdBetweenExports() throws {
        let d = Sample.make()
        let b = try bundle(d, Sample.erik)
        let parts = Fhir.parts(d, person: Sample.erik)
        XCTAssertEqual(parts.first { $0.key == "vaccin" }?.count, of(b, "Immunization").count)
        XCTAssertEqual(parts.first { $0.key == "blodprov" }?.count, d.labs(for: Sample.erik).count)
        XCTAssertEqual(Fhir.uuid("x"), Fhir.uuid("x")); XCTAssertNotEqual(Fhir.uuid("x"), Fhir.uuid("y"))
        XCTAssertEqual(Fhir.uuid("x").count, 36)
        XCTAssertTrue(Fhir.narrative(["a < b & c"]).description.contains("a &lt; b &amp; c"))
        XCTAssertEqual(Fhir.fileName(try XCTUnwrap(d.person(Sample.erik)), on: "2026-12-02").hasPrefix("Patientsammanfattning "), true)
    }
}

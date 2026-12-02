import Foundation
import CryptoKit

// "Exportera för vården" (1.0): one person's records as an International Patient Summary — an HL7 FHIR R4
// document Bundle in JSON, the format health systems exchange. Pure rules, tested in seconds.
//
// What this file never does:
//  · invent a code. A code is written only where the person (or a document) gave one: ICD-10-SE on a case, ATC on a
//    medicine, NPU on a blood value. Everything else is the Swedish words exactly as stored (`text`).
//  · say "none". An empty list is written as "no information" (emptyReason "unavailable"), never as "no known …".
//    The person's own switch "Inga kända läkemedelsallergier" is passed on in words only.
//  · judge a value. No interpretation, no criticality, nothing worked out.
//  · pass on a free note. The "Anteckning" of a record is the person's own and can hold anything; it stays in the app.
// Built to IPS 2.0.1 on FHIR R4. The identifiers below were read on HL7's pages on 2026-12-02; the record of
// that, with what could NOT be verified, is Docs/research/facts-fhir.md.

public enum Fhir {
    public struct Options: Equatable {
        /// The personnummer is left out unless the person switches it on for this one file.
        public var personnummer: Bool
        public init(personnummer: Bool = false) { self.personnummer = personnummer }
    }

    /// One line of "Det här kommer med" on the export page.
    public struct Part: Equatable, Identifiable {
        public var id: String { key }
        public var key: String
        public var title: String
        public var count: Int
        /// What the file says when the count is 0 ("Ingen uppgift" / "Inga kända läkemedelsallergier").
        public var emptyWord: String
    }

    public struct Document {
        public var json: Data
        public var parts: [Part]
        public var fileName: String
    }

    /// Said on the export page: what a patient summary has no place for.
    public static let leftOut = ["Egna anteckningar", "Sinne", "Kostnader och kvitton", "Smärta och övningar", "Besök och anteckningar", "Kallelser", "Originalpapper", "Mätserier från klocka och våg"]
    public static let statement = Summary.statement
    public static let notEncrypted = "Filen är inte krypterad. Den som har filen kan läsa allt i den."

    // MARK: Identifiers (one place)

    enum Sys {
        static let loinc = "http://loinc.org"
        static let ucum = "http://unitsofmeasure.org"
        static let atc = "http://www.whocc.no/atc"
        static let icd10se = "urn:oid:1.2.752.116.1.1.1"
        static let npu = "http://npu-terminology.org"
        static let personnummer = "http://electronichealth.se/identifier/personnummer"
        static let samordningsnummer = "http://electronichealth.se/identifier/samordningsnummer"
        static let emptyReason = "http://terminology.hl7.org/CodeSystem/list-empty-reason"
        static let vitalSigns = "http://hl7.org/fhir/StructureDefinition/vitalsigns"
        static let dataAbsent = "http://hl7.org/fhir/StructureDefinition/data-absent-reason"
        static let allergyClinical = "http://terminology.hl7.org/CodeSystem/allergyintolerance-clinical"
        static let allergyVerification = "http://terminology.hl7.org/CodeSystem/allergyintolerance-verification"
        static let conditionClinical = "http://terminology.hl7.org/CodeSystem/condition-clinical"
        static let conditionVerification = "http://terminology.hl7.org/CodeSystem/condition-ver-status"
        static let conditionCategory = "http://terminology.hl7.org/CodeSystem/condition-category"
        static let observationCategory = "http://terminology.hl7.org/CodeSystem/observation-category"
        static let bundleID = "urn:ietf:rfc:3986"
        static func profile(_ name: String) -> String { "http://hl7.org/fhir/uv/ips/StructureDefinition/" + name }
    }

    typealias J = [String: Any]

    struct Section {
        var key: String, title: String, loinc: String, display: String
        var resources: [J] = []
        /// One plain line per entry for the readable part of the section.
        var lines: [String] = []
        /// Written when there is nothing: the readable words.
        var emptyLine = "Ingen uppgift i appen."
        /// The part line for the page; absent entries do not count.
        var count = 0
        var emptyWord = "Ingen uppgift"
        var required = false
    }

    // MARK: Small tools

    /// A stable id for a record inside the file: the same record gives the same id in every export.
    static func uuid(_ seed: String) -> String {
        var b = Array(SHA256.hash(data: Data(("ams-health-mgt:" + seed).utf8)).prefix(16))
        b[6] = (b[6] & 0x0F) | 0x50
        b[8] = (b[8] & 0x3F) | 0x80
        let h = b.map { String(format: "%02x", $0) }.joined()
        func part(_ from: Int, _ n: Int) -> String { String(h.dropFirst(from).prefix(n)) }
        return [part(0, 8), part(8, 4), part(12, 4), part(16, 4), part(20, 12)].joined(separator: "-")
    }
    static func ref(_ id: String) -> J { ["reference": "urn:uuid:" + id] }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    static func narrative(_ lines: [String]) -> J {
        let body = lines.count == 1 ? "<p>\(escape(lines[0]))</p>" : "<ul>" + lines.map { "<li>\(escape($0))</li>" }.joined() + "</ul>"
        return ["status": "generated", "div": "<div xmlns=\"http://www.w3.org/1999/xhtml\" lang=\"sv\" xml:lang=\"sv\">\(body)</div>"]
    }

    static func clean(_ s: String) -> String { RichNote.plain(s).trimmingCharacters(in: .whitespacesAndNewlines) }

    /// "2019", "2019-06" and "2019-06-12" are all dates FHIR takes as they are; anything else is not written as a date.
    static func date(_ day: String) -> String? {
        let t = day.trimmingCharacters(in: .whitespaces)
        return Day.isValid(t) ? t : nil
    }

    static let stockholm = TimeZone(identifier: "Europe/Stockholm") ?? .current
    /// A day with a clock time needs its offset: "2026-11-30T08:15:00+01:00".
    static func dateTime(day: String, time: String) -> String? {
        guard let d = date(day) else { return nil }
        let p = time.split(separator: ":").compactMap { Int($0) }
        guard Day.isExact(d), p.count == 2, (0...23).contains(p[0]), (0...59).contains(p[1]), let start = Day.date(d) else { return d }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = stockholm
        guard let moment = cal.date(bySettingHour: p[0], minute: p[1], second: 0, of: start) else { return d }
        return instant(moment)
    }
    static func instant(_ date: Date) -> String {
        let f = ISO8601DateFormatter(); f.timeZone = stockholm; f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }

    /// A number written exactly as it is stored (never 0.30000000000000004).
    static func number(_ v: Double) -> NSDecimalNumber { NSDecimalNumber(string: "\(v)", locale: Locale(identifier: "en_US_POSIX")) }

    static func concept(text: String, system: String = "", code: String = "", display: String = "") -> J {
        var c: J = [:]
        let code = code.trimmingCharacters(in: .whitespaces)
        if !code.isEmpty, !system.isEmpty {
            var coding: J = ["system": system, "code": code]
            if !display.isEmpty { coding["display"] = display }
            c["coding"] = [coding]
        }
        if !text.isEmpty { c["text"] = text }
        return c
    }
    static func unknownValue() -> J { ["extension": [["url": Sys.dataAbsent, "valueCode": "unknown"]]] }
    static func notes(_ texts: [String]) -> [J] { texts.map(clean).filter { !$0.isEmpty }.map { ["text": $0] } }

    static func resource(_ type: String, seed: String, profile: String) -> J {
        ["resourceType": type, "id": uuid(seed), "meta": ["profile": [Sys.profile(profile)]]]
    }

    // MARK: The patient

    static func isSamordningsnummer(_ pn: String) -> Bool {
        let digits = pn.filter(\.isNumber)
        guard digits.count == 12 || digits.count == 10, let day = Int(digits.dropFirst(digits.count == 12 ? 6 : 4).prefix(2)) else { return false }
        return day > 60
    }

    static func patient(_ p: Person, options: Options) -> J {
        var r = resource("Patient", seed: "patient:" + p.id, profile: "Patient-uv-ips")
        let name = p.name.trimmingCharacters(in: .whitespaces)
        r["name"] = [["text": name.isEmpty ? "Namn saknas" : name]]
        if let born = date(p.born) { r["birthDate"] = born } else { r["_birthDate"] = unknownValue() }
        r["gender"] = p.sex == "man" ? "male" : p.sex == "kvinna" ? "female" : "unknown"
        let pn = p.personnummer.trimmingCharacters(in: .whitespaces)
        if options.personnummer, !pn.isEmpty {
            r["identifier"] = [["system": isSamordningsnummer(pn) ? Sys.samordningsnummer : Sys.personnummer, "value": pn.filter(\.isNumber)]]
        }
        return r
    }

    // MARK: The sections

    static func sourceNote(_ m: Meta) -> String { "Källa: " + Summary.sourceWord(m) }

    static func medicines(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "lakemedel", title: "Läkemedel som används nu", loinc: "10160-0", display: "History of Medication use Narrative", required: true)
        for m in LakemedelRules.inUse(data, person: pid) {
            var r = resource("MedicationStatement", seed: m.id, profile: "MedicationStatement-uv-ips")
            let title = LakemedelRules.title(m)
            r["status"] = "active"
            r["subject"] = subject
            r["medicationCodeableConcept"] = concept(text: title.isEmpty ? "Namn saknas" : title, system: Sys.atc, code: m.atc)
            if let start = date(m.startDay) { r["effectivePeriod"] = ["start": start] } else { r["effectivePeriod"] = ["_start": unknownValue()] }
            let dose = [m.dosage, m.instructions, m.asNeeded ? "Vid behov" : ""].map(clean).filter { !$0.isEmpty }.joined(separator: " · ")
            if !dose.isEmpty { r["dosage"] = [["text": dose]] }
            if !clean(m.reason).isEmpty { r["reasonCode"] = [["text": clean(m.reason)]] }
            let extra = [m.substance.isEmpty ? "" : "Substans: " + m.substance, m.prescriber.isEmpty ? "" : "Förskrivet av: " + m.prescriber,
                         m.productNumber.isEmpty ? "" : "Varunummer: " + m.productNumber, sourceNote(m.meta)]
            if !notes(extra).isEmpty { r["note"] = notes(extra) }
            s.resources.append(r)
            s.lines.append([title, dose, date(m.startDay).map { "sedan " + $0 } ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        s.count = s.resources.count
        return s
    }

    static func allergyCategory(_ key: String) -> String? {
        switch key {
        case "lakemedel", "kontrast", "anestesi": return "medication"
        case "mat": return "food"
        case "pollen", "djur", "insekt", "latex", "hud": return "environment"
        default: return nil
        }
    }

    static func allergies(_ data: AppData, _ p: Person, subject: J) -> Section {
        var s = Section(key: "overkanslighet", title: "Allergier och överkänslighet", loinc: "48765-2", display: "Allergies and adverse reactions Document", required: true)
        for a in AllergiRules.active(data, person: p.id) {
            var r = resource("AllergyIntolerance", seed: a.id, profile: "AllergyIntolerance-uv-ips")
            r["patient"] = subject
            r["clinicalStatus"] = ["coding": [["system": Sys.allergyClinical, "code": "active"]]]
            r["verificationStatus"] = ["coding": [["system": Sys.allergyVerification, "code": a.certainty == "bekraftad" ? "confirmed" : "unconfirmed"]]]
            if a.type == "allergi" { r["type"] = "allergy" } else if a.type == "intolerans" { r["type"] = "intolerance" }
            if let c = allergyCategory(a.category) { r["category"] = [c] }
            let what = clean(a.substance)
            r["code"] = concept(text: what.isEmpty ? "Ämne saknas" : what)
            if let on = date(a.firstDay) { r["onsetDateTime"] = on }
            if let last = date(a.lastReactionDay), Day.isExact(last) { r["lastOccurrence"] = last }
            let reaction = clean(a.reaction)
            if !reaction.isEmpty || a.anaphylaxis {
                var one: J = ["manifestation": [["text": reaction.isEmpty ? "Reaktion ej beskriven" : reaction]]]
                if a.anaphylaxis { one["description"] = "Vården har kallat det anafylaxi." }
                r["reaction"] = [one]
            }
            let typeWord = AllergyType.of(a.type).word
            let extra = ["Typ: " + typeWord, a.group.isEmpty ? "" : "Substansgrupp enligt vården: " + a.group, AllergyCertainty.word(a.certainty),
                         a.confirmedBy.isEmpty ? "" : "Bekräftad av: " + a.confirmedBy, sourceNote(a.meta)]
            r["note"] = notes(extra)
            s.resources.append(r)
            s.lines.append([what, typeWord, reaction, a.anaphylaxis ? "vården har kallat det anafylaxi" : "", AllergyCertainty.short(a.certainty)].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        s.count = s.resources.count
        if s.resources.isEmpty, p.noKnownDrugAllergies {
            // The person's own switch is about medicines only, so the section still says "no information" for the rest.
            s.emptyLine = "Inga kända läkemedelsallergier (personens egen uppgift). Ingen uppgift om andra allergier."
            s.emptyWord = "Inga kända läkemedelsallergier"
        }
        return s
    }

    static func condition(_ c: Condition, subject: J, ongoing: Bool) -> J {
        var r = resource("Condition", seed: c.id, profile: "Condition-uv-ips")
        r["subject"] = subject
        r["clinicalStatus"] = ["coding": [["system": Sys.conditionClinical, "code": ongoing ? "active" : "inactive"]]]
        r["verificationStatus"] = ["coding": [["system": Sys.conditionVerification, "code": c.statedByDoctor ? "confirmed" : "unconfirmed"]]]
        r["category"] = [["coding": [["system": Sys.conditionCategory, "code": "problem-list-item", "display": "Problem List Item"]]]]
        let name = clean(c.name)
        r["code"] = concept(text: name.isEmpty ? "Namn saknas" : name, system: Sys.icd10se, code: c.statedByDoctor ? c.icd10 : "")
        if let on = date(c.startDay) { r["onsetDateTime"] = on }
        if !ongoing, let end = date(c.endDay) { r["abatementDateTime"] = end }
        let extra = [c.statedByDoctor ? "Angivet av läkare" : "Egen anteckning", !c.statedByDoctor && !c.icd10.isEmpty ? "Kod enligt egen anteckning: " + c.icd10 : "", sourceNote(c.meta)]
        r["note"] = notes(extra)
        return r
    }
    static func conditionLine(_ c: Condition) -> String {
        [clean(c.name), c.icd10.isEmpty ? "" : "ICD-10-SE " + c.icd10, c.statedByDoctor ? "angivet av läkare" : "egen anteckning",
         date(c.startDay).map { "sedan " + $0 } ?? "", date(c.endDay).map { "till " + $0 } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func problems(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "besvar", title: "Pågående besvär och diagnoser", loinc: "11450-4", display: "Problem list - Reported", required: true)
        for c in ArendenRules.ongoing(data, person: pid) {
            s.resources.append(condition(c, subject: subject, ongoing: true)); s.lines.append(conditionLine(c))
        }
        s.count = s.resources.count
        return s
    }

    static func pastIllness(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "tidigare", title: "Avslutade ärenden", loinc: "11348-0", display: "History of Past illness note")
        for c in ArendenRules.closed(data, person: pid) {
            s.resources.append(condition(c, subject: subject, ongoing: false)); s.lines.append(conditionLine(c))
        }
        s.count = s.resources.count
        return s
    }

    static func immunizations(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "vaccin", title: "Vaccinationer", loinc: "11369-6", display: "History of Immunization note")
        for d in data.doses(for: pid) where d.given {
            var r = resource("Immunization", seed: d.id, profile: "Immunization-uv-ips")
            r["status"] = "completed"
            r["patient"] = subject
            let diseases = d.diseases.map(clean).filter { !$0.isEmpty }.map { VaccineFacts.shared.diseaseName($0) }
            let name = clean(d.product).isEmpty ? (diseases.isEmpty ? "Vaccin, namn saknas" : "Vaccin mot " + diseases.joined(separator: ", ")) : clean(d.product)
            r["vaccineCode"] = concept(text: name)
            if let day = date(d.day) { r["occurrenceDateTime"] = day } else { r["occurrenceString"] = d.day.isEmpty ? "Dag saknas" : d.day }
            if !clean(d.batch).isEmpty { r["lotNumber"] = clean(d.batch) }
            if !clean(d.vaccinator).isEmpty { r["performer"] = [["actor": ["display": clean(d.vaccinator)]]] }
            var proto: J = [:]
            if d.doseNumber > 0 {
                proto["doseNumberPositiveInt"] = d.doseNumber
                if d.seriesTotal > 0 { proto["seriesDosesPositiveInt"] = d.seriesTotal }
                if !diseases.isEmpty { proto["targetDisease"] = diseases.map { ["text": $0] } }
                r["protocolApplied"] = [proto]
            }
            let extra = [d.doseLabel, d.place.isEmpty ? "" : "Plats: " + d.place, d.country.isEmpty ? "" : "Land: " + d.country,
                         d.doseNumber > 0 || diseases.isEmpty ? "" : "Skyddar mot: " + diseases.joined(separator: ", "), sourceNote(d.meta)]
            r["note"] = notes(extra)
            s.resources.append(r)
            s.lines.append([date(d.day) ?? d.day, name, clean(d.doseLabel), clean(d.batch).isEmpty ? "" : "batch " + clean(d.batch)].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        s.count = s.resources.count
        return s
    }

    static func labValue(_ v: LabValue, _ r: inout J) {
        let unit = v.unit.trimmingCharacters(in: .whitespaces)
        if let n = v.number {
            var q: J = ["value": number(n)]
            if !unit.isEmpty { q["unit"] = unit }
            if v.comparator == "<" || v.comparator == ">" { q["comparator"] = v.comparator }
            r["valueQuantity"] = q
        } else if !v.printed.trimmingCharacters(in: .whitespaces).isEmpty {
            r["valueString"] = v.printed.trimmingCharacters(in: .whitespaces)
        } else {
            r["dataAbsentReason"] = ["coding": [["system": "http://terminology.hl7.org/CodeSystem/data-absent-reason", "code": "unknown"]]]
        }
        var range: J = [:]
        if !v.rangePrinted.trimmingCharacters(in: .whitespaces).isEmpty { range["text"] = v.rangePrinted.trimmingCharacters(in: .whitespaces) }
        func q(_ n: Double) -> J { unit.isEmpty ? ["value": number(n)] : ["value": number(n), "unit": unit] }
        if let low = v.rangeLow { range["low"] = q(low) }
        if let high = v.rangeHigh { range["high"] = q(high) }
        if !range.isEmpty { r["referenceRange"] = [range] }
    }

    static func results(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "blodprov", title: "Provsvar", loinc: "30954-2", display: "Relevant diagnostic tests/laboratory data note")
        for v in data.labs(for: pid) {
            var r = resource("Observation", seed: v.id, profile: "Observation-results-laboratory-pathology-uv-ips")
            r["status"] = "final"
            r["category"] = [["coding": [["system": Sys.observationCategory, "code": "laboratory"]]]]
            r["subject"] = subject
            let name = v.analysis.trimmingCharacters(in: .whitespaces)
            r["code"] = concept(text: name.isEmpty ? "Analys, namn saknas" : name, system: Sys.npu, code: v.npu)
            if let when = dateTime(day: v.sampleDay, time: v.sampleTime) { r["effectiveDateTime"] = when } else { r["_effectiveDateTime"] = unknownValue() }
            // The summary format asks who did the analysis; when the paper did not say, that is written as unknown.
            r["performer"] = clean(v.lab).isEmpty ? [unknownValue()] : [["display": clean(v.lab)]]
            labValue(v, &r)
            let printed = [v.printed, v.unit].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
            r["note"] = notes([printed.isEmpty ? "" : "Som tryckt: " + printed, sourceNote(v.meta)])
            s.resources.append(r)
            s.lines.append([date(v.sampleDay) ?? "dag saknas", name, printed, v.rangePrinted.isEmpty ? "" : "ref " + v.rangePrinted, clean(v.lab)].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        s.count = s.resources.count
        return s
    }

    static func vital(_ m: Measurement, seed: String, subject: J, loinc: String, display: String, text: String, profile: String) -> J {
        var r: J = ["resourceType": "Observation", "id": uuid(seed), "meta": ["profile": [Sys.vitalSigns, "http://hl7.org/fhir/StructureDefinition/" + profile]]]
        // The person measured and typed these in themselves, so the person is the one who did it.
        if !subject.isEmpty { r["performer"] = [subject] }
        r["status"] = "final"
        r["category"] = [["coding": [["system": Sys.observationCategory, "code": "vital-signs"]]]]
        r["subject"] = subject
        r["code"] = concept(text: text, system: Sys.loinc, code: loinc, display: display)
        if let when = dateTime(day: m.day, time: m.time) { r["effectiveDateTime"] = when } else { r["_effectiveDateTime"] = unknownValue() }
        r["note"] = notes([m.setting, sourceNote(m.meta)])
        return r
    }
    /// "72,5" — a measured number in Swedish form, without a needless ",0".
    static func num(_ v: Double) -> String { (v == v.rounded() ? String(Int(v)) : "\(v)").replacingOccurrences(of: ".", with: ",") }
    static func quantity(_ v: Double, unit: String, code: String) -> J { ["value": number(v), "unit": unit, "system": Sys.ucum, "code": code] }

    static func vitals(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "matvarden", title: "Mätvärden (egna, inskrivna)", loinc: "8716-3", display: "Vital signs note")
        // A vital sign needs a whole day; a measurement known only by month or year stays out of the file.
        let all = data.of(data.measurements, pid).filter { Day.isExact($0.day) }.sorted { ($0.day, $0.time, $0.id) > ($1.day, $1.time, $1.id) }
        func kind(_ k: MeasureKind) -> [Measurement] { all.filter { $0.kind == k.rawValue } }
        for m in kind(.weight) {
            var r = vital(m, seed: m.id, subject: subject, loinc: "29463-7", display: "Body weight", text: "Vikt", profile: "bodyweight")
            r["valueQuantity"] = quantity(m.value, unit: "kg", code: "kg")
            s.resources.append(r); s.lines.append("\(m.day) · Vikt \(num(m.value)) kg")
        }
        for m in kind(.height) {
            var r = vital(m, seed: m.id, subject: subject, loinc: "8302-2", display: "Body height", text: "Längd", profile: "bodyheight")
            r["valueQuantity"] = quantity(m.value, unit: "cm", code: "cm")
            s.resources.append(r); s.lines.append("\(m.day) · Längd \(num(m.value)) cm")
        }
        let dia = kind(.diastolic)
        for m in kind(.systolic) {
            guard let d = dia.first(where: { $0.day == m.day && $0.time == m.time && $0.meta.personID == m.meta.personID }) else { continue }
            var r = vital(m, seed: "bp:" + m.id + ":" + d.id, subject: subject, loinc: "85354-9", display: "Blood pressure panel with all children optional", text: "Blodtryck", profile: "bp")
            r["component"] = [
                ["code": concept(text: "Övre tryck", system: Sys.loinc, code: "8480-6", display: "Systolic blood pressure"), "valueQuantity": quantity(m.value, unit: "mmHg", code: "mm[Hg]")],
                ["code": concept(text: "Undre tryck", system: Sys.loinc, code: "8462-4", display: "Diastolic blood pressure"), "valueQuantity": quantity(d.value, unit: "mmHg", code: "mm[Hg]")],
            ]
            s.resources.append(r); s.lines.append("\(m.day) · Blodtryck \(num(m.value))/\(num(d.value)) mmHg")
        }
        for m in kind(.restingPulse) {
            var r = vital(m, seed: m.id, subject: subject, loinc: "8867-4", display: "Heart rate", text: "Vilopuls", profile: "heartrate")
            r["valueQuantity"] = quantity(m.value, unit: "slag/min", code: "/min")
            s.resources.append(r); s.lines.append("\(m.day) · Vilopuls \(num(m.value)) slag/min")
        }
        s.count = s.resources.count
        return s
    }

    static func procedures(_ data: AppData, _ pid: String, subject: J) -> Section {
        var s = Section(key: "tandvard", title: "Åtgärder i tandvården", loinc: "47519-4", display: "History of Procedures Document")
        for w in data.of(data.dentalWorks, pid).sorted(by: { ($0.day, $0.id) > ($1.day, $1.id) }) {
            var r = resource("Procedure", seed: w.id, profile: "Procedure-uv-ips")
            r["status"] = "completed"
            r["subject"] = subject
            let word = DentalKind.all.first { $0.key == w.kind }?.word ?? ""
            r["code"] = concept(text: word.isEmpty ? "Tandvård" : word)
            if let day = date(w.day) { r["performedDateTime"] = day } else { r["_performedDateTime"] = unknownValue() }
            let teeth = w.teeth.isEmpty ? "" : "Tand " + w.teeth.map(String.init).joined(separator: ", ") + " (FDI)"
            if !teeth.isEmpty { r["bodySite"] = [["text": teeth]] }
            let extra = [w.surfaces.isEmpty ? "" : "Ytor: " + w.surfaces.joined(separator: " "), w.material.isEmpty ? "" : "Material: " + w.material,
                         w.code.isEmpty ? "" : "Åtgärdskod från kvittot: " + w.code, sourceNote(w.meta)]
            r["note"] = notes(extra)
            s.resources.append(r)
            s.lines.append([date(w.day) ?? "dag saknas", word, teeth].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        s.count = s.resources.count
        return s
    }

    static func sections(_ data: AppData, _ p: Person, subject: J) -> [Section] {
        [medicines(data, p.id, subject: subject), allergies(data, p, subject: subject), problems(data, p.id, subject: subject),
         immunizations(data, p.id, subject: subject), results(data, p.id, subject: subject), vitals(data, p.id, subject: subject),
         pastIllness(data, p.id, subject: subject), procedures(data, p.id, subject: subject)]
    }

    // MARK: The page's list and the file

    /// What the file will hold, for the page — the same rules as the file, so the two can never disagree.
    public static func parts(_ data: AppData, person: String) -> [Part] {
        guard let p = data.person(person) else { return [] }
        return sections(data, p, subject: [:]).map { Part(key: $0.key, title: $0.title, count: $0.count, emptyWord: $0.required ? $0.emptyWord : "Tas inte med") }
    }

    public static func fileName(_ p: Person, on day: String) -> String {
        let first = p.name.components(separatedBy: " ").first { !$0.isEmpty } ?? "person"
        return "Patientsammanfattning \(first) \(day).json"
    }

    /// The whole document. `bundleID` is new for every file; tests give a fixed one.
    public static func document(_ data: AppData, person: String, now: Date = Date(), options: Options = Options(), bundleID: String = UUID().uuidString.lowercased()) -> Document? {
        guard let p = data.person(person) else { return nil }
        var pat = patient(p, options: options)
        pat["text"] = narrative([[p.name.isEmpty ? "Namn saknas" : p.name, date(p.born).map { "född " + $0 } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")])
        let patID = pat["id"] as? String ?? ""
        let subject = ref(patID)
        // Every entry also carries its own one-line readable text — the same line the section shows.
        let all = sections(data, p, subject: subject).map { s -> Section in
            var x = s
            if x.resources.count == x.lines.count { for i in x.resources.indices { x.resources[i]["text"] = narrative([x.lines[i]]) } }
            return x
        }
        let used = all.filter { $0.required || !$0.resources.isEmpty }
        // An empty required section has no entry: it says why it is empty ("unavailable" = the app holds no
        // information) and says it in words. It is never written as "none".
        let empty: J = ["coding": [["system": Sys.emptyReason, "code": "unavailable", "display": "Unavailable"]]]

        var comp = resource("Composition", seed: "composition:" + p.id + ":" + bundleID, profile: "Composition-uv-ips")
        let title = "Patientsammanfattning – " + (p.name.isEmpty ? "namn saknas" : p.name)
        comp["language"] = "sv"
        comp["status"] = "final"
        comp["type"] = ["coding": [["system": Sys.loinc, "code": "60591-5", "display": "Patient summary Document"]]]
        comp["subject"] = subject
        comp["date"] = instant(now)
        comp["author"] = [subject]
        comp["title"] = title
        comp["text"] = narrative([title, statement, "Skapad \(Day.text(now)) i AMS Health Mgt av patienten själv. Varje rad anger sin källa."])
        comp["section"] = used.map { s -> J in
            var sec: J = ["title": s.title,
                          "code": ["coding": [["system": Sys.loinc, "code": s.loinc, "display": s.display]]],
                          "text": narrative(s.lines.isEmpty ? [s.emptyLine] : s.lines)]
            if s.resources.isEmpty { sec["emptyReason"] = empty } else { sec["entry"] = s.resources.compactMap { ($0["id"] as? String).map(ref) } }
            return sec
        }

        var entries: [J] = [comp, pat].map { ["fullUrl": "urn:uuid:" + ($0["id"] as? String ?? ""), "resource": $0] }
        for s in used { for r in s.resources { entries.append(["fullUrl": "urn:uuid:" + (r["id"] as? String ?? ""), "resource": r]) } }
        let bundle: J = ["resourceType": "Bundle", "meta": ["profile": [Sys.profile("Bundle-uv-ips")]], "language": "sv",
                         "identifier": ["system": Sys.bundleID, "value": "urn:uuid:" + bundleID],
                         "type": "document", "timestamp": instant(now), "entry": entries]
        guard let json = try? JSONSerialization.data(withJSONObject: bundle, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else { return nil }
        return Document(json: json, parts: parts(data, person: person), fileName: fileName(p, on: Day.text(now)))
    }
}

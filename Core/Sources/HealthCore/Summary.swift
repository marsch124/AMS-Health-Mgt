import Foundation

// "Visa på mottagningen" and the printed page share ONE content, built here from the records so it can be
// tested: what a GP reads, in the order a GP reads it. The app only draws it (large text on screen, A4 as PDF).
// Nothing here judges a value: a trend word compares a value with the person's own previous one, never with others.

public struct SummaryLine: Equatable {
    /// The thing itself ("Penicillin (utslag 1994, angivet av läkare)").
    public var text: String
    /// Its day and where it came from — every line has one ("Uppgift från 2026-11-30 · skrivet av mig").
    public var detail: String
    public init(text: String, detail: String) { self.text = text; self.detail = detail }
}

public struct SummarySection: Equatable {
    public var title: String
    public var lines: [SummaryLine]
    /// A section with nothing in it says so plainly — and an empty field never reads as "none".
    public var emptyNote: String
}

public struct Summary: Equatable {
    public var fullName: String
    public var born: String
    /// "ÅÅÅÅMMDD-XXXX" as stored, or "" when none is stored (the page then has a blank line to fill in by hand).
    public var personnummer: String
    public var printedOn: String
    public var sections: [SummarySection]
    /// The one fixed line: nothing is recorded, which is not the same as "none".
    public var heredity: String { Summary.heredityLine }

    public static let statement = "Patientens egen sammanställning — inte en journalhandling"
    public static let heredityLine = "Ärftlighet: registreras inte i appen"
    public static let blankPersonnummer = "____________-____"
    public static let nothingEntered = "Inget angivet i appen"

    /// The header on every page: full name and personnummer (a blank to fill in when not stored).
    public var headerLine: String { "\(fullName) · \(personnummer.isEmpty ? "personnummer " + Summary.blankPersonnummer : personnummer)" }
    public var hasPersonnummer: Bool { !personnummer.isEmpty }
    public static func pageLabel(_ page: Int, of total: Int) -> String { "sida \(page) (\(total))" }

    public var ageLine: String {
        guard !born.isEmpty else { return "" }
        if let a = Day.age(born: born, on: printedOn) { return "Född \(born) (\(a) år)" }
        return "Född \(born)"
    }

    // MARK: Building

    public static func build(_ data: AppData, person id: String, today: String) -> Summary {
        let p = data.person(id)
        var s = Summary(fullName: p?.name ?? "", born: p?.born ?? "", personnummer: (p?.personnummer ?? "").trimmingCharacters(in: .whitespaces),
                        printedOn: today, sections: [])
        s.sections = [attention(data, p), medicines(data, p), vaccinations(data, id), labs(data, id)]
        return s
    }

    /// "från dokument, bekräftad" · "skrivet av mig · Notion" — the provenance word, lower case, with its origin.
    public static func sourceWord(_ m: Meta) -> String {
        var w = m.provenance.label
        w = w.prefix(1).lowercased() + w.dropFirst()
        return m.origin.trimmingCharacters(in: .whitespaces).isEmpty ? w : w + " · " + m.origin
    }

    static func personLine(_ text: String, at: Date?, by: String, fallback: Meta) -> [SummaryLine] {
        let t = RichNote.plain(text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return [] }
        let when = at ?? fallback.modifiedAt
        let who = by.isEmpty ? fallback.changedBy : by
        let day = when == .distantPast ? "okänt datum" : Day.text(when)
        return [SummaryLine(text: t, detail: "Uppgift från \(day) · \(sourceWord(fallback))" + (who.isEmpty ? "" : " · ändrad av \(who)"))]
    }

    static func attention(_ data: AppData, _ p: Person?) -> SummarySection {
        // From the list in Allergier (0.9); the person's old typed line stays right under it, labelled — never dropped silently.
        var lines = p.map { AllergiRules.summaryLines(data, person: $0.id) } ?? []
        let old = p.map { personLine($0.hypersensitivity, at: $0.hypersensitivityAt, by: $0.hypersensitivityBy, fallback: $0.meta) } ?? []
        lines += lines.isEmpty ? old : old.map { SummaryLine(text: $0.text, detail: oldLineLabel + " · " + $0.detail) }
        if p?.noKnownDrugAllergies == true, !lines.contains(where: { $0.text == EmergencyCard.noDrugAllergies }) { lines.append(SummaryLine(text: EmergencyCard.noDrugAllergies, detail: "egen uppgift")) }
        return SummarySection(title: "Överkänslighet", lines: lines, emptyNote: nothingEntered)
    }

    /// The medicines IN USE from the real list (name, strength, dose, why, start, who prescribed — the order a GP reads), then the
    /// person's old typed line right under it, labelled "Egen rad från förr" — never dropped silently.
    static func medicines(_ data: AppData, _ p: Person?) -> SummarySection {
        var lines = p.map { LakemedelRules.summaryLines(data, person: $0.id) } ?? []
        let old = p.map { personLine($0.medicinesNow, at: $0.medicinesNowAt, by: $0.medicinesNowBy, fallback: $0.meta) } ?? []
        lines += old.map { SummaryLine(text: $0.text, detail: oldLineLabel + " · " + $0.detail) }
        return SummarySection(title: "Läkemedel just nu", lines: lines, emptyNote: nothingEntered)
    }
    public static let oldLineLabel = "Egen rad från förr"

    /// The words for the vaccine keys in the records; a key not listed is shown as written.
    static let diseaseWords: [String: String] = [
        "tbe": "TBE", "covid19": "covid-19", "baltros": "bältros", "stelkramp": "stelkramp", "difteri": "difteri", "kikhosta": "kikhosta",
        "polio": "polio", "mfr": "mässling, påssjuka, röda hund", "hepatita": "hepatit A", "hepatitb": "hepatit B", "influensa": "influensa",
        "pneumokocker": "pneumokocker", "hpv": "HPV", "gulafebern": "gula febern", "tyfoid": "tyfoid",
    ]
    public static func diseaseWord(_ key: String) -> String { diseaseWords[key] ?? key }

    /// Per disease: the latest dose that was GIVEN (a planned dose is not a vaccination), with its day and product.
    static func vaccinations(_ data: AppData, _ id: String) -> SummarySection {
        let given = data.of(data.doses, id).filter(\.given)
        var latest: [String: VaccineDose] = [:]
        for d in given { for k in (d.diseases.isEmpty ? [d.product] : d.diseases) where (latest[k]?.day ?? "") < d.day { latest[k] = d } }
        let lines = latest.keys.sorted { diseaseWord($0).lowercased() < diseaseWord($1).lowercased() }.map { k -> SummaryLine in
            let d = latest[k]!
            var what = diseaseWord(k)
            if !d.doseLabel.isEmpty { what += ", " + d.doseLabel.prefix(1).lowercased() + d.doseLabel.dropFirst() }
            return SummaryLine(text: "\(what): \(d.day), \(d.product)", detail: "Källa: \(sourceWord(d.meta))")
        }
        return SummarySection(title: "Vaccinationer, senaste dos per sjukdom", lines: lines, emptyNote: nothingEntered)
    }

    /// The test names of the latest draws: the tests that appear on the two most recent sampling days.
    static func labs(_ data: AppData, _ id: String) -> SummarySection {
        let all = data.of(data.labs, id)
        let latestDays = Array(Set(all.map(\.sampleDay)).sorted(by: >).prefix(2))
        let group: (LabValue) -> String = { $0.key.isEmpty ? $0.analysis : $0.key }
        var order: [String] = []
        for l in all.sorted(by: { ($0.sampleDay, $1.analysis) > ($1.sampleDay, $0.analysis) }) where latestDays.contains(l.sampleDay) && !order.contains(group(l)) { order.append(group(l)) }
        let lines = order.compactMap { g -> SummaryLine? in
            let values = Array(all.filter { group($0) == g }.sorted { ($0.sampleDay, $0.id) > ($1.sampleDay, $1.id) }.prefix(3))
            return labLine(values)
        }.sorted { $0.text.lowercased() < $1.text.lowercased() }
        return SummarySection(title: "Blodprov, senaste tre värdena per prov", lines: lines, emptyNote: nothingEntered)
    }

    /// `values` newest first. Values, unit and range stay exactly as printed.
    static func labLine(_ values: [LabValue]) -> SummaryLine? {
        guard let newest = values.first else { return nil }
        let units = Set(values.map(\.unit))
        let shown: String
        if units.count <= 1 { shown = values.map(\.printed).joined(separator: " · ") + (newest.unit.isEmpty ? "" : " " + newest.unit) }
        else { shown = values.map { $0.printed + ($0.unit.isEmpty ? "" : " " + $0.unit) }.joined(separator: " · ") }
        var text = "\(newest.analysis): \(shown)"
        if !newest.rangePrinted.isEmpty { text += " (intervall \(newest.rangePrinted))" }
        var detail = "Provtagning " + values.map(\.sampleDay).joined(separator: " · ")
        if let t = trend(values) { detail += " · " + t.word }
        var seen: [String] = []
        for v in values { let w = sourceWord(v.meta); if !seen.contains(w) { seen.append(w) } }
        detail += " · " + seen.joined(separator: "; ")
        return SummaryLine(text: text, detail: detail)
    }

    /// Newest against the one before it — the SAME rule as on the blood-values screen (`LabAnalysis.trend`),
    /// so the mark on the printed page and the mark on screen can never disagree.
    public static func trend(_ values: [LabValue]) -> Mark? {
        guard values.count >= 2 else { return nil }
        return LabAnalysis.trend(values[0], previous: values[1])?.mark
    }
}

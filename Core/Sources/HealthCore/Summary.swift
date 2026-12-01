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
    /// "besvar", "lakemedel", "overkanslighet", "blodprov", "andrat", "fragor", "vaccin" — screens find a section by it, never by position.
    public var key: String = ""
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
    /// The doctor's summary ends with the heredity line; a printed case folder does not (0.10).
    public var showsHeredity = true
    /// The PDF's file name start ("Sammanställning", "Ärende Knäsmärta").
    public var fileTitle = "Sammanställning"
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
        // 0.10: the order a GP reads in five minutes — problems, medicines, hypersensitivity, labs, what changed, my questions; vaccinations last.
        func k(_ sec: SummarySection, _ key: String) -> SummarySection { var x = sec; x.key = key; return x }
        s.sections = [k(problems(data, id), "besvar"), k(medicines(data, p, today: today), "lakemedel"), k(attention(data, p), "overkanslighet"),
                      k(labs(data, id), "blodprov"), k(changed(data, id, today: today), "andrat"), k(questions(data, id), "fragor"),
                      k(vaccinations(data, id), "vaccin")]
        return s
    }

    public func section(_ key: String) -> SummarySection? { sections.first { $0.key == key } }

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
    static func medicines(_ data: AppData, _ p: Person?, today: String = Day.today) -> SummarySection {
        var lines = p.map { LakemedelRules.summaryLines(data, person: $0.id) } ?? []
        if let p {
            // "What I really take": only where the person ticks in the app — no ticks is not the same as not taken.
            let meds = LakemedelRules.inUse(data, person: p.id)
            for (i, m) in meds.enumerated() where i < lines.count {
                if let t = taken(data, medicine: m, today: today) { lines[i].detail += " · " + t }
            }
        }
        let old = p.map { personLine($0.medicinesNow, at: $0.medicinesNowAt, by: $0.medicinesNowBy, fallback: $0.meta) } ?? []
        lines += old.map { SummaryLine(text: $0.text, detail: oldLineLabel + " · " + $0.detail) }
        return SummarySection(title: "Läkemedel just nu", lines: lines, emptyNote: nothingEntered)
    }
    public static let oldLineLabel = "Egen rad från förr"

    public static let takenDays = 14
    /// "Tagit 26 av 28 gånger de senaste 14 dagarna (avbockat i appen)" — the 14 days before today, from the medicine's start;
    /// nil when the medicine is taken when needed, has no moments, or has no tick at all in those days.
    public static func taken(_ data: AppData, medicine m: Medicine, today: String) -> String? {
        guard !m.asNeeded, !m.slots.isEmpty else { return nil }
        let days = (1...takenDays).compactMap { Day.adding(today, days: -$0) }.filter { m.startDay.isEmpty || $0 >= m.startDay }
        guard !days.isEmpty else { return nil }
        let window = Set(days)
        let ticks = data.intakes.filter { !$0.isRemoved && $0.medicineID == m.id && window.contains($0.day) }
        guard !ticks.isEmpty else { return nil }
        let due = days.count * m.slots.count
        let n = min(due, ticks.filter { $0.status == "tagit" }.count)
        return "Tagit \(n) av \(due) gånger de senaste \(takenDays) dagarna (avbockat i appen)"
    }

    /// Ongoing cases from Hälsoärenden: the name, its ICD-10 code when stated, who stated it, since when.
    static func problems(_ data: AppData, _ id: String) -> SummarySection {
        let lines = ArendenRules.ongoing(data, person: id).map { c -> SummaryLine in
            let code = c.icd10.trimmingCharacters(in: .whitespaces)
            let text = c.name + (code.isEmpty ? "" : " (ICD-10 \(code))")
            var d: [String] = []
            if !c.startDay.isEmpty { d.append("Sedan \(Day.shown(c.startDay))") }
            d.append(c.statedByDoctor ? "angivet av läkare" : "egen anteckning")
            d.append(sourceWord(c.meta))
            return SummaryLine(text: text, detail: d.joined(separator: " · "))
        }
        return SummarySection(title: "Aktuella besvär", lines: lines, emptyNote: nothingEntered)
    }

    public static let doctorKinds: Set<String> = ["lakarbesok", "webbmote"]
    /// The last finished doctor's visit before today (nil = none).
    public static func lastDoctorVisit(_ data: AppData, _ id: String, today: String) -> TimelineEntry? {
        data.of(data.timeline, id).filter { doctorKinds.contains($0.kind) && !Visa.isPlanned($0, today: today) && Day.isExact($0.day) && $0.day < today }
            .max { ($0.day, $0.id) < ($1.day, $1.id) }
    }

    /// What was written down since the last doctor's visit: medicines started and stopped, new cases, new blood values,
    /// new hypersensitivities, given vaccine doses — each with its day.
    static func changed(_ data: AppData, _ id: String, today: String) -> SummarySection {
        guard let last = lastDoctorVisit(data, id, today: today) else {
            return SummarySection(title: "Sedan förra läkarbesöket", lines: [], emptyNote: "Inget läkarbesök finns i appen att räkna från")
        }
        let since = last.day
        func after(_ day: String) -> Bool { Day.isExact(day) && day > since && day <= today }
        var lines: [SummaryLine] = []
        for m in data.of(data.medicines, id) where after(m.startDay) { lines.append(SummaryLine(text: "Började: " + LakemedelRules.title(m), detail: "\(m.startDay) · \(sourceWord(m.meta))")) }
        for m in data.of(data.medicines, id) where after(m.endDay) { lines.append(SummaryLine(text: "Slutade: " + LakemedelRules.title(m), detail: "\(m.endDay) · \(sourceWord(m.meta))")) }
        for c in data.of(data.conditions, id) where after(c.startDay) { lines.append(SummaryLine(text: "Nytt besvär: " + c.name, detail: "\(c.startDay) · \(sourceWord(c.meta))")) }
        for c in data.of(data.conditions, id) where after(c.endDay) { lines.append(SummaryLine(text: "Avslutat besvär: " + c.name, detail: "\(c.endDay) · \(sourceWord(c.meta))")) }
        let labs = data.of(data.labs, id).filter { after($0.sampleDay) }
        if !labs.isEmpty {
            let days = Array(Set(labs.map(\.sampleDay))).sorted()
            lines.append(SummaryLine(text: "Nya blodvärden: \(labs.count) st", detail: "Provtagning " + days.joined(separator: " · ")))
        }
        for a in data.of(data.allergies, id) where after(Day.text(a.meta.createdAt)) {
            lines.append(SummaryLine(text: "Ny överkänslighet: " + AllergiRules.title(a), detail: "\(Day.text(a.meta.createdAt)) · \(sourceWord(a.meta))"))
        }
        for d in data.of(data.doses, id) where d.given && after(d.day) {
            lines.append(SummaryLine(text: "Vaccin: " + (d.product.isEmpty ? d.diseases.map(diseaseWord).joined(separator: ", ") : d.product), detail: "\(d.day) · \(sourceWord(d.meta))"))
        }
        lines.sort { $0.detail < $1.detail }
        return SummarySection(title: "Sedan förra läkarbesöket (\(since))", lines: lines, emptyNote: "Inget nytt skrivet sedan dess")
    }

    /// Open questions of the ongoing cases, the case's name with each.
    static func questions(_ data: AppData, _ id: String) -> SummarySection {
        var lines: [SummaryLine] = []
        for c in ArendenRules.ongoing(data, person: id) {
            for q in ArendenRules.openQuestions(of: c.id, in: data) {
                let t = RichNote.plain(q.text).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                lines.append(SummaryLine(text: t, detail: "Ärende: \(c.name)" + (q.day.isEmpty ? "" : " · skriven \(q.day)")))
            }
        }
        return SummarySection(title: "Mina frågor", lines: lines, emptyNote: "Inga öppna frågor")
    }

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

// MARK: - "Skriv ut ärendet" (0.10): one case folder on A4, drawn by the same page as the summary.

public extension Summary {
    /// The whole case: what it is, visits with what was said and what happens next, questions, steps, its medicines,
    /// the diary with levels, and its costs. Date and source on every line.
    static func caseFolder(_ data: AppData, condition id: String, today: String) -> Summary? {
        guard let c = ArendenRules.condition(id, in: data) else { return nil }
        let p = data.person(c.meta.personID)
        var s = Summary(fullName: p?.name ?? "", born: p?.born ?? "", personnummer: (p?.personnummer ?? "").trimmingCharacters(in: .whitespaces), printedOn: today, sections: [])
        s.showsHeredity = false; s.fileTitle = "Ärende " + c.name
        func sec(_ key: String, _ title: String, _ lines: [SummaryLine], _ empty: String) -> SummarySection { var x = SummarySection(title: title, lines: lines, emptyNote: empty); x.key = key; return x }

        var head: [SummaryLine] = []
        let period = Visa.period(c.startDay, c.endDay)
        let code = c.icd10.trimmingCharacters(in: .whitespaces)
        head.append(SummaryLine(text: c.name + (code.isEmpty ? "" : " (ICD-10 \(code))"),
                                detail: [period.isEmpty ? "Utan datum" : (c.endDay.isEmpty ? "Pågår, " + period : period),
                                         c.statedByDoctor ? "angivet av läkare" : "egen anteckning", sourceWord(c.meta)].joined(separator: " · ")))
        let text = RichNote.plain(c.text).trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { head.append(SummaryLine(text: text, detail: "Egen beskrivning · " + sourceWord(c.meta))) }
        let cons = RichNote.plain(c.consequences).trimmingCharacters(in: .whitespacesAndNewlines)
        if !cons.isEmpty { head.append(SummaryLine(text: "Följder: " + cons, detail: sourceWord(c.meta))) }

        let visits = ArendenRules.visits(of: id, in: data).sorted { ($0.day, $0.id) > ($1.day, $1.id) }.map { e -> SummaryLine in
            var t = (e.title.isEmpty ? VisitKind.of(e.kind).word : e.title) + (e.contact.isEmpty ? "" : ", " + e.contact)
            let said = RichNote.plain(e.said).trimmingCharacters(in: .whitespacesAndNewlines), next = RichNote.plain(e.next).trimmingCharacters(in: .whitespacesAndNewlines)
            if !said.isEmpty { t += ". Sagt: " + said }
            if !next.isEmpty { t += ". Nästa: " + next }
            var d = [e.day.isEmpty ? "okänt datum" : e.day]
            if Visa.isPlanned(e, today: today) { d.append("planerat") }
            if let cost = e.cost, cost > 0 { d.append(Sv.kronor(cost)) }
            d.append(sourceWord(e.meta))
            return SummaryLine(text: t, detail: d.joined(separator: " · "))
        }
        let open = ArendenRules.openQuestions(of: id, in: data).map { SummaryLine(text: RichNote.plain($0.text), detail: "Öppen" + ($0.day.isEmpty ? "" : " · skriven \($0.day)")) }
        let answered = ArendenRules.answeredQuestions(of: id, in: data).map { q in
            SummaryLine(text: RichNote.plain(q.text) + (q.answer.isEmpty ? "" : " — " + RichNote.plain(q.answer)), detail: "Ställd" + (q.doneAt.map { " " + Day.text($0) } ?? ""))
        }
        let steps = ArendenRules.openSteps(of: id, in: data).map { SummaryLine(text: RichNote.plain($0.text), detail: "Kvar" + ($0.dueDay.isEmpty ? "" : " · senast \($0.dueDay)")) }
            + ArendenRules.doneSteps(of: id, in: data).map { SummaryLine(text: RichNote.plain($0.text), detail: "Klart" + ($0.doneAt.map { " " + Day.text($0) } ?? "")) }
        let meds = ArendenRules.medicines(of: id, in: data).map { m in
            SummaryLine(text: LakemedelRules.title(m) + (m.dosage.isEmpty ? "" : ", " + m.dosage),
                        detail: [m.inUse ? "Används" : "Används inte", m.startDay.isEmpty ? "" : "start \(m.startDay)", sourceWord(m.meta)].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        let diary = ArendenRules.notes(of: id, kind: "dagbok", in: data).sorted { ($0.day, $0.id) > ($1.day, $1.id) }.map { n in
            SummaryLine(text: (n.level.map { "\($0) av 10. " } ?? "") + RichNote.plain(n.text), detail: n.day.isEmpty ? "okänt datum" : n.day)
        }
        s.sections = [sec("arende", "Ärende", head, nothingEntered), sec("besok", "Besök", visits, "Inga besök kopplade"),
                      sec("fragor", "Frågor", open + answered, "Inga frågor"), sec("steg", "Nästa steg", steps, "Inga steg"),
                      sec("lakemedel", "Läkemedel i ärendet", meds, "Inga läkemedel kopplade"), sec("dagbok", "Dagbok", diary, "Ingen dagbok")]
        return s
    }
}

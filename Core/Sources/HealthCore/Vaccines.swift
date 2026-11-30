import Foundation

// The vaccine rules: which dose is next, when, by whose rule — and when the app must say "fråga vaccinationsmottagningen".
// 🚨 A day is shown ONLY when product, dates and the person's age band match a named, dated schedule in
// Resources/vaccin-facts.json. Everything else is the ask-word. Nothing is guessed, nothing is judged.

// MARK: - The facts (data with source + date)

public struct FactSource: Codable, Equatable, Hashable {
    public var name: String
    public var url: String
    public var pageDate: String
    public var checked: String
}

public struct VaccineDisease: Codable, Equatable, Identifiable {
    public var key: String
    public var name: String
    public var protects: String
    public var source: FactSource
    public var id: String { key }
}

public struct VaccineProduct: Codable, Equatable {
    public var name: String
    /// Lower-case pieces of a printed name that identify it ("fsme-immun" also finds "FSME-IMMUN Vuxen").
    public var match: [String]
    public var diseases: [String]
    public var source: FactSource
}

public struct VaccineInterval: Codable, Equatable {
    public var years: Int?
    public var months: Int?
    public var days: Int?
    func apply(to day: String) -> String? { Day.adding(day, years: years ?? 0, months: months ?? 0, days: days ?? 0) }
}

public struct ScheduleStep: Codable, Equatable {
    public var label: String
    public var after: VaccineInterval
    public var upTo: VaccineInterval?
}

public struct VaccineSchedule: Codable, Equatable, Identifiable {
    public var id: String
    /// The rule's own name, shown with every date it gives.
    public var name: String
    /// Short word for one-line sentences ("1177", "FASS Encepur").
    public var by: String
    public var diseases: [String]
    /// "series" (a day can follow), "noReminder" (valid for life), "info" (a season rule, no day).
    public var kind: String
    /// Products the rule is written for; nil = any.
    public var products: [String]?
    /// "firstDose": age on the first dose picks the band · "dueDay": age on the day the dose falls due · "none".
    public var ageBasis: String
    public var minAge: Int?
    public var maxAgeExclusive: Int?
    public var steps: [ScheduleStep]
    public var repeatEvery: VaccineInterval?
    public var repeatLabel: String?
    public var completeAfter: Int?
    public var text: String?
    public var note: String?
    public var source: FactSource
}

public struct ProtectionRule: Codable, Equatable {
    public var disease: String
    public var minDoses: Int
    public var minMonthsFromFirst: Int?
    public var lifelong: Bool
    public var years: Int?
    public var atLeast: Bool?
    public var ruleName: String
    public var note: String?
    public var source: FactSource
}

public struct SeasonFact: Codable, Equatable {
    public var startMonthDay: String
    public var endMonthDay: String
    public var reminderFromMonthDay: String
    public var verified: Bool
    public var note: String
    public var source: FactSource
}

public struct RiskArea: Codable, Equatable {
    public var municipality: String
    public var area: Int
    public var source: FactSource
}

public struct TravelFact: Codable, Equatable {
    public var line: String
    public var source: FactSource
}

public struct VaccineFacts: Codable, Equatable {
    public var checked: String
    public var diseases: [VaccineDisease]
    public var products: [VaccineProduct]
    public var schedules: [VaccineSchedule]
    public var protection: [ProtectionRule]
    public var season: SeasonFact
    public var riskAreas: [RiskArea]
    public var travel: TravelFact

    /// The bundled file. A missing or broken file is a build mistake, so it stops loudly in tests.
    public static let shared: VaccineFacts = {
        guard let url = Bundle.module.url(forResource: "vaccin-facts", withExtension: "json"),
              let raw = try? Data(contentsOf: url),
              let facts = try? JSONDecoder().decode(VaccineFacts.self, from: raw) else {
            fatalError("vaccin-facts.json is missing or unreadable")
        }
        return facts
    }()

    public func disease(_ key: String) -> VaccineDisease? { diseases.first { $0.key == key } }
    public func diseaseName(_ key: String) -> String { disease(key)?.name ?? key }
    /// The known product a printed name belongs to ("FSME-IMMUN Vuxen" → "FSME-Immun"), or nil.
    public func product(named printed: String) -> VaccineProduct? {
        let p = printed.lowercased()
        guard !p.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return products.first { prod in prod.match.contains { p.contains($0) } }
    }
}

// MARK: - What the rules answer

/// The words that stand where a day is not known.
public let vaccinAskWord = "fråga vaccinationsmottagningen"

/// One day by one named rule.
public struct RuleSuggestion: Equatable, Identifiable {
    public var id: String { scheduleID + "|" + from }
    public var scheduleID: String
    public var ruleName: String
    public var by: String
    /// "Dos 4", "Påfyllnadsdos".
    public var label: String
    /// The first day the rule allows, and the last when the rule gives a window.
    public var from: String
    public var to: String?
    public var note: String
    public var source: FactSource
    /// The day counted as "the day" for being overdue.
    public var lastDay: String { to ?? from }
}

public enum NextDose: Equatable {
    /// Not a dose yet — nothing to say.
    case none
    /// One or more named rules give a day. Several rules may disagree; each is shown.
    case suggestions([RuleSuggestion])
    /// The series is complete by its rule.
    case complete(ruleName: String, source: FactSource)
    /// Valid for life: no reminder (yellow fever).
    case noReminder(text: String, ruleName: String, source: FactSource)
    /// A season rule without a day (covid-19, influenza).
    case info(text: String, ruleName: String, source: FactSource)
    /// No rule applies to this product, these dates or this age: say so and send them to the clinic.
    case ask(reason: String)
}

public struct SeriesState: Equatable {
    public var given: Int
    public var total: Int
    /// "dos 2 av 3", "dos 1", "3 doser".
    public var text: String
}

public enum Protection: Equatable {
    case until(day: String, atLeast: Bool, ruleName: String, source: FactSource)
    case lifelong(ruleName: String, source: FactSource)
    case latest(day: String)
    case none
    /// "skyddad till 2047-10-05" only where a rule gives an end; otherwise "senaste dos 2022-06-30".
    public var text: String {
        switch self {
        case let .until(day, atLeast, _, _): return "skyddad till \(atLeast ? "minst " : "")\(Day.shown(day))"
        case .lifelong: return "skyddad livet ut enligt källan"
        case let .latest(day): return "senaste dos \(Day.shown(day))"
        case .none: return ""
        }
    }
}

/// One person and one disease with something coming: a planned dose of mine and/or days by rule.
public struct Upcoming: Identifiable, Equatable {
    public var id: String { personID + "|" + disease }
    public var personID: String
    public var disease: String
    public var planned: [VaccineDose]
    public var suggestions: [RuleSuggestion]
    /// Earliest day shown for it (planned or by rule), for sorting.
    public var sortDay: String
    /// True when my planned dose and the rule's day are not the same day (both are shown; neither is wrong).
    public var plannedDiffers: Bool
}

// MARK: - The rules

public enum VaccineRules {

    // MARK: Series state

    /// The given doses of one disease, in order.
    public static func given(_ data: AppData, person: String, disease: String) -> [VaccineDose] {
        data.of(data.doses, person).filter { $0.given && $0.diseases.contains(disease) }
            .sorted { ($0.day, $0.doseNumber) < ($1.day, $1.doseNumber) }
    }
    public static func planned(_ data: AppData, person: String, disease: String) -> [VaccineDose] {
        data.of(data.doses, person).filter { !$0.given && $0.diseases.contains(disease) }.sorted { $0.day < $1.day }
    }

    public static func series(_ data: AppData, person: String, disease: String) -> SeriesState {
        let g = given(data, person: person, disease: disease)
        let n = max(g.count, g.map(\.doseNumber).max() ?? 0)
        let total = g.map(\.seriesTotal).max() ?? 0
        guard n > 0 else { return SeriesState(given: 0, total: total, text: "") }
        // A booster has no number on the card: say how many doses there are instead of inventing "dos 5".
        let numbered = g.contains { $0.doseNumber > 0 }
        let text = numbered ? (total > 0 ? "dos \(n) av \(total)" : "dos \(n)") : "\(n) dos\(n == 1 ? "" : "er")"
        return SeriesState(given: n, total: total, text: text)
    }

    // MARK: The next dose

    public static func next(_ data: AppData, person: String, disease: String, facts: VaccineFacts = .shared) -> NextDose {
        let doses = given(data, person: person, disease: disease)
        guard !doses.isEmpty else { return .none }
        let schedules = facts.schedules.filter { $0.diseases.contains(disease) }
        if let s = schedules.first(where: { $0.kind == "noReminder" }) {
            return .noReminder(text: s.text ?? "", ruleName: s.name, source: s.source)
        }
        if let s = schedules.first(where: { $0.kind == "info" }) {
            return .info(text: s.text ?? "", ruleName: s.name, source: s.source)
        }
        let series = schedules.filter { $0.kind == "series" }
        guard !series.isEmpty else { return .ask(reason: "Appens källor har ingen regel för den här vaccinationen: \(vaccinAskWord).") }
        guard let born = data.person(person)?.born, Day.isValid(born) else { return .ask(reason: "Födelsedatum saknas: \(vaccinAskWord).") }

        var found: [RuleSuggestion] = []
        var complete: (String, FactSource)?
        var reason: String?
        for s in series {
            switch evaluate(s, doses: doses, born: born, facts: facts) {
            case let .suggestion(x): found.append(x)
            case let .complete(n, src): complete = (n, src)
            case let .blocked(r): reason = reason ?? r
            case .notApplicable: break
            }
        }
        if !found.isEmpty { return .suggestions(found.sorted { ($0.from, $0.scheduleID) < ($1.from, $1.scheduleID) }) }
        if let c = complete { return .complete(ruleName: c.0, source: c.1) }
        return .ask(reason: reason ?? "Ingen regel i appens källor passar produkt, datum och ålder: \(vaccinAskWord).")
    }

    private enum Outcome { case suggestion(RuleSuggestion), complete(String, FactSource), blocked(String), notApplicable }

    private static func evaluate(_ s: VaccineSchedule, doses all: [VaccineDose], born: String, facts: VaccineFacts) -> Outcome {
        // A repeat-only rule (every 20 years) looks at the latest dose only; a series looks at all of them.
        let doses = s.steps.isEmpty ? Array(all.suffix(1)) : all
        for d in doses {
            guard Day.isExact(d.day) else {
                return .blocked("Dosen \(Day.shown(d.day).isEmpty ? "saknar dag" : "har bara \(Day.shown(d.day))") och därför ges ingen dag: \(vaccinAskWord).")
            }
            guard let p = facts.product(named: d.product) else {
                return .blocked(d.product.isEmpty ? "Produkten saknas på dosen: \(vaccinAskWord)." : "Produkten ”\(d.product)” finns inte i appens källor: \(vaccinAskWord).")
            }
            if let allowed = s.products, !allowed.contains(where: { $0.caseInsensitiveCompare(p.name) == .orderedSame }) { return .notApplicable }
        }
        if s.ageBasis == "firstDose" {
            guard let age = Day.age(born: born, on: doses[0].day), inBand(age, s) else { return .notApplicable }
        }
        let n = doses.count
        // Doses given sooner than the rule allows (a quick schedule) are not this rule's schedule.
        if n > 1 {
            for i in 1..<n where i - 1 < s.steps.count {
                guard let earliest = s.steps[i - 1].after.apply(to: doses[i - 1].day), earliest <= doses[i].day else {
                    return .blocked("Doserna ligger tätare än regeln ”\(s.by)” anger: \(vaccinAskWord).")
                }
            }
        }
        let last = doses[n - 1].day
        let step: ScheduleStep
        if n - 1 < s.steps.count {
            step = s.steps[n - 1]
        } else if let done = s.completeAfter, n >= done {
            return .complete(s.name, s.source)
        } else if let every = s.repeatEvery {
            step = ScheduleStep(label: s.repeatLabel ?? "Påfyllnadsdos", after: every, upTo: nil)
        } else {
            return .blocked("Regeln ”\(s.by)” anger inte en dag för fler doser: \(vaccinAskWord).")
        }
        guard let from = step.after.apply(to: last) else { return .notApplicable }
        if s.ageBasis == "dueDay" {
            guard let age = Day.age(born: born, on: from), inBand(age, s) else { return .notApplicable }
        }
        return .suggestion(RuleSuggestion(scheduleID: s.id, ruleName: s.name, by: s.by, label: step.label, from: from,
                                          to: step.upTo.flatMap { $0.apply(to: last) }, note: s.note ?? "", source: s.source))
    }

    private static func inBand(_ age: Int, _ s: VaccineSchedule) -> Bool {
        age >= (s.minAge ?? 0) && age < (s.maxAgeExclusive ?? Int.max)
    }

    // MARK: Protection

    public static func protection(_ data: AppData, person: String, disease: String, facts: VaccineFacts = .shared) -> Protection {
        let g = given(data, person: person, disease: disease)
        guard let last = g.last else { return .none }
        for r in facts.protection where r.disease == disease && g.count >= r.minDoses {
            // Lifelong needs only the count of doses; an end date needs every day exact.
            if r.lifelong && r.minMonthsFromFirst == nil { return .lifelong(ruleName: r.ruleName, source: r.source) }
            let exact = g.filter { Day.isExact($0.day) }
            guard exact.count == g.count, let first = exact.first else { continue }
            var enough = exact
            if let gap = r.minMonthsFromFirst {
                // The dose that counts is the earliest one far enough after the first.
                guard let i = exact.firstIndex(where: { d in (Day.adding(first.day, months: gap) ?? "9999") <= d.day }), i + 1 >= r.minDoses else { continue }
                enough = Array(exact[0...i])
            }
            if r.lifelong { return .lifelong(ruleName: r.ruleName, source: r.source) }
            if let years = r.years, let completing = enough.last?.day, let end = Day.adding(completing, years: years) {
                return .until(day: end, atLeast: r.atLeast ?? false, ruleName: r.ruleName, source: r.source)
            }
        }
        return last.day.isEmpty ? Protection.none : .latest(day: last.day)
    }

    // MARK: What is coming

    public static func upcoming(_ data: AppData, person: String, facts: VaccineFacts = .shared) -> [Upcoming] {
        let people = person.isEmpty ? data.livePeople.map(\.id) : [person]
        var out: [Upcoming] = []
        for pid in people {
            let keys = Set(data.of(data.doses, pid).flatMap(\.diseases))
            for key in keys.sorted() {
                let plan = planned(data, person: pid, disease: key)
                var sug: [RuleSuggestion] = []
                if case let .suggestions(x) = next(data, person: pid, disease: key, facts: facts) { sug = x }
                guard !plan.isEmpty || !sug.isEmpty else { continue }
                let days = (plan.map(\.day) + sug.map(\.from)).filter { !$0.isEmpty }
                let differs = !plan.isEmpty && !sug.isEmpty && !plan.contains { p in sug.contains { $0.from == p.day } }
                out.append(Upcoming(personID: pid, disease: key, planned: plan, suggestions: sug, sortDay: days.min() ?? "9999", plannedDiffers: differs))
            }
        }
        return out.sorted { ($0.sortDay, $0.disease) < ($1.sortDay, $1.disease) }
    }

    /// "9 doser · nästa: TBE dos 4, 2026-06-02 enligt 1177" — the one sentence at the top.
    public static func headline(_ data: AppData, person: String, facts: VaccineFacts = .shared) -> String {
        let n = data.of(data.doses, person).filter(\.given).count
        let count = "\(n) dos\(n == 1 ? "" : "er")"
        let up = upcoming(data, person: person, facts: facts)
        guard let first = up.first else { return count }
        let name = facts.diseaseName(first.disease).components(separatedBy: " (").first ?? ""
        if let s = first.suggestions.first(where: { $0.from == first.sortDay }) ?? first.suggestions.first {
            return "\(count) · nästa: \(name) \(s.label.lowercased()), \(Day.shown(s.from)) enligt \(s.by)"
        }
        if let p = first.planned.first { return "\(count) · planerad: \(name) \(p.doseLabel.lowercased()), \(Day.shown(p.day))" }
        return count
    }

    // MARK: Today

    /// Doses that come due by a rule: shown `noticeDays` before their day; overdue once the day has passed.
    /// For TBE also "i god tid före fästingsäsongen" from the reminder day when the dose falls before or during the season.
    public static func todayItems(_ data: AppData, person: String, today: String, noticeDays: Int = 30, facts: VaccineFacts = .shared) -> [TodayItem] {
        var out: [TodayItem] = []
        for u in upcoming(data, person: person, facts: facts) {
            for s in u.suggestions {
                let overdue = s.lastDay < today
                let untilDay = Day.days(from: today, to: s.from) ?? Int.max
                let inNotice = untilDay <= noticeDays
                let early = u.disease == "tbe" && beforeSeason(today: today, due: s.from, season: facts.season)
                guard overdue || inNotice || early else { continue }
                let name = facts.diseaseName(u.disease).components(separatedBy: " (").first ?? u.disease
                var text = "\(name) \(s.label.lowercased()) enligt \(s.by)"
                if early && !overdue && !inNotice { text += " · i god tid före fästingsäsongen" }
                out.append(TodayItem(id: "booster-\(u.personID)-\(s.id)", kind: .booster, module: "vaccin", personID: u.personID, text: text,
                                     day: s.from, overdue: overdue, recordID: u.planned.first?.id ?? ""))
            }
        }
        return out
    }

    /// From the reminder day (1 February) until the season ends, when the dose falls before or during the season.
    static func beforeSeason(today: String, due: String, season: SeasonFact) -> Bool {
        guard today.count == 10, due.count == 10 else { return false }
        let year = String(today.prefix(4))
        let reminderFrom = year + "-" + season.reminderFromMonthDay, end = year + "-" + season.endMonthDay
        return today >= reminderFrom && today <= end && due <= end
    }

    // MARK: The card

    /// A dose lacking a product or a dose number (a booster written "Påfyllnadsdos" has a label, so it is complete).
    public static func needsFinishing(_ d: VaccineDose) -> Bool {
        d.product.trimmingCharacters(in: .whitespaces).isEmpty
            || (d.doseNumber == 0 && d.doseLabel.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    /// One vaccine for many doses at once ("Fyll i flera"). The product goes on every dose. What it protects against is set
    /// ONLY on a dose that names no disease yet: from `diseases`, or — when that is empty — from the known product.
    /// Nothing else on a dose changes. Returns only the doses that changed (each is saved and logged on its own).
    public static func applyProduct(_ product: String, diseases: [String], to doses: [VaccineDose], facts: VaccineFacts = .shared) -> [VaccineDose] {
        let name = product.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return [] }
        let chosen = diseases.isEmpty ? (facts.product(named: name)?.diseases ?? []) : diseases
        // The order of the facts, so the card reads the same however the boxes were ticked.
        let order = facts.diseases.map(\.key)
        let ordered = order.filter { chosen.contains($0) } + chosen.filter { !order.contains($0) }.sorted()
        return doses.compactMap { d in
            var x = d
            x.product = name
            if x.diseases.isEmpty { x.diseases = ordered }
            return x == d ? nil : x
        }
    }

    /// "2019", "2019-06" or "2019-06-12" as typed; nil when it is not a real day. Month and year alone stay as they are.
    public static func normalizedDay(_ typed: String) -> String? {
        let t = typed.trimmingCharacters(in: .whitespaces)
        let parts = t.split(separator: "-", omittingEmptySubsequences: false)
        let shape = parts.count == 1 ? [4] : parts.count == 2 ? [4, 2] : parts.count == 3 ? [4, 2, 2] : []
        guard !shape.isEmpty, zip(parts, shape).allSatisfy({ $0.count == $1 && $0.allSatisfy(\.isNumber) }), Day.isValid(t) else { return nil }
        // Day.date is forgiving about 2019-02-31 (it rolls over); an invented day must not pass.
        if parts.count == 3, let d = Day.date(t), Day.text(d) != t { return nil }
        if parts.count == 2, let m = Int(parts[1]), !(1...12).contains(m) { return nil }
        return t
    }

    /// Diseases a person has doses for, in the order of the facts.
    public static func diseasesWithDoses(_ data: AppData, person: String, facts: VaccineFacts = .shared) -> [String] {
        let keys = Set(data.of(data.doses, person).filter(\.given).flatMap(\.diseases))
        let known = facts.diseases.map(\.key).filter { keys.contains($0) }
        return known + keys.subtracting(known).sorted()
    }
}

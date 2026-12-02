import Foundation

// Kostnader (0.10): every cost the app knows, in one place, and the two Swedish high-cost protections — ungefär.
// The app counts what the person wrote down; the region (and the pharmacy) count what really applies. It never
// promises a frikort or a refund, and it never counts dental costs here (Tandvård has its own protection).

public struct CostCategory: Equatable, Identifiable, Hashable {
    public let key: String, word: String, symbol: String
    public var id: String { key }
    public static let all: [CostCategory] = [
        CostCategory(key: "vard", word: "Vård", symbol: "stethoscope"),
        CostCategory(key: "tandvard", word: "Tandvård", symbol: "mouth"),
        CostCategory(key: "kroppsvard", word: "Kroppsvård", symbol: "figure.stand"),
        CostCategory(key: "sinne", word: "Samtal", symbol: "bubble.left.and.bubble.right"),
        CostCategory(key: "vaccin", word: "Vaccin", symbol: "syringe"),
        CostCategory(key: "lakemedel", word: "Läkemedel", symbol: "pills"),
        CostCategory(key: "annat", word: "Annat", symbol: "ellipsis.circle"),
    ]
    public static func of(_ key: String) -> CostCategory { all.first { $0.key == key } ?? all.last! }
    /// Which category a visit's kind belongs to.
    public static func forVisit(_ kind: String) -> CostCategory {
        switch kind {
        case "tandlakare": return of("tandvard")
        case "kiropraktor", "massage", "fysioterapi", "naprapat": return of("kroppsvard")
        case "samtal": return of("sinne")
        case "vaccination": return of("vaccin")
        case "lakarbesok", "hudlakare", "halsokontroll", "blodprov", "webbmote", "fystest": return of("vard")
        default: return of("annat")
        }
    }
}

/// Which high-cost protection a cost counts toward.
public enum CeilingKind: String, Equatable, CaseIterable {
    case vard, lakemedel
    public var title: String { self == .vard ? "Högkostnadsskydd, vård" : "Högkostnadsskydd, läkemedel" }
    public var tileWord: String { self == .vard ? "kvar till frikort, vård" : "kvar till frikort, läkemedel" }
}

public struct CostItem: Equatable, Identifiable {
    public enum Source: String, Equatable { case visit, dose, payment }
    public var id: String { source.rawValue + ":" + recordID }
    public var personID: String
    public var day: String
    public var category: CostCategory
    public var title: String
    /// Who or where ("Vårdcentralen Ljura", "Apoteket Hjärtat").
    public var who: String
    public var amount: Double
    public var counter: CeilingKind?
    public var source: Source
    public var recordID: String
    public var paperCount: Int
    /// What of `amount` counts toward the protection when only part does (a receipt split into prescription and
    /// over-the-counter rows, 0.11). Nil = the whole amount.
    public var counted: Double? = nil
    public var countingAmount: Double { counted ?? amount }
}

public struct CostYear: Equatable {
    public var year: String
    public var items: [CostItem]
    public var total: Double { items.reduce(0) { $0 + $1.amount } }
    /// Only the categories with money in them, in the table's order.
    public var byCategory: [(category: CostCategory, amount: Double)] {
        CostCategory.all.compactMap { c in
            let a = items.filter { $0.category == c }.reduce(0) { $0 + $1.amount }
            return a > 0 ? (c, a) : nil
        }
    }
    /// "2026 · 14 kostnader · 6 420 kr"
    public var heading: String { "\(year) · \(items.count) \(items.count == 1 ? "kostnad" : "kostnader") · \(Sv.kronor(total))" }
    public static func == (a: CostYear, b: CostYear) -> Bool { a.year == b.year && a.items == b.items }
}

/// One 12-month period of a high-cost protection.
public struct CeilingPeriod: Equatable {
    public var kind: CeilingKind
    public var start: String
    /// The last day of the period.
    public var end: String
    public var ceiling: Double
    /// What counted in the period, capped at the ceiling (after it the person pays nothing for counting care).
    public var paid: Double
    /// The day the ceiling was reached ("" = not reached).
    public var reachedDay: String
    public var items: [CostItem]
    public var left: Double { max(0, ceiling - paid) }
    public var progress: Double { ceiling > 0 ? min(1, paid / ceiling) : 0 }
    public func contains(_ day: String) -> Bool { day >= start && day <= end }
    public func isFree(on day: String) -> Bool { !reachedDay.isEmpty && day >= reachedDay && day <= end }
}

public struct KostnaderFacts: Codable, Equatable {
    public struct Ceiling: Codable, Equatable { public var ceiling: Double; public var periodMonths: Int; public var year: Int?; public var steps: [Double]? }
    public var checked: String
    public var region: String
    public var outpatient: Ceiling
    public var medicines: Ceiling
    public var countingKinds: [String]
    public var facts: [TandvardFact]
    public func fact(_ key: String) -> TandvardFact? { facts.first { $0.key == key } }
    public static let empty = KostnaderFacts(checked: "", region: "", outpatient: Ceiling(ceiling: 0, periodMonths: 12), medicines: Ceiling(ceiling: 0, periodMonths: 12),
                                             countingKinds: [], facts: [])
    public static let shared: KostnaderFacts = {
        // Without the file the page shows no ceiling figures — it must never stop the app. `Tools/release.sh` refuses a build without it.
        guard let url = Bundle.module.url(forResource: "kostnader-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url), let facts = try? JSONDecoder().decode(KostnaderFacts.self, from: data) else { return .empty }
        return facts
    }()
    public func ceiling(_ kind: CeilingKind) -> Ceiling { kind == .vard ? outpatient : medicines }
}

public enum KostnaderRules {
    public static let approx = "ungefär"
    public static let regionCounts = "Regionen räknar det som gäller."

    // MARK: What counts

    /// A done visit counts toward the outpatient protection by its own switch, else by its kind.
    public static func counts(visit e: TimelineEntry, facts: KostnaderFacts = .shared) -> Bool {
        switch e.ceiling {
        case "ja": return true
        case "nej": return false
        default: return facts.countingKinds.contains(e.kind)
        }
    }
    public static func counts(payment p: Payment) -> Bool {
        switch p.counts {
        case "ja": return true
        case "nej": return false
        default: return p.kind == "apotek"
        }
    }
    /// A payment with a day and an amount above zero can be saved.
    public static func canSave(_ p: Payment) -> Bool { Day.isExact(p.day) && (p.amount ?? 0) > 0 }

    // MARK: Items

    /// Every DONE cost of one person ("" = both), newest first. Planned visits are not costs yet.
    /// A vaccine dose's cost is left out when a vaccination visit of the same person and day already carries a cost (no double count).
    public static func items(_ data: AppData, person: String, today: String = Day.today, facts: KostnaderFacts = .shared) -> [CostItem] {
        var out: [CostItem] = []
        let visits = data.of(data.timeline, person).filter { !Visa.isPlanned($0, today: today) }
        for e in visits {
            guard let c = e.cost, c > 0 else { continue }
            let cat = CostCategory.forVisit(e.kind)
            out.append(CostItem(personID: e.meta.personID, day: e.day, category: cat, title: e.title.isEmpty ? VisitKind.of(e.kind).word : e.title,
                                who: e.contact, amount: c, counter: counts(visit: e, facts: facts) ? .vard : nil,
                                source: .visit, recordID: e.id, paperCount: e.paperIDs.count + e.receiptIDs.count))
        }
        let pricedVaccinationDays = Set(visits.filter { $0.kind == "vaccination" && ($0.cost ?? 0) > 0 }.map { $0.meta.personID + "|" + $0.day })
        for d in data.of(data.doses, person) where d.given {
            guard let c = d.cost, c > 0, !pricedVaccinationDays.contains(d.meta.personID + "|" + d.day) else { continue }
            out.append(CostItem(personID: d.meta.personID, day: d.day, category: .of("vaccin"), title: d.product.isEmpty ? "Vaccination" : d.product,
                                who: d.place, amount: c, counter: nil, source: .dose, recordID: d.id, paperCount: d.paperIDs.count))
        }
        for p in data.of(data.payments, person) {
            guard let a = p.amount, a > 0 else { continue }
            let cat: CostCategory = p.kind == "apotek" ? .of("lakemedel") : .of("annat")
            let part = KvittoRules.countedAmount(p)
            let counter: CeilingKind? = (part ?? 0) > 0 ? (p.kind == "apotek" ? .lakemedel : .vard) : nil
            out.append(CostItem(personID: p.meta.personID, day: p.day, category: cat, title: p.what.isEmpty ? (p.kind == "apotek" ? "Apoteksköp" : "Kostnad") : p.what,
                                who: p.place, amount: a, counter: counter, source: .payment, recordID: p.id, paperCount: p.paperIDs.count,
                                counted: part.flatMap { $0 < a ? $0 : nil }))
        }
        return out.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }

    public static func total(_ items: [CostItem]) -> Double { items.reduce(0) { $0 + $1.amount } }

    /// The last 12 months up to and including today.
    public static func last12Months(_ items: [CostItem], today: String) -> [CostItem] {
        guard let from = Day.adding(today, months: -12) else { return [] }
        return items.filter { $0.day > from && $0.day <= today }
    }

    /// Year by year, newest first; costs without a known year last ("Utan datum").
    public static func years(_ items: [CostItem]) -> [CostYear] {
        var by: [String: [CostItem]] = [:]
        for i in items { by[Visa.yearText(i.day), default: []].append(i) }
        return by.keys.sorted { a, b in
            if a == Visa.noDate { return false }
            if b == Visa.noDate { return true }
            return a > b
        }.map { CostYear(year: $0, items: by[$0]!) }
    }

    public static func filter(_ items: [CostItem], categories: Set<String>) -> [CostItem] {
        categories.isEmpty ? items : items.filter { categories.contains($0.category.key) }
    }

    // MARK: The high-cost protections (per person — a frikort is personal)

    /// Every period from the first counting payment on: 12 months each (first day to the day before the same day a year
    /// later); the next period starts at the first counting payment after the last one ended.
    public static func periods(_ items: [CostItem], kind: CeilingKind, facts: KostnaderFacts = .shared) -> [CeilingPeriod] {
        let c = facts.ceiling(kind)
        let counting = items.filter { $0.counter == kind && Day.isExact($0.day) }.sorted { ($0.day, $0.id) < ($1.day, $1.id) }
        var out: [CeilingPeriod] = []
        for i in counting {
            if var last = out.last, last.contains(i.day) {
                if last.reachedDay.isEmpty {
                    last.paid = min(c.ceiling, last.paid + i.countingAmount)
                    if last.paid >= c.ceiling { last.reachedDay = i.day }
                }
                last.items.append(i)
                out[out.count - 1] = last
            } else {
                guard let next = Day.adding(i.day, months: c.periodMonths), let end = Day.adding(next, days: -1) else { continue }
                let paid = min(c.ceiling, i.countingAmount)
                out.append(CeilingPeriod(kind: kind, start: i.day, end: end, ceiling: c.ceiling, paid: paid,
                                         reachedDay: paid >= c.ceiling ? i.day : "", items: [i]))
            }
        }
        return out
    }

    /// The period running today, if any.
    public static func current(_ items: [CostItem], kind: CeilingKind, today: String, facts: KostnaderFacts = .shared) -> CeilingPeriod? {
        periods(items, kind: kind, facts: facts).last { $0.contains(today) }
    }

    /// One sentence for the card: "Betalt 850 av 1 450 kr · 600 kr kvar till frikort · perioden 2026-03-04 – 2027-03-03".
    public static func ceilingLine(_ items: [CostItem], kind: CeilingKind, today: String, facts: KostnaderFacts = .shared) -> String {
        guard facts.ceiling(kind).ceiling > 0 else { return "Inga belopp att räkna med just nu." }
        guard let p = current(items, kind: kind, today: today, facts: facts) else {
            return kind == .vard ? "Ingen period pågår. Nästa börjar vid nästa besök som räknas."
                                 : "Ingen period pågår. Nästa börjar vid nästa köp som räknas."
        }
        if p.isFree(on: today) { return "Frikort till \(p.end), \(approx). Betalt \(Sv.kronor(p.paid)) från \(p.start)." }
        return "Betalt \(Sv.kronor(p.paid)) av \(Sv.kronor(p.ceiling)) · \(Sv.kronor(p.left)) kvar till frikort · perioden \(p.start) – \(p.end)"
    }

    /// What is left to the frikort today: the ceiling when no period runs, 0 when frikort.
    public static func left(_ items: [CostItem], kind: CeilingKind, today: String, facts: KostnaderFacts = .shared) -> Double {
        current(items, kind: kind, today: today, facts: facts)?.left ?? facts.ceiling(kind).ceiling
    }

    /// The band's figure on the first screen: "2 340 kr senaste 12 månaderna", or "" when there is no cost.
    public static func figure(_ data: AppData, person: String, today: String = Day.today) -> String {
        let t = total(last12Months(items(data, person: person, today: today), today: today))
        return t > 0 ? "\(Sv.kronor(t)) på ett år" : ""
    }
}

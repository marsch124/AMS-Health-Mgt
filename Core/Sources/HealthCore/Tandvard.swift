import Foundation

// Tandvård (0.6): the rules behind the tooth chart, the list of dental work and the state dental support.
// The app shows what the person wrote off the receipt and what the official pages print — it never works out
// what Försäkringskassan pays, and never says a tooth or a treatment is good or bad.

// MARK: - Facts (tandvard-facts.json — every amount with its source and the day it was checked)

public struct TandvardFact: Codable, Equatable, Identifiable {
    public var key: String, title: String, text: String, url: String, sourceName: String
    /// The page's own "senast uppdaterad" day ("" when the page prints none).
    public var pageDate: String
    public var checked: String
    public var id: String { key }
}

public struct TandvardFacts: Codable, Equatable {
    public struct Band: Codable, Equatable {
        /// "Det år du fyller …": the age the person reaches during the year.
        public var fromAge: Int, toAge: Int
        public var amount: Double
        /// A temporary rule for one year only (0 = every year).
        public var onlyYear: Int
    }
    public struct Allowance: Codable, Equatable { public var bands: [Band]; public var freeThroughAge: Int }
    public struct HighCost: Codable, Equatable { public var ownUpTo: Double, halfUpTo: Double; public var paidShareMid: Int, paidShareTop: Int, periodMonths: Int }
    public struct Senior: Codable, Equatable { public var fromAge: Int, ownShare: Int }
    public var checked: String
    public var allowance: Allowance
    public var highCost: HighCost
    public var senior: Senior
    public var facts: [TandvardFact]
    public func fact(_ key: String) -> TandvardFact? { facts.first { $0.key == key } }
    public static let empty = TandvardFacts(checked: "", allowance: Allowance(bands: [], freeThroughAge: 0),
                                            highCost: HighCost(ownUpTo: 0, halfUpTo: 0, paidShareMid: 0, paidShareTop: 0, periodMonths: 12),
                                            senior: Senior(fromAge: 0, ownShare: 0), facts: [])
    public static let shared: TandvardFacts = {
        // Without the file the page shows no support figures — it must never stop the app (a stale build once left a
        // facts file out). `Tools/release.sh` refuses to upload a build without it, and a test reads it.
        guard let url = Bundle.module.url(forResource: "tandvard-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url), let facts = try? JSONDecoder().decode(TandvardFacts.self, from: data) else { return .empty }
        return facts
    }()
}

// MARK: - Words

/// What was done. The words are the ones on a Swedish dental receipt.
public struct DentalKind: Equatable, Identifiable {
    public let key: String, word: String
    /// An SF Symbol.
    public let symbol: String
    /// true = it is normally about one or more teeth; false = the whole mouth.
    public let perTooth: Bool
    public var id: String { key }
    public static let all: [DentalKind] = [
        DentalKind(key: "undersokning", word: "Undersökning", symbol: "magnifyingglass", perTooth: false),
        DentalKind(key: "rontgen", word: "Röntgen", symbol: "rays", perTooth: false),
        DentalKind(key: "rengoring", word: "Rengöring", symbol: "sparkles", perTooth: false),
        DentalKind(key: "tandkott", word: "Tandköttsmätning", symbol: "ruler", perTooth: false),
        DentalKind(key: "fyllning", word: "Fyllning", symbol: "app.fill", perTooth: true),
        DentalKind(key: "rotfyllning", word: "Rotfyllning", symbol: "arrow.down.to.line", perTooth: true),
        DentalKind(key: "krona", word: "Krona", symbol: "crown", perTooth: true),
        DentalKind(key: "bro", word: "Bro", symbol: "link", perTooth: true),
        DentalKind(key: "implantat", word: "Implantat", symbol: "pin.fill", perTooth: true),
        DentalKind(key: "utdragning", word: "Tandutdragning", symbol: "xmark.circle", perTooth: true),
        DentalKind(key: "bettskena", word: "Bettskena", symbol: "moon.zzz.fill", perTooth: false),
        DentalKind(key: "annat", word: "Annat", symbol: "ellipsis.circle", perTooth: false),
    ]
    public static func of(_ key: String) -> DentalKind { all.first { $0.key == key } ?? all.last! }
}

/// What is known about one tooth. "" = it is there and nothing special is said.
public struct ToothState: Equatable, Identifiable {
    public let key: String, word: String
    public var id: String { key }
    public static let all: [ToothState] = [
        ToothState(key: "", word: "Finns"),
        ToothState(key: "saknas", word: "Saknas"),
        ToothState(key: "utdragen", word: "Utdragen"),
        ToothState(key: "ej_frambruten", word: "Ej frambruten"),
        ToothState(key: "implantat", word: "Implantat"),
    ]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Finns" }
    /// The tooth is not in the mouth: the chart draws it with a dashed outline.
    public static func isGone(_ key: String) -> Bool { key == "saknas" || key == "utdragen" || key == "ej_frambruten" }
}

/// The five tooth surfaces as a Swedish dentist writes them.
public struct ToothSurface: Equatable, Identifiable {
    public let key: String, word: String
    public var id: String { key }
    public static let all: [ToothSurface] = [
        ToothSurface(key: "M", word: "Mesial (framåt)"), ToothSurface(key: "D", word: "Distal (bakåt)"),
        ToothSurface(key: "O", word: "Ocklusal (tuggyta)"), ToothSurface(key: "B", word: "Buckal (mot kinden)"),
        ToothSurface(key: "L", word: "Lingual (mot tungan)"),
    ]
}

/// One tooth on the chart: what it shows.
public struct ToothInfo: Equatable, Identifiable {
    public let fdi: Int
    public let state: String
    /// How many things done name this tooth.
    public let count: Int
    public var id: Int { fdi }
    public var hasHistory: Bool { count > 0 }
    public var isGone: Bool { ToothState.isGone(state) }
}

/// The sums of what the person wrote off the receipts in a stretch of days.
public struct DentalSums: Equatable {
    public var from: String, to: String
    /// true = the period's first day was typed by the person; false = simply the last twelve months.
    public var typedStart: Bool
    public var works: Int
    public var price: Double, reference: Double, support: Double
    public var withReference: Int
}

public enum TandvardRules {
    // MARK: The chart

    /// The upper and the lower row as the DENTIST sees the person: the person's right side is on the left.
    public static let upper = [18, 17, 16, 15, 14, 13, 12, 11, 21, 22, 23, 24, 25, 26, 27, 28]
    public static let lower = [48, 47, 46, 45, 44, 43, 42, 41, 31, 32, 33, 34, 35, 36, 37, 38]
    public static let all = upper + lower
    public static func isTooth(_ n: Int) -> Bool { all.contains(n) }

    /// "överkäke, höger" — the person's own right and left.
    public static func place(_ fdi: Int) -> String {
        switch fdi / 10 {
        case 1: return "överkäke, höger"
        case 2: return "överkäke, vänster"
        case 3: return "underkäke, vänster"
        case 4: return "underkäke, höger"
        default: return ""
        }
    }
    /// The sort of tooth, by its place in the row.
    public static func sort(_ fdi: Int) -> String {
        switch fdi % 10 {
        case 1, 2: return "framtand"
        case 3: return "hörntand"
        case 4, 5: return "främre kindtand"
        case 8: return "visdomstand"
        default: return "kindtand"
        }
    }

    /// Everything done for a person (person "" = both), newest first.
    public static func works(_ data: AppData, person: String) -> [DentalWork] {
        data.of(data.dentalWorks, person).sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    public static func works(for fdi: Int, _ data: AppData, person: String) -> [DentalWork] { works(data, person: person).filter { $0.teeth.contains(fdi) } }
    /// Things done that name no tooth: cleanings, X-rays, gum measurements, a night guard.
    public static func wholeMouth(_ data: AppData, person: String) -> [DentalWork] { works(data, person: person).filter { $0.teeth.isEmpty } }
    public static func works(atVisit id: String, _ data: AppData) -> [DentalWork] {
        data.dentalWorks.filter { !$0.isRemoved && $0.visitID == id }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }

    public static func toothRecord(_ fdi: Int, _ data: AppData, person: String) -> Tooth? {
        data.teeth.first { !$0.isRemoved && $0.meta.personID == person && $0.fdi == fdi }
    }
    /// What the person said about the tooth wins. With nothing said, the newest thing done decides:
    /// an extraction → "utdragen", an implant → "implantat". Anything else → "" (it is there).
    public static func state(of fdi: Int, _ data: AppData, person: String) -> String {
        if let t = toothRecord(fdi, data, person: person), !t.state.isEmpty { return t.state }
        for w in works(for: fdi, data, person: person) {
            if w.kind == "utdragning" { return "utdragen" }
            if w.kind == "implantat" { return "implantat" }
        }
        return ""
    }
    /// All 32 teeth of ONE person, in chart order.
    public static func chart(_ data: AppData, person: String) -> [ToothInfo] {
        let mine = works(data, person: person)
        return all.map { n in ToothInfo(fdi: n, state: state(of: n, data, person: person), count: mine.filter { $0.teeth.contains(n) }.count) }
    }
    /// "28 tänder · 7 med historik" — teeth in the mouth, and teeth with something done.
    public static func chartLine(_ chart: [ToothInfo]) -> String {
        let there = chart.filter { !$0.isGone }.count, hist = chart.filter(\.hasHistory).count
        return "\(there) tänder · \(hist) med historik"
    }
    /// What VoiceOver says for a tooth: "Tand 36, underkäke, vänster, kindtand, 2 händelser".
    public static func spoken(_ t: ToothInfo) -> String {
        var parts = ["Tand \(t.fdi)", place(t.fdi), sort(t.fdi)]
        if !t.state.isEmpty { parts.append(ToothState.word(t.state).lowercased()) }
        parts.append(events(t.count))
        return parts.joined(separator: ", ")
    }
    public static func events(_ n: Int) -> String { n == 0 ? "inga händelser" : n == 1 ? "1 händelse" : "\(n) händelser" }

    // MARK: Lines

    /// "Tand 36", "Tänder 14, 15, 16", "Hela munnen".
    public static func teethText(_ teeth: [Int]) -> String {
        let t = teeth.filter(isTooth)
        if t.isEmpty { return "Hela munnen" }
        return t.count == 1 ? "Tand \(t[0])" : "Tänder " + t.map(String.init).joined(separator: ", ")
    }
    /// "36, 37 46" → [36, 37, 46]; anything that is not a tooth number is left out; no tooth twice.
    public static func parseTeeth(_ text: String) -> [Int] {
        var out: [Int] = []
        for piece in text.split(whereSeparator: { !$0.isNumber }) { if let n = Int(piece), isTooth(n), !out.contains(n) { out.append(n) } }
        return out
    }
    /// The grey line under a thing done: code, surfaces and the amounts — each figure beside its name, only what is filled in.
    public static func detailText(_ w: DentalWork) -> String {
        var parts: [String] = []
        if !w.code.isEmpty { parts.append("Åtgärd \(w.code)") }
        if !w.conditionCode.isEmpty { parts.append("Tillstånd \(w.conditionCode)") }
        if !w.surfaces.isEmpty { parts.append("Ytor " + w.surfaces.joined()) }
        if let p = w.price { parts.append("Pris " + Sv.kronor(p)) }
        if let r = w.referencePrice { parts.append("Referenspris " + Sv.kronor(r)) }
        if let s = w.support { parts.append("Ersättning " + Sv.kronor(s)) }
        if !w.pockets.isEmpty { parts.append("Fickor 4 mm eller mer: \(w.pockets)") }
        if !w.bleeding.isEmpty { parts.append("Blödning \(w.bleeding)") }
        return parts.joined(separator: " · ")
    }
    /// "Krona · keramik".
    public static func titleText(_ w: DentalWork) -> String {
        let word = DentalKind.of(w.kind).word
        return w.material.isEmpty ? word : word + " · " + w.material
    }

    // MARK: Visits (the same `TimelineEntry` rows as in Tidslinje — never moved, never changed here)

    public static func visits(_ data: AppData, person: String) -> [TimelineEntry] {
        data.of(data.timeline, person).filter { $0.kind == "tandlakare" }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    static func isComing(_ v: TimelineEntry, today: String) -> Bool { (v.status == "planerad" || v.status == "bokad") && v.day >= today }
    public static func coming(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        visits(data, person: person).filter { isComing($0, today: today) }.sorted { ($0.day, $0.id) < ($1.day, $1.id) }
    }
    public static func past(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        visits(data, person: person).filter { !isComing($0, today: today) }
    }
    /// What the person paid at the dentist's from a year back until today (the visits' own amounts).
    public static func paidLastYear(_ data: AppData, person: String, today: String = Day.today) -> Double {
        let from = Day.adding(today, years: -1) ?? today
        return visits(data, person: person).filter { $0.day > from && $0.day <= today }.compactMap(\.cost).reduce(0, +)
    }
    /// One line per year with a visit that cost something, newest year first: ("2026", 2, 2400).
    public static func costsByYear(_ data: AppData, person: String) -> [(year: String, visits: Int, sum: Double)] {
        var out: [String: (Int, Double)] = [:]
        for v in visits(data, person: person) where v.cost != nil && v.day.count >= 4 {
            let y = String(v.day.prefix(4)); let was = out[y] ?? (0, 0)
            out[y] = (was.0 + 1, was.1 + (v.cost ?? 0))
        }
        return out.map { (year: $0.key, visits: $0.value.0, sum: $0.value.1) }.sorted { $0.year > $1.year }
    }
    /// The band on the first screen: "17 besök · 9 åtgärder".
    public static func figure(_ data: AppData, person: String) -> String {
        let v = visits(data, person: person).count, w = works(data, person: person).count
        let visitsText = v == 1 ? "1 besök" : "\(v) besök"
        return w == 0 ? visitsText : visitsText + " · " + (w == 1 ? "1 åtgärd" : "\(w) åtgärder")
    }

    // MARK: The state dental support — approximate, from the facts file

    /// The age the person reaches during the year of `today` ("det år du fyller …").
    public static func ageThisYear(born: String, today: String = Day.today) -> Int? {
        guard born.count >= 4, today.count >= 4, let b = Int(born.prefix(4)), let y = Int(today.prefix(4)), y >= b else { return nil }
        return y - b
    }
    /// The yearly allowance for the person by the facts file; nil when the file names no amount for that age and year.
    public static func allowance(born: String, today: String = Day.today, facts: TandvardFacts = .shared) -> Double? {
        guard let age = ageThisYear(born: born, today: today), let year = Int(today.prefix(4)) else { return nil }
        // A rule for one year only wins over a general one.
        let fits = facts.allowance.bands.filter { age >= $0.fromAge && age <= $0.toAge && ($0.onlyYear == 0 || $0.onlyYear == year) }
        return (fits.first { $0.onlyYear == year } ?? fits.first)?.amount
    }
    public static func isFree(born: String, today: String = Day.today, facts: TandvardFacts = .shared) -> Bool {
        guard let age = ageThisYear(born: born, today: today) else { return false }
        return facts.allowance.freeThroughAge > 0 && age <= facts.allowance.freeThroughAge
    }
    public static func isSenior(born: String, today: String = Day.today, facts: TandvardFacts = .shared) -> Bool {
        guard let age = ageThisYear(born: born, today: today) else { return false }
        return facts.senior.fromAge > 0 && age >= facts.senior.fromAge
    }
    /// The facts were checked in an earlier year than today's: amounts may have changed since.
    public static func factsMayBeOld(today: String = Day.today, facts: TandvardFacts = .shared) -> Bool {
        guard let c = Int(facts.checked.prefix(4)), let y = Int(today.prefix(4)) else { return false }
        return y > c
    }
    /// The stretch the sums are counted over: the typed first day and twelve months on while today is inside it,
    /// otherwise the last twelve months up to today.
    public static func period(start: String, today: String = Day.today, months: Int = 12) -> (from: String, to: String, typed: Bool) {
        if Day.isExact(start), start <= today, let next = Day.adding(start, months: months), let last = Day.adding(next, days: -1), today <= last {
            return (start, last, true)
        }
        let from = Day.adding(Day.adding(today, months: -months) ?? today, days: 1) ?? today
        return (from, today, false)
    }
    /// What ONE person wrote off the receipts inside the period. Only added up — never turned into "what you get back".
    public static func sums(_ data: AppData, person: Person, today: String = Day.today, facts: TandvardFacts = .shared) -> DentalSums {
        let p = period(start: person.dentalPeriodStart, today: today, months: max(1, facts.highCost.periodMonths))
        let inside = works(data, person: person.id).filter { $0.day.count == 10 && $0.day >= p.from && $0.day <= p.to }
        return DentalSums(from: p.from, to: p.to, typedStart: p.typed, works: inside.count,
                          price: inside.compactMap(\.price).reduce(0, +), reference: inside.compactMap(\.referencePrice).reduce(0, +),
                          support: inside.compactMap(\.support).reduce(0, +), withReference: inside.filter { $0.referencePrice != nil }.count)
    }
    /// Where the sum of reference prices stands against the two limits — words only, no kronor worked out.
    public static func stepText(_ reference: Double, facts: TandvardFacts = .shared) -> String {
        let h = facts.highCost
        guard h.ownUpTo > 0 else { return "" }
        if reference <= h.ownUpTo { return "Under gränsen \(Sv.kronor(h.ownUpTo))." }
        if reference <= h.halfUpTo { return "Över \(Sv.kronor(h.ownUpTo)): av det som går över ersätts \(h.paidShareMid) procent." }
        return "Över \(Sv.kronor(h.halfUpTo)): av det som går över ersätts \(h.paidShareTop) procent."
    }
}

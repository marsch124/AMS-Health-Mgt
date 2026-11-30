import Foundation

// Blood values over the years: what a printed lab name means, and the plain rules for comparing one value
// with the one before. The app informs — it never judges a value. A value is "inside" or "outside" only
// against the LAB'S OWN printed range, and a trend is only ever shown against the person's own past.

// MARK: - The facts file (blod-facts.json)

public struct LabAnalysisInfo: Codable, Equatable {
    public var key: String
    public var name: String
    public var group: String
    /// The names as labs print them (with and without system prefix).
    public var variants: [String]
    /// Only needed when two analyses print the same name (B-Lymfocyter as "%" or as an absolute count).
    public var units: [String]
    enum CodingKeys: String, CodingKey { case key, name, group, variants, units }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        key = try c.get(.key, ""); name = try c.get(.name, ""); group = try c.get(.group, "Övrigt"); variants = try c.get(.variants, []); units = try c.get(.units, [])
    }
}

/// A "research" range: ONLY from a named guideline body, with class and level of evidence, a source and the day it was checked.
public struct ResearchRange: Codable, Equatable, Identifiable {
    public var key: String
    public var label: String
    public var low: Double?
    public var high: Double?
    public var unit: String
    public var body: String
    public var recommendationClass: String
    public var evidenceLevel: String
    public var source: String
    public var checked: String
    public var id: String { key + "|" + body + "|" + label }
}

struct LabFacts: Codable {
    var checked: String
    var source: String
    var groups: [String]
    var analyses: [LabAnalysisInfo]
    var research: [ResearchRange]
    enum CodingKeys: String, CodingKey { case checked, source, groups, analyses, research }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        checked = try c.get(.checked, ""); source = try c.get(.source, ""); groups = try c.get(.groups, []); analyses = try c.get(.analyses, []); research = try c.get(.research, [])
    }
}

// MARK: - Names

public enum LabNames {
    public static let noResearchText = "Ingen namngiven riktlinje är inlagd för det här värdet."
    public static let doctorTargetWord = "målvärde enligt din läkare"
    public static let otherGroup = "Övrigt"

    static let facts: LabFacts = {
        guard let url = Bundle.module.url(forResource: "blod-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let f = try? JSONDecoder().decode(LabFacts.self, from: data) else {
            return (try? JSONDecoder().decode(LabFacts.self, from: Data("{}".utf8)))!
        }
        return f
    }()

    public static var all: [LabAnalysisInfo] { facts.analyses }
    /// Group names in the order the screen shows them ("Övrigt" last).
    public static var groups: [String] { facts.groups.isEmpty ? [otherGroup] : facts.groups }
    public static var checkedDay: String { facts.checked }
    public static var factsSource: String { facts.source }

    private static let byKey: [String: LabAnalysisInfo] = Dictionary(facts.analyses.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
    private static let byName: [String: [LabAnalysisInfo]] = {
        var d: [String: [LabAnalysisInfo]] = [:]
        for a in facts.analyses { for v in Set(a.variants.map(normalise)) { d[v, default: []].append(a) } }
        return d
    }()

    /// Lower case, one kind of dash, no double spaces. The prefix stays: "fp-glukos" and "p-glukos" are different names.
    public static func normalise(_ printed: String) -> String {
        var t = printed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        for dash in ["–", "—", "‑", "−"] { t = t.replacingOccurrences(of: dash, with: "-") }
        t = t.replacingOccurrences(of: " - ", with: "-")
        while t.contains("  ") { t = t.replacingOccurrences(of: "  ", with: " ") }
        return t.replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    /// A unit made comparable ("mmol/L" = "mmol/l"). Used only to tell series apart — never to convert.
    public static func unitKey(_ unit: String) -> String {
        var t = unit.lowercased().replacingOccurrences(of: "μ", with: "µ").replacingOccurrences(of: "×", with: "x")
        for s in [" ", "\u{00A0}", "\u{202F}"] { t = t.replacingOccurrences(of: s, with: "") }
        t = t.replacingOccurrences(of: "⁹", with: "^9").replacingOccurrences(of: "¹²", with: "^12")
        if t.hasPrefix("x10") { t.removeFirst() }
        return t
    }

    /// The stable key for a printed name, "" when unknown (an unknown test is kept and shown under "Övrigt").
    public static func key(for printedName: String, unit: String) -> String {
        guard let found = byName[normalise(printedName)] else { return "" }
        if found.count == 1 { return found[0].key }
        // Two analyses print the same name: the unit decides; without a clear unit we say "unknown" rather than guess.
        let u = unitKey(unit)
        if u.isEmpty { return "" }
        let hits = found.filter { $0.units.map(unitKey).contains(u) }
        return hits.count == 1 ? hits[0].key : ""
    }
    public static func name(for key: String) -> String { byKey[key]?.name ?? "" }
    public static func group(for key: String) -> String { byKey[key]?.group ?? otherGroup }

    /// Research ranges that name a guideline body. None are shipped until one is opened and cited.
    public static func researchRanges(for key: String) -> [ResearchRange] { facts.research.filter { $0.key == key } }
    /// LDL, ApoB and non-HDL targets depend on a risk class a doctor sets: the app shows the doctor's target, not a research number.
    public static func needsDoctorTarget(_ key: String) -> Bool { ["ldl", "apob", "nonhdl"].contains(key) }
    /// Lp(a) is measured once in life, stays in the printed unit and is never a trend.
    public static func isSingleMeasure(_ key: String) -> Bool { key == "lpa" }
}

// MARK: - One value in its series

public extension LabValue {
    /// What groups the same test over the years: the key, or the normalised printed name when the key is unknown.
    var seriesKey: String { key.isEmpty ? "namn:" + LabNames.normalise(analysis) : key }
    var unitKey: String { LabNames.unitKey(unit) }
    /// A moment that sorts as text: "2026-10-06 07:45".
    var momentKey: String { sampleDay + " " + (sampleTime.isEmpty ? "00:00" : sampleTime) }
    /// A value printed with "<" or ">" (or no number at all) is never drawn as a point.
    var isPlottable: Bool { number != nil && comparator.isEmpty }
    var isOutside: Bool { position == .over || position == .under }
    /// "över referens" / "under referens" — the lab's own range only.
    var positionWord: String {
        switch position {
        case .over: return "över referens"
        case .under: return "under referens"
        case .within: return "inom labbets intervall"
        case .unknown: return "inget intervall angivet"
        }
    }
}

public enum LabTrend: String {
    case up, down, steady
    /// Lower case, as the screen shows it beside the arrow.
    public var word: String { self == .up ? "uppåt" : self == .down ? "nedåt" : "oförändrat" }
    public var mark: Mark { self == .up ? .trendUp : self == .down ? .trendDown : .trendSteady }
}

public struct LabSeries: Identifiable, Equatable {
    public var key: String
    public var unitKey: String
    /// The unit as printed on the newest value.
    public var unit: String
    /// Oldest first.
    public var values: [LabValue]
    public var id: String { key + "|" + unitKey }
    /// The real measurements that can be drawn as dots.
    public var dots: [LabValue] { values.filter(\.isPlottable) }
    /// Values printed as "<5" or ">90": listed, never drawn as a number.
    public var notDrawn: [LabValue] { values.filter { !$0.isPlottable } }
}

public enum LabAnalysis {
    /// All values of one test, split by unit: a different unit is a different series, never converted.
    /// `person` "" = every person; otherwise only that person's.
    public static func series(_ labs: [LabValue], key: String, person: String = "") -> [LabSeries] {
        let mine = labs.filter { !$0.isRemoved && $0.seriesKey == key && (person.isEmpty || $0.meta.personID == person) }
        var groups: [String: [LabValue]] = [:]
        for v in mine { groups[v.unitKey, default: []].append(v) }
        return groups.map { (u, vs) in
            let sorted = vs.sorted { ($0.momentKey, $0.id) < ($1.momentKey, $1.id) }
            return LabSeries(key: key, unitKey: u, unit: sorted.last?.unit ?? "", values: sorted)
        }.sorted { ($0.values.last?.momentKey ?? "") > ($1.values.last?.momentKey ?? "") }
    }

    /// The value before this one: same person, same test, same unit, an earlier moment.
    public static func previous(of v: LabValue, in labs: [LabValue]) -> LabValue? {
        labs.filter { !$0.isRemoved && $0.id != v.id && $0.meta.personID == v.meta.personID && $0.seriesKey == v.seriesKey
                      && $0.unitKey == v.unitKey && $0.momentKey < v.momentKey }
            .max { ($0.momentKey, $0.id) < ($1.momentKey, $1.id) }
    }

    private static func decimals(_ printed: String) -> Int {
        let t = printed.replacingOccurrences(of: ".", with: ",")
        guard let i = t.firstIndex(of: ",") else { return 0 }
        return t[t.index(after: i)...].filter(\.isNumber).count
    }

    /// uppåt / nedåt / oförändrat. Within about 2 % or one step of the last printed digit = oförändrat.
    /// Nil when it cannot be said: a "<" value, a value without a number, or no value before.
    public static func trend(_ v: LabValue, previous p: LabValue?) -> LabTrend? {
        guard let p, v.unitKey == p.unitKey else { return nil }
        if v.comparator != "" || p.comparator != "" {
            return v.comparator == p.comparator && v.printed == p.printed ? .steady : nil
        }
        guard let a = v.number, let b = p.number else { return nil }
        let step = pow(10, -Double(max(decimals(v.printed), decimals(p.printed))))
        let diff = a - b
        if abs(diff) <= step + 1e-9 || abs(diff) <= 0.02 * abs(b) + 1e-9 { return .steady }
        return diff > 0 ? .up : .down
    }

    /// "P-LDL-kolesterol 3,6 mmol/L den 2026-10-06 · 0,5 högre än 2025-03-12 · inom labbets intervall 2,0–5,3"
    public static func summary(_ v: LabValue, previous p: LabValue?) -> String {
        var parts = ["\(v.analysis) \(v.printed)\(v.unit.isEmpty ? "" : " " + v.unit) den \(v.sampleDay)"]
        if let p {
            if let t = trend(v, previous: p), let a = v.number, let b = p.number, v.comparator.isEmpty, p.comparator.isEmpty {
                let d = max(decimals(v.printed), decimals(p.printed))
                let delta = Sv.text(abs(a - b), decimals: d)
                parts.append(t == .steady ? "oförändrat sedan \(p.sampleDay)" : "\(delta) \(t == .up ? "högre" : "lägre") än \(p.sampleDay)")
            } else if v.comparator == p.comparator && v.printed == p.printed {
                parts.append("oförändrat sedan \(p.sampleDay)")
            } else {
                parts.append("kan inte jämföras med \(p.sampleDay) (värdet anges med < eller >)")
            }
        } else {
            parts.append("ingen tidigare mätning med samma enhet")
        }
        let range = v.rangePrinted.isEmpty ? "" : " " + v.rangePrinted
        switch v.position {
        case .within: parts.append("inom labbets intervall" + range)
        case .over: parts.append("över referens, labbets intervall" + range)
        case .under: parts.append("under referens, labbets intervall" + range)
        case .unknown: parts.append(v.rangePrinted.isEmpty ? "inget intervall angivet" : "labbets intervall" + range)
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Draws (all values from one blood draw)

    public struct Draw: Identifiable, Equatable {
        public var id: String
        public var personID: String
        public var day: String
        public var values: [LabValue]
        public var outside: Int { values.filter(\.isOutside).count }
        /// "Senaste provet 2026-10-06: 9 värden, 1 utanför labbets intervall"
        public var sentence: String {
            "Senaste provet \(day): \(values.count) värde\(values.count == 1 ? "" : "n"), \(outside) utanför labbets intervall"
        }
    }
    static func drawID(_ v: LabValue) -> String { v.meta.personID + "|" + (v.drawID.isEmpty ? "dag:" + v.sampleDay : v.drawID) }

    /// Every draw, newest first.
    public static func draws(_ labs: [LabValue]) -> [Draw] {
        var g: [String: [LabValue]] = [:]
        for v in labs where !v.isRemoved { g[drawID(v), default: []].append(v) }
        return g.map { (id, vs) in Draw(id: id, personID: vs[0].meta.personID, day: vs.map(\.sampleDay).max() ?? "", values: vs) }
            .sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    /// The newest draw of each person (one when a single person is shown).
    public static func latestDraws(_ labs: [LabValue]) -> [Draw] {
        var seen = Set<String>()
        return draws(labs).filter { seen.insert($0.personID).inserted }
    }

    /// Values grouped for the screen in the fixed group order; a test with no key goes under "Övrigt", never dropped.
    public static func grouped(_ values: [LabValue]) -> [(group: String, values: [LabValue])] {
        var by: [String: [LabValue]] = [:]
        for v in values { by[v.key.isEmpty ? LabNames.otherGroup : LabNames.group(for: v.key), default: []].append(v) }
        let order = LabNames.groups + (LabNames.groups.contains(LabNames.otherGroup) ? [] : [LabNames.otherGroup])
        return order.compactMap { g in
            guard let vs = by[g] else { return nil }
            return (g, vs.sorted { ($0.analysis, $0.sampleDay) < ($1.analysis, $1.sampleDay) })
        }
    }

    /// Fills in key and number from what was typed or read, exactly as printed.
    public static func filled(_ v: LabValue) -> LabValue {
        var r = v
        if r.key.isEmpty { r.key = LabNames.key(for: r.analysis, unit: r.unit) }
        let n = Sv.number(r.printed)
        r.number = n.value; r.comparator = n.comparator
        let rg = Sv.range(r.rangePrinted)
        r.rangeLow = rg.low; r.rangeHigh = rg.high
        return r
    }
}

// MARK: - Spoken Swedish (VoiceOver reads "3,6" as a date or a thousand otherwise)

public enum LabSpeech {
    private static let digits = ["noll", "ett", "två", "tre", "fyra", "fem", "sex", "sju", "åtta", "nio"]
    private static let speller: NumberFormatter = {
        let f = NumberFormatter(); f.locale = Locale(identifier: "sv_SE"); f.numberStyle = .spellOut; return f
    }()
    private static let pieces: [String: String] = [
        "mmol": "millimol", "µmol": "mikromol", "nmol": "nanomol", "pmol": "pikomol", "mol": "mol", "mg": "milligram", "g": "gram", "µg": "mikrogram",
        "ng": "nanogram", "pg": "pikogram", "kg": "kilogram", "l": "liter", "ml": "milliliter", "dl": "deciliter", "µkat": "mikrokatal", "mkat": "millikatal",
        "mie": "milliinternationella enheter", "ie": "internationella enheter", "e": "enheter", "u": "enheter", "%": "procent", "10^9": "tio upphöjt till nio",
        "µie": "mikroenheter", "m²": "kvadratmeter", "min": "minut", "m2": "kvadratmeter", "1,73": "ett komma sju tre",
    ]

    /// "3,6" → "tre komma sex" · "<5" → "mindre än fem" · "Negativ" → "Negativ".
    public static func number(_ printed: String) -> String {
        var t = printed.trimmingCharacters(in: .whitespaces)
        var lead = ""
        for (sign, words) in [("<", "mindre än "), (">", "större än "), ("≤", "högst "), ("≥", "minst ")] where t.hasPrefix(sign) { lead = words; t = String(t.dropFirst()).trimmingCharacters(in: .whitespaces) }
        let n = Sv.number(t)
        guard let value = n.value, t.allSatisfy({ $0.isNumber || ",.- ".contains($0) }) else { return printed }
        let neg = value < 0 ? "minus " : ""
        let clean = t.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ".", with: ",")
        let parts = clean.components(separatedBy: ",")
        let whole = Int(parts[0]).flatMap { speller.string(from: NSNumber(value: $0)) } ?? parts[0]
        let frac = parts.count > 1 ? " komma " + parts[1].compactMap { $0.wholeNumberValue.map { digits[$0] } }.joined(separator: " ") : ""
        return lead + neg + whole + frac
    }

    /// "mmol/L" → "millimol per liter". An unknown unit is read as printed.
    public static func unit(_ unit: String) -> String {
        let t = unit.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return "" }
        let words = t.components(separatedBy: "/").map { part -> String in
            let k = part.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: "×", with: "").replacingOccurrences(of: "⁹", with: "^9")
            return pieces[k] ?? part
        }
        return words.joined(separator: " per ")
    }

    public static func value(_ v: LabValue) -> String {
        [number(v.printed), unit(v.unit)].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// "P-LDL-kolesterol, tre komma sex millimol per liter, inom labbets intervall, ej bekräftad"
    public static func row(_ v: LabValue, trend: LabTrend? = nil) -> String {
        var p = [v.analysis, value(v)]
        if v.position != .unknown { p.append(v.positionWord) }
        p.append(v.meta.provenance.short.lowercased())
        if let trend { p.append(trend.word) }
        return p.joined(separator: ", ")
    }
}

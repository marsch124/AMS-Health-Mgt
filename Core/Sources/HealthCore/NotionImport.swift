import Foundation

// Brings the owner's old Notion health notes into the app. The Notion reader writes ONE file
// (`notion-export.json`, see Docs/NOTION-EXPORT-FORMAT.md); this file turns it into records. Pure rules, no screens,
// so every rule is tested. Nothing is guessed: what cannot be read stays empty and is listed under "att göra klart".

// MARK: - The export file, decoded tolerantly (any key may be missing, unknown keys are ignored)

extension KeyedDecodingContainer {
    func nstr(_ k: Key) -> String {
        if let s = try? decodeIfPresent(String.self, forKey: k) { return s }
        if let i = try? decodeIfPresent(Int.self, forKey: k) { return String(i) }
        if let d = try? decodeIfPresent(Double.self, forKey: k) { return String(d) }
        return ""
    }
    func nlist(_ k: Key) -> [String] {
        if let a = try? decodeIfPresent([String].self, forKey: k) { return a }
        if let s = try? decodeIfPresent(String.self, forKey: k), !s.isEmpty { return [s] }
        return []
    }
    func ndouble(_ k: Key) -> Double? {
        if let d = try? decodeIfPresent(Double.self, forKey: k) { return d }
        if let s = try? decodeIfPresent(String.self, forKey: k) { return Sv.number(s).value }
        return nil
    }
    func nbool(_ k: Key, _ fallback: Bool) -> Bool {
        if let b = try? decodeIfPresent(Bool.self, forKey: k) { return b }
        if let s = try? decodeIfPresent(String.self, forKey: k) { return ["true", "yes", "ja", "1"].contains(s.lowercased()) }
        return fallback
    }
    func nfiles(_ k: Key) -> [NotionFileRef] { (try? decodeIfPresent([NotionFileRef].self, forKey: k)) ?? [] }
}

public struct NotionFileRef: Decodable, Equatable {
    public var name: String, path: String, kind: String
    public var isReceipt: Bool { kind.lowercased() == "receipt" }
    public init(name: String = "", path: String = "", kind: String = "file") { self.name = name; self.path = path; self.kind = kind }
    enum CodingKeys: String, CodingKey { case name, path, kind }
    public init(from d: Decoder) throws {
        if let one = try? d.singleValueContainer().decode(String.self) { name = (one as NSString).lastPathComponent; path = one; kind = "file"; return }
        let c = try d.container(keyedBy: CodingKeys.self)
        path = c.nstr(.path); name = c.nstr(.name).isEmpty ? (path as NSString).lastPathComponent : c.nstr(.name)
        kind = c.nstr(.kind).isEmpty ? "file" : c.nstr(.kind)
    }
}

public struct NotionVisit: Decodable, Equatable {
    public var notionID = "", url = "", title = "", user = "", date = "", endDate = "", status = "", description = "", contact = "", body = ""
    public var types: [String] = [], conditionIDs: [String] = [], medicineIDs: [String] = []
    public var sek: Double?
    public var files: [NotionFileRef] = []
    public init() {}
    enum CodingKeys: String, CodingKey { case notionID, url, title, user, date, endDate, types, status, description, contact, sek, body, conditionIDs, medicineIDs, files }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        notionID = c.nstr(.notionID); url = c.nstr(.url); title = c.nstr(.title); user = c.nstr(.user); date = c.nstr(.date); endDate = c.nstr(.endDate)
        types = c.nlist(.types); status = c.nstr(.status); description = c.nstr(.description); contact = c.nstr(.contact); sek = c.ndouble(.sek)
        body = c.nstr(.body); conditionIDs = c.nlist(.conditionIDs); medicineIDs = c.nlist(.medicineIDs); files = c.nfiles(.files)
    }
}

public struct NotionCondition: Decodable, Equatable {
    public var notionID = "", url = "", name = "", user = "", start = "", end = "", status = "", description = "", consequences = "", body = ""
    public var types: [String] = []
    public var files: [NotionFileRef] = []
    public init() {}
    enum CodingKeys: String, CodingKey { case notionID, url, name, user, types, start, end, status, description, consequences, body, files }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        notionID = c.nstr(.notionID); url = c.nstr(.url); name = c.nstr(.name); user = c.nstr(.user); types = c.nlist(.types); start = c.nstr(.start)
        end = c.nstr(.end); status = c.nstr(.status); description = c.nstr(.description); consequences = c.nstr(.consequences); body = c.nstr(.body); files = c.nfiles(.files)
    }
}

public struct NotionMedicine: Decodable, Equatable {
    public var notionID = "", url = "", name = "", user = "", substance = "", tradeName = "", format = "", package = "", dosage = "", instructions = ""
    public var area = "", start = "", end = "", efficiency = "", body = ""
    public var inUse = false
    public var conditionIDs: [String] = [], visitIDs: [String] = []
    public var files: [NotionFileRef] = []
    public init() {}
    enum CodingKeys: String, CodingKey { case notionID, url, name, user, substance, tradeName, format, package, dosage, instructions, area, inUse, start, end, efficiency, body, conditionIDs, visitIDs, files }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        notionID = c.nstr(.notionID); url = c.nstr(.url); name = c.nstr(.name); user = c.nstr(.user); substance = c.nstr(.substance); tradeName = c.nstr(.tradeName)
        format = c.nstr(.format); package = c.nstr(.package); dosage = c.nstr(.dosage); instructions = c.nstr(.instructions); area = c.nstr(.area)
        inUse = c.nbool(.inUse, false); start = c.nstr(.start); end = c.nstr(.end); efficiency = c.nstr(.efficiency); body = c.nstr(.body)
        conditionIDs = c.nlist(.conditionIDs); visitIDs = c.nlist(.visitIDs); files = c.nfiles(.files)
    }
}

public struct NotionOwnCare: Decodable, Equatable {
    public var notionID = "", title = "", user = "", date = ""
    public var types: [String] = [], dosage: [String] = [], conditionIDs: [String] = []
    public init() {}
    enum CodingKeys: String, CodingKey { case notionID, title, user, date, types, dosage, conditionIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        notionID = c.nstr(.notionID); title = c.nstr(.title); user = c.nstr(.user); date = c.nstr(.date); types = c.nlist(.types); dosage = c.nlist(.dosage); conditionIDs = c.nlist(.conditionIDs)
    }
}

public struct NotionPage: Decodable, Equatable {
    public var notionID = "", url = "", title = "", path = "", user = "", body = ""
    public var files: [NotionFileRef] = []
    public init() {}
    enum CodingKeys: String, CodingKey { case notionID, url, title, path, user, body, files }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        notionID = c.nstr(.notionID); url = c.nstr(.url); title = c.nstr(.title); path = c.nstr(.path); user = c.nstr(.user); body = c.nstr(.body); files = c.nfiles(.files)
    }
}

public struct NotionExport: Decodable, Equatable {
    public var format = 1
    public var exportedAt = ""
    /// The short name Notion uses for each person → that person's name there ("P1" → "Erik").
    public var people: [String: String] = [:]
    /// Other short names that mean the same person ("P1B" → "P1").
    public var aliases: [String: String] = [:]
    public var visits: [NotionVisit] = []
    public var conditions: [NotionCondition] = []
    public var medicines: [NotionMedicine] = []
    public var ownCare: [NotionOwnCare] = []
    public var pages: [NotionPage] = []
    public init() {}
    enum CodingKeys: String, CodingKey { case format, exportedAt, people, aliases, visits, conditions, medicines, ownCare, pages }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = (try? c.decodeIfPresent(Int.self, forKey: .format)) ?? 1
        exportedAt = c.nstr(.exportedAt)
        people = (try? c.decodeIfPresent([String: String].self, forKey: .people)) ?? [:]
        aliases = (try? c.decodeIfPresent([String: String].self, forKey: .aliases)) ?? [:]
        visits = Self.items(c, .visits); conditions = Self.items(c, .conditions); medicines = Self.items(c, .medicines)
        ownCare = Self.items(c, .ownCare); pages = Self.items(c, .pages)
    }
    /// One broken entry never costs the others: each is decoded on its own.
    private static func items<T: Decodable>(_ c: KeyedDecodingContainer<CodingKeys>, _ k: CodingKeys) -> [T] {
        guard var list = try? c.nestedUnkeyedContainer(forKey: k) else { return [] }
        var out: [T] = []
        while !list.isAtEnd {
            if let one = try? list.decode(T.self) { out.append(one) } else { _ = try? list.decode(Skip.self) }
        }
        return out
    }
    private struct Skip: Decodable { init(from d: Decoder) throws {} }
    public static func decode(_ data: Data) throws -> NotionExport { try JSONDecoder().decode(NotionExport.self, from: data) }
}

// MARK: - What a plan says

public enum NotionKind: String, CaseIterable {
    case visit, dose, condition, medicine, ownCare, page
    /// The plural as the preview says it ("118 besök").
    public var plural: String {
        switch self {
        case .visit: return "besök"
        case .dose: return "vaccindoser"
        case .condition: return "hälsoärenden"
        case .medicine: return "läkemedel"
        case .ownCare: return "egenvård"
        case .page: return "anteckningar"
        }
    }
}

/// For one person and one kind: what the import does with the records Notion has.
public struct NotionCountRow: Equatable {
    public var personID: String
    public var kind: NotionKind
    public var new = 0, unchanged = 0, changed = 0
    /// "ändrade i appen, lämnade orörda" — the person edited it here after the import, so it is never overwritten.
    public var untouched = 0
    public var found: Int { new + unchanged + changed + untouched }
}

/// A thing that could not be read from Notion and waits for a person: "Vaccination Bältros — saknas: vaccin, dosnummer".
public struct NotionTodo: Equatable {
    public var recordID: String
    public var personID: String
    public var kind: NotionKind
    public var title: String
    public var missing: [String]
}

/// A file attached in Notion; the app copies it into the papers folder and links it to its record(s).
public struct NotionFileJob: Equatable {
    public enum OwnerKind: String { case visit, dose, condition, medicine }
    public struct Owner: Equatable { public var kind: OwnerKind; public var id: String }
    /// The records the paper is linked to (a vaccine visit links its dose too). Empty for a free page's file.
    public var owners: [Owner]
    /// Receipts are linked as receipts (visits only); everything else as papers.
    public var isReceipt: Bool
    public var personID: String
    public var day: String
    public var name: String
    /// Relative to the folder the JSON file is in.
    public var path: String
    /// "kvitto", "vaccination" or "annat".
    public var paperKind: String
    /// Same job → same paper id, so a second import finds the first one's paper.
    public var paperID: String
    public var title: String { ((name as NSString).deletingPathExtension) }
}

public struct NotionPlan {
    // The records to WRITE: new ones and ones changed in Notion. Unchanged and untouched ones are not here.
    public var visits: [TimelineEntry] = []
    public var doses: [VaccineDose] = []
    public var conditions: [Condition] = []
    public var medicines: [Medicine] = []
    public var ownCare: [OwnCare] = []
    /// Free pages as papers of kind "anteckning". `file` is empty: the app writes `pageTexts[paper.id]` as a .txt and fills it in.
    public var pagePapers: [Paper] = []
    public var pageTexts: [String: String] = [:]
    public var fileJobs: [NotionFileJob] = []
    public var counts: [NotionCountRow] = []
    public var todo: [NotionTodo] = []

    public var writeCount: Int { visits.count + doses.count + conditions.count + medicines.count + ownCare.count + pagePapers.count }
    public func row(_ person: String, _ kind: NotionKind) -> NotionCountRow? { counts.first { $0.personID == person && $0.kind == kind } }
    public func total(_ kind: NotionKind) -> NotionCountRow {
        var t = NotionCountRow(personID: "*", kind: kind)
        for r in counts where r.kind == kind { t.new += r.new; t.unchanged += r.unchanged; t.changed += r.changed; t.untouched += r.untouched }
        return t
    }
    public var totalNew: Int { counts.reduce(0) { $0 + $1.new } }
    public var totalChanged: Int { counts.reduce(0) { $0 + $1.changed } }
    public var totalUntouched: Int { counts.reduce(0) { $0 + $1.untouched } }
}

/// What a vaccine title and body say, read by plain rules. Anything not said stays empty / 0.
public struct NotionVaccineRead: Equatable {
    public var diseases: [String] = []
    public var product = ""
    public var doseNumber = 0
    public var seriesTotal = 0
    public var batch = ""
    public var booster = false
    public var doseLabel: String { booster ? "Påfyllnadsdos" : (doseNumber > 0 ? "Dos \(doseNumber)" : "") }
}

// MARK: - The rules

public enum NotionImport {
    public static let origin = "Notion"

    // MARK: ids

    public static func visitID(_ n: String) -> String { "notion_" + n }
    public static func doseID(_ n: String) -> String { "notion_dose_" + n }
    public static func conditionID(_ n: String) -> String { "notion_cond_" + n }
    public static func medicineID(_ n: String) -> String { "notion_med_" + n }
    public static func careID(_ n: String) -> String { "notion_care_" + n }
    public static func pageID(_ n: String) -> String { "notion_page_" + n }

    // MARK: words

    /// Notion option names carry emoji; the app does not.
    public static func stripEmoji(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.unicodeScalars {
            let p = u.properties
            if p.isEmojiPresentation || u.value == 0xFE0F || u.value == 0x200D || (p.isEmoji && u.value > 0x2000) { continue }
            out.append(u)
        }
        return String(out).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func norm(_ s: String) -> String {
        stripEmoji(s).lowercased().replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    static let visitKinds: [String: String] = [
        "kiropraktor - std": "kiropraktor", "dentist": "tandlakare", "läkarbesök - doctors appointment": "lakarbesok", "vaccine": "vaccination",
        "samtal coaching terapi": "samtal", "massage": "massage", "hälsokontroll": "halsokontroll", "blodprov": "blodprov", "fystest": "fystest",
        "ansiktsbehandling": "ansiktsbehandling", "kina-terapi": "kinaterapi", "web meeting": "webbmote",
    ]
    public static func visitKind(_ types: [String]) -> String {
        let all = types.map(norm)
        if all.contains("vaccine") { return "vaccination" }
        for t in all { if let k = visitKinds[t] { return k } }
        for t in all {
            if t.hasPrefix("kiropraktor") { return "kiropraktor" }
            if t.hasPrefix("läkarbesök") { return "lakarbesok" }
            if t.hasPrefix("samtal") { return "samtal" }
        }
        return "annat"
    }
    public static func visitStatus(_ notion: String) -> String? {
        switch norm(notion) {
        case "done": return "klar"
        case "scheduled": return "bokad"
        case "planned": return "planerad"
        case "in progress": return "pagar"
        default: return nil
        }
    }
    public static func medicineForm(_ f: String) -> String {
        let n = norm(f)
        if n == "pill" { return "tablett" }
        if n == "spray" { return "spray" }
        if n.contains("cream") || n.contains("salva") { return "salva" }
        if n == "liquid" { return "flytande" }
        if n == "eyedrop" || n == "eyedrops" { return "ögondroppar" }
        return stripEmoji(f)
    }
    /// A row's short name → the person in the app it was mapped to; anything unknown (empty = both) → shared.
    public static func person(_ user: String, _ map: [String: String], aliases: [String: String] = [:]) -> String {
        let u = user.trimmingCharacters(in: .whitespaces).uppercased()
        if let id = map.first(where: { $0.key.uppercased() == u })?.value { return id }
        if let other = aliases.first(where: { $0.key.uppercased() == u })?.value, let id = map.first(where: { $0.key.uppercased() == other.uppercased() })?.value { return id }
        return ""
    }
    /// "2022-06-30T10:00:00" → "2022-06-30"; "2019-06" and "2019" stay; anything unreadable → "".
    public static func day(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        let d = t.count > 10 ? String(t.prefix(10)) : t
        return Day.isValid(d) ? d : ""
    }
    static func join(_ parts: [String]) -> String { parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n\n") }

    // MARK: vaccine title and body

    /// (display name, what it protects against) — names as printed on the packages. Only products clear enough to name.
    static let products: [(name: String, diseases: [String])] = [
        ("FSME-Immun", ["tbe"]), ("Encepur", ["tbe"]), ("Comirnaty", ["covid19"]), ("Spikevax", ["covid19"]), ("Shingrix", ["baltros"]),
        ("Twinrix", ["hepatit-a", "hepatit-b"]), ("Havrix", ["hepatit-a"]), ("Engerix-B", ["hepatit-b"]), ("diTeBooster", ["difteri", "stelkramp"]),
        ("Boostrix", ["difteri", "stelkramp", "kikhosta"]), ("Dukoral", ["kolera"]), ("Stamaril", ["gula-febern"]), ("Priorix", ["mpr"]),
        ("Gardasil", ["hpv"]), ("Ixiaro", ["japansk-encefalit"]), ("Rabipur", ["rabies"]), ("Typhim Vi", ["tyfoid"]),
        ("Nimenrix", ["meningokocker"]), ("Menveo", ["meningokocker"]), ("Bexsero", ["meningokocker"]), ("Vaxigrip", ["influensa"]), ("Prevenar", ["pneumokocker"]),
    ]
    /// Words that say what is vaccinated against. `exact` = the word must end there ("tbe" but not "tbet"); others match as a start ("pneumokock").
    static let diseaseWords: [(key: String, words: [(String, Bool)])] = [
        ("tbe", [("tbe", true), ("fsme", true), ("fastingburen", false)]),
        ("covid19", [("covid", false), ("corona", false), ("sars-cov", false)]),
        ("baltros", [("baltros", false), ("herpes zoster", false)]),
        ("stelkramp", [("stelkramp", false), ("tetanus", false)]),
        ("difteri", [("difteri", false), ("diphtheria", false)]),
        ("kikhosta", [("kikhosta", false), ("pertussis", false)]),
        ("polio", [("polio", false)]),
        ("influensa", [("influensa", false), ("influenza", false), ("sasongsinfluens", false), ("flu", true)]),
        ("pneumokocker", [("pneumokock", false), ("pneumococ", false)]),
        ("hepatit-a", [("hepatit a", true), ("hepatit-a", true), ("hepatitis a", true)]),
        ("hepatit-b", [("hepatit b", true), ("hepatit-b", true), ("hepatitis b", true)]),
        ("gula-febern", [("gula febern", true), ("gulafeber", false), ("yellow fever", true)]),
        ("tyfoid", [("tyfoid", false), ("typhoid", false)]),
        ("mpr", [("mpr", true), ("massling", false), ("measles", false)]),
        ("hpv", [("hpv", true)]),
        ("kolera", [("kolera", false), ("cholera", false)]),
        ("rabies", [("rabies", false)]),
        ("japansk-encefalit", [("japansk encefalit", false), ("japanese enceph", false)]),
        ("meningokocker", [("meningokock", false), ("meningococ", false)]),
    ]

    static func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
    /// Where `word` first stands in `text` (both already folded), at the start of a word; `exact` also at its end.
    static func find(_ word: String, in text: String, exact: Bool) -> Int? {
        let pattern = "(?<![a-z0-9])" + NSRegularExpression.escapedPattern(for: word) + (exact ? "(?![a-z0-9])" : "")
        guard let re = try? NSRegularExpression(pattern: pattern), let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return m.range.location
    }
    static func diseases(in text: String) -> [String] {
        let f = fold(text)
        return diseaseWords.filter { d in d.words.contains { find($0.0, in: f, exact: $0.1) != nil } }.map { $0.key }
    }
    static func product(in text: String) -> (name: String, diseases: [String])? {
        let f = fold(text)
        var best: (Int, (name: String, diseases: [String]))?
        for p in products {
            if let at = find(fold(p.name), in: f, exact: false), best == nil || at < best!.0 { best = (at, p) }
        }
        return best?.1
    }
    static func firstMatch(_ pattern: String, in text: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options), let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: text).map { String(text[$0]) } ?? "" }
    }

    /// The rules, one by one:
    /// 1. Product: the first known product name in the title; if none there, the first in the description + body ("Pfizer - COMIRNATY …" → Comirnaty).
    /// 2. Disease: the keywords in the TITLE; if none, the product's diseases; if none, the body — but only when the body names exactly one.
    /// 3. Dose: "1 (3)" → dose 1 of 3 (1–2 digits, so a year never counts); "#03" → dose 3; "Dos 2 av 3" / "Dos 2"; "Andra dosen av tre" → 2 of 3; "påfyllnad"/"booster" → booster
    ///    (title first, then body). No number found → 0 (empty).
    /// 4. Batch: the word after "Batch", "Batchnr", "Batchnummer" or "Lot" (original case kept), body first lines then title.
    static let ordinals = ["forsta", "andra", "tredje", "fjarde", "femte", "sjatte"]
    static let counts = ["tva", "tre", "fyra", "fem", "sex"]
    public static func readVaccine(title: String, body: String) -> NotionVaccineRead {
        var r = NotionVaccineRead()
        let both = title + "\n" + body
        if let p = product(in: title) ?? product(in: body) { r.product = p.name }
        let known = products.first { $0.name == r.product }?.diseases ?? []
        let t = diseases(in: title)
        if !t.isEmpty { r.diseases = t }
        else if !known.isEmpty { r.diseases = known }
        else { let b = diseases(in: body); if b.count == 1 { r.diseases = b } }
        for text in [title, body] where r.doseNumber == 0 && !r.booster {
            if let m = firstMatch(#"(?<!\d)(\d{1,2})\s*\(\s*(\d{1,2})\s*\)"#, in: text), let n = Int(m[1]), let total = Int(m[2]), n > 0 { r.doseNumber = n; r.seriesTotal = total }
            else if let m = firstMatch(#"#\s*0*(\d{1,2})(?!\d)"#, in: text), let n = Int(m[1]), n > 0 { r.doseNumber = n }
            else if let m = firstMatch(#"\bdos(?:e)?\s*(\d{1,2})\s*(?:av|of|/)\s*(\d{1,2})"#, in: text), let n = Int(m[1]), let total = Int(m[2]), n > 0 { r.doseNumber = n; r.seriesTotal = total }
            else if let m = firstMatch(#"\bdos(?:e)?\s*(\d{1,2})(?!\d)"#, in: text), let n = Int(m[1]), n > 0 { r.doseNumber = n }
            else if let m = firstMatch(#"\b(forsta|andra|tredje|fjarde|femte|sjatte)\s+dosen\s+av\s+(tva|tre|fyra|fem|sex)\b"#, in: fold(text)),
                    let n = ordinals.firstIndex(of: m[1]), let total = counts.firstIndex(of: m[2]) { r.doseNumber = n + 1; r.seriesTotal = total + 2 }
            else if fold(text).contains("pafyllnad") || fold(text).contains("booster") { r.booster = true }
        }
        let batchRx = #"\b(?:batch(?:nummer|number|nr)?|lot)\b\s*(?:no\.?|nr\.?|#)?\s*[:=\-]?\s*([A-Za-z0-9][A-Za-z0-9\-/]{2,})"#
        if let m = firstMatch(batchRx, in: body) ?? firstMatch(batchRx, in: both) { r.batch = m[1] }
        return r
    }

    // MARK: fingerprints — what the import wrote, so a later import can tell "changed in Notion" from "changed in the app"

    static func fnv(_ parts: [String]) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for b in parts.joined(separator: "\u{1F}").utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return String(h, radix: 16)
    }
    static func money(_ d: Double?) -> String { d.map { String($0) } ?? "" }
    public static func fingerprint(_ v: TimelineEntry) -> String {
        fnv(["v", v.meta.personID, v.day, v.endDay, v.kind, v.title, v.text, v.contact, money(v.cost), v.status, v.conditionIDs.joined(separator: ",")])
    }
    public static func fingerprint(_ v: VaccineDose) -> String {
        fnv(["d", v.meta.personID, v.product, v.diseases.joined(separator: ","), v.day, v.doseLabel, String(v.doseNumber), String(v.seriesTotal), v.batch, v.place, String(v.given), v.note])
    }
    public static func fingerprint(_ v: Condition) -> String {
        fnv(["c", v.meta.personID, v.name, v.types.joined(separator: ","), v.startDay, v.endDay, v.status, v.text, v.consequences, String(v.statedByDoctor)])
    }
    public static func fingerprint(_ v: Medicine) -> String {
        fnv(["m", v.meta.personID, v.name, v.substance, v.tradeName, v.form, v.package, v.dosage, v.instructions, v.area, String(v.inUse), v.startDay, v.endDay, v.effect,
             v.conditionIDs.joined(separator: ","), v.visitIDs.joined(separator: ",")])
    }
    public static func fingerprint(_ v: OwnCare) -> String {
        fnv(["o", v.meta.personID, v.day, v.title, v.types.joined(separator: ","), v.dosage.joined(separator: ","), v.conditionIDs.joined(separator: ",")])
    }
    public static func fingerprint(_ v: Paper) -> String { fnv(["p", v.meta.personID, v.title, v.summary, v.searchText]) }

    enum Decision { case new, unchanged, changed, untouched }

    /// The meta of a record Notion changed: Notion's new fingerprint, but the app's own facts kept — when it was
    /// first made, where it came from (source), and a confirmation someone made in the app.
    static func keptMeta(_ planned: Meta, from existing: Meta) -> Meta {
        var m = planned
        m.createdAt = existing.createdAt
        if m.source == nil { m.source = existing.source }
        if existing.confirmedAt != nil { m.provenance = existing.provenance; m.confirmedAt = existing.confirmedAt }
        return m
    }

    /// new = not there yet · unchanged = there, as Notion has it · changed = Notion changed it since the import, the app did not ·
    /// untouched = anything else (edited in the app, removed in the app, not written by an import) — "when in doubt keep the app's version".
    static func decide<T: Record>(_ existing: T?, planned: String, current: (T) -> String) -> Decision {
        guard let e = existing else { return .new }
        guard e.meta.deletedAt == nil, e.meta.origin == origin, case let src = e.meta.importMark, src.hasPrefix("notion:") else { return .untouched }
        let baseline = String(src.dropFirst("notion:".count))
        if current(e) != baseline { return .untouched }
        return planned == baseline ? .unchanged : .changed
    }

    // MARK: the plan

    public static func plan(_ export: NotionExport, peopleMap: [String: String], existing: AppData = AppData(), today: String) -> NotionPlan {
        var plan = NotionPlan()
        var rows: [String: NotionCountRow] = [:]
        func tally(_ person: String, _ kind: NotionKind, _ d: Decision) {
            var r = rows[person + "|" + kind.rawValue] ?? NotionCountRow(personID: person, kind: kind)
            switch d { case .new: r.new += 1; case .unchanged: r.unchanged += 1; case .changed: r.changed += 1; case .untouched: r.untouched += 1 }
            rows[person + "|" + kind.rawValue] = r
        }
        func meta(_ person: String) -> Meta { Meta(personID: person, provenance: .typed, origin: origin, now: .distantPast, by: "") }
        func stamp<T: Record>(_ r: inout T, _ fp: String) { r.meta.importMark = "notion:" + fp }
        // "Changed in Notion" replaces only what the fingerprint covers; what only the app knows stays (M6).
        func keep<T: Record>(_ r: inout T, from e: T) { r.meta = keptMeta(r.meta, from: e.meta) }
        func byID<T: Record>(_ list: [T]) -> [String: T] { Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }) }
        let have = (visits: byID(existing.timeline), doses: byID(existing.doses), conds: byID(existing.conditions), meds: byID(existing.medicines),
                    care: byID(existing.ownCare), papers: byID(existing.papers))

        func jobs(_ files: [NotionFileRef], owners: [NotionFileJob.Owner], person: String, day: String, vaccine: Bool, ownerKey: String) {
            for f in files where !f.path.isEmpty {
                let receipt = f.isReceipt
                plan.fileJobs.append(NotionFileJob(owners: receipt ? owners.filter { $0.kind == .visit } : owners, isReceipt: receipt, personID: person, day: day,
                                                   name: f.name, path: f.path, paperKind: receipt ? "kvitto" : (vaccine ? "vaccination" : "annat"),
                                                   paperID: "notion_file_" + fnv([ownerKey, f.path])))
            }
        }

        for n in export.conditions where !n.notionID.isEmpty {
            let p = person(n.user, peopleMap, aliases: export.aliases)
            var c = Condition(id: conditionID(n.notionID), meta: meta(p), name: n.name, types: n.types.map(stripEmoji), startDay: day(n.start), endDay: day(n.end), status: n.status,
                              text: join([n.description, n.body]), consequences: n.consequences, statedByDoctor: false)
            let fp = fingerprint(c); stamp(&c, fp)
            let d = decide(have.conds[c.id], planned: fp, current: fingerprint)
            tally(p, .condition, d)
            if d == .new { plan.conditions.append(c) }
            if d == .changed, let e = have.conds[c.id] { keep(&c, from: e); c.paperIDs = e.paperIDs; c.icd10 = e.icd10; plan.conditions.append(c) }
            if d != .untouched { jobs(n.files, owners: [.init(kind: .condition, id: c.id)], person: p, day: c.startDay, vaccine: false, ownerKey: c.id) }
        }

        for n in export.medicines where !n.notionID.isEmpty {
            let p = person(n.user, peopleMap, aliases: export.aliases)
            var m = Medicine(id: medicineID(n.notionID), meta: meta(p), name: n.name, substance: n.substance, tradeName: n.tradeName, form: medicineForm(n.format), package: n.package,
                             dosage: n.dosage, instructions: join([n.instructions, n.body]), area: stripEmoji(n.area), inUse: n.inUse, startDay: day(n.start), endDay: day(n.end),
                             effect: n.efficiency, conditionIDs: n.conditionIDs.map(conditionID), visitIDs: n.visitIDs.map(visitID))
            let fp = fingerprint(m); stamp(&m, fp)
            let d = decide(have.meds[m.id], planned: fp, current: fingerprint)
            tally(p, .medicine, d)
            if d == .new { plan.medicines.append(m) }
            if d == .changed, let e = have.meds[m.id] { keep(&m, from: e); m.paperIDs = e.paperIDs; plan.medicines.append(m) }
            if d != .untouched { jobs(n.files, owners: [.init(kind: .medicine, id: m.id)], person: p, day: m.startDay, vaccine: false, ownerKey: m.id) }
        }

        for n in export.ownCare where !n.notionID.isEmpty {
            let p = person(n.user, peopleMap, aliases: export.aliases)
            var o = OwnCare(id: careID(n.notionID), meta: meta(p), day: day(n.date), title: n.title, types: n.types.map(stripEmoji), dosage: n.dosage, conditionIDs: n.conditionIDs.map(conditionID))
            let fp = fingerprint(o); stamp(&o, fp)
            let d = decide(have.care[o.id], planned: fp, current: fingerprint)
            tally(p, .ownCare, d)
            if d == .new { plan.ownCare.append(o) }
            if d == .changed, let e = have.care[o.id] { keep(&o, from: e); plan.ownCare.append(o) }
        }

        for n in export.visits where !n.notionID.isEmpty {
            let p = person(n.user, peopleMap, aliases: export.aliases)
            let dayText = day(n.date)
            let future = Day.isExact(dayText) && dayText > today
            var status = visitStatus(n.status) ?? (future ? "planerad" : "klar")
            if future && status != "bokad" { status = "planerad" }   // a day that has not come is a planned one (a booked one stays booked)
            let kind = visitKind(n.types)
            var v = TimelineEntry(id: visitID(n.notionID), meta: meta(p), day: dayText, endDay: day(n.endDate), kind: kind, title: n.title, text: join([n.description, n.body]),
                                  contact: n.contact, cost: n.sek, status: status, conditionIDs: n.conditionIDs.map(conditionID))
            let fp = fingerprint(v); stamp(&v, fp)
            let d = decide(have.visits[v.id], planned: fp, current: fingerprint)
            tally(p, .visit, d)
            if d == .new { plan.visits.append(v) }
            if d == .changed, let e = have.visits[v.id] { keep(&v, from: e); v.paperIDs = e.paperIDs; v.receiptIDs = e.receiptIDs; v.directoryID = e.directoryID; plan.visits.append(v) }
            if dayText.isEmpty && d == .new { plan.todo.append(NotionTodo(recordID: v.id, personID: p, kind: .visit, title: n.title, missing: ["datum"])) }

            var owners: [NotionFileJob.Owner] = [.init(kind: .visit, id: v.id)]
            if kind == "vaccination" {
                let read = readVaccine(title: n.title, body: join([n.description, n.body]))
                var dose = VaccineDose(id: doseID(n.notionID), meta: meta(p), product: read.product, diseases: read.diseases, day: dayText, doseLabel: read.doseLabel,
                                       doseNumber: read.doseNumber, seriesTotal: read.seriesTotal, batch: read.batch, place: n.contact, given: !future)
                let dfp = fingerprint(dose); stamp(&dose, dfp)
                let dd = decide(have.doses[dose.id], planned: dfp, current: fingerprint)
                tally(p, .dose, dd)
                if dd == .new { plan.doses.append(dose) }
                if dd == .changed, let e = have.doses[dose.id] { keep(&dose, from: e); dose.cost = e.cost; dose.paperIDs = e.paperIDs; dose.vaccinator = e.vaccinator; dose.country = e.country; plan.doses.append(dose) }
                if dd != .untouched {
                    owners.append(.init(kind: .dose, id: dose.id))
                    var missing: [String] = []
                    if read.product.isEmpty { missing.append("vaccin") }
                    if read.diseases.isEmpty { missing.append("sjukdom") }
                    if read.doseNumber == 0 && !read.booster { missing.append("dosnummer") }
                    if !future && read.batch.isEmpty { missing.append("batchnummer") }
                    if !missing.isEmpty { plan.todo.append(NotionTodo(recordID: dose.id, personID: p, kind: .dose, title: n.title, missing: missing)) }
                }
            }
            if d != .untouched { jobs(n.files, owners: owners, person: p, day: dayText, vaccine: kind == "vaccination", ownerKey: v.id) }
        }

        for n in export.pages where !n.notionID.isEmpty {
            let p = person(n.user, peopleMap, aliases: export.aliases)
            let text = join([n.title, n.body])
            var paper = Paper(id: pageID(n.notionID), meta: meta(p), title: n.title.isEmpty ? "Anteckning" : n.title, kind: "anteckning", day: "", file: "", originalName: (n.title.isEmpty ? "Anteckning" : n.title) + ".txt",
                              pages: 1, sha256: "", status: .filed, summary: n.path, searchText: n.body)
            let fp = fingerprint(paper); stamp(&paper, fp)
            let d = decide(have.papers[paper.id], planned: fp, current: fingerprint)
            tally(p, .page, d)
            if d == .new { plan.pagePapers.append(paper); plan.pageTexts[paper.id] = text }
            if d == .changed, let e = have.papers[paper.id] { keep(&paper, from: e); paper.file = e.file; plan.pagePapers.append(paper); plan.pageTexts[paper.id] = text }
            if d != .untouched { jobs(n.files, owners: [], person: p, day: "", vaccine: false, ownerKey: paper.id) }
        }

        let order = Dictionary(uniqueKeysWithValues: NotionKind.allCases.enumerated().map { ($1, $0) })
        plan.counts = rows.values.sorted { ($0.personID, order[$0.kind] ?? 0) < ($1.personID, order[$1.kind] ?? 0) }
        return plan
    }
}

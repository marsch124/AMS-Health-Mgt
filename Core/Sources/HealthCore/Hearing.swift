import Foundation

// Hörsel (1.4): hearing tests from the clinic (audiogram per ear), a simple tone check on the iPhone (marked "not a diagnosis"),
// hearing aids with their care and service dates, tinnitus and other ear problems, and noise protection / loud days.
// The owner's answers, 2 Dec 2026. Tone: plain and calm — figures only, no score, no red, no "you should".
// Stored: the four lists below (data format 12). Nothing is read from a device except the tone check, which is saved as a test with source "egen".

// MARK: - Records (data format 12)

/// The six frequencies shown on every audiogram, in Hz. An ear's thresholds are six numbers in dB HL in this order; `HearingTest.missing` = not measured.
public enum HearingFrequencies {
    public static let hz = [250, 500, 1000, 2000, 4000, 8000]
    public static let label = ["250", "500", "1 000", "2 000", "4 000", "8 000"]
}

/// One hearing test: thresholds per ear, optional speech result, where it was taken. A clinic test (source "klinik") or the app's own tone check ("egen").
public struct HearingTest: Record {
    public static let kindName = "Hörseltest"
    public static let missing = -999
    public var id: String
    public var meta: Meta
    public var day: String
    /// "klinik" (measured by an audiologist, typed or read off the paper) or "egen" (the app's tone check — a rough screening).
    public var source: String
    public var place: String
    /// dB HL at 250, 500, 1000, 2000, 4000, 8000 Hz; `missing` where not measured. Always six numbers.
    public var left: [Int]
    public var right: [Int]
    /// Speech understanding in quiet, per ear, in percent (0–100), or -1 = not measured.
    public var speechLeft: Int
    public var speechRight: Int
    public var paperID: String
    public var note: String
    public init(id: String = newID("hearing"), meta: Meta = Meta(), day: String = "", source: String = "klinik", place: String = "",
                left: [Int] = Array(repeating: HearingTest.missing, count: 6), right: [Int] = Array(repeating: HearingTest.missing, count: 6),
                speechLeft: Int = -1, speechRight: Int = -1, paperID: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.source = source; self.place = place
        self.left = HearingTest.six(left); self.right = HearingTest.six(right)
        self.speechLeft = speechLeft; self.speechRight = speechRight; self.paperID = paperID; self.note = note
    }
    static func six(_ v: [Int]) -> [Int] { (v + Array(repeating: missing, count: 6)).prefix(6).map { $0 } }
    enum CodingKeys: String, CodingKey { case id, meta, day, source, place, left, right, speechLeft, speechRight, paperID, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); source = try c.get(.source, "klinik")
        place = try c.get(.place, ""); left = HearingTest.six(try c.get(.left, [])); right = HearingTest.six(try c.get(.right, []))
        speechLeft = try c.get(.speechLeft, -1); speechRight = try c.get(.speechRight, -1); paperID = try c.get(.paperID, ""); note = try c.get(.note, "")
    }
    public var isOwn: Bool { source == "egen" }
}

/// A hearing aid (or a cochlear implant, ear protection made to measure …) with its dates. Care events are lines on the aid.
public struct HearingCare: Codable, Equatable {
    public var day: String
    /// A `HearingCareKind` key.
    public var kind: String
    public var note: String
    public init(day: String = "", kind: String = "annat", note: String = "") { self.day = day; self.kind = kind; self.note = note }
    enum CodingKeys: String, CodingKey { case day, kind, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        day = try c.get(.day, ""); kind = try c.get(.kind, "annat"); note = try c.get(.note, "")
    }
}

public struct HearingAid: Record {
    public static let kindName = "Hörapparat"
    public var id: String
    public var meta: Meta
    public var name: String
    /// "vanster", "hoger", "bada".
    public var side: String
    public var boughtDay: String
    /// The last day of the warranty, or "".
    public var warrantyTo: String
    /// The day the aid went out of use, or "" = in use.
    public var toDay: String
    public var care: [HearingCare]
    public var caseID: String
    public var note: String
    public init(id: String = newID("hearaid"), meta: Meta = Meta(), name: String = "", side: String = "bada", boughtDay: String = "", warrantyTo: String = "",
                toDay: String = "", care: [HearingCare] = [], caseID: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.name = name; self.side = side; self.boughtDay = boughtDay; self.warrantyTo = warrantyTo
        self.toDay = toDay; self.care = care; self.caseID = caseID; self.note = note
    }
    public var isOn: Bool { toDay.isEmpty }
    enum CodingKeys: String, CodingKey { case id, meta, name, side, boughtDay, warrantyTo, toDay, care, caseID, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); side = try c.get(.side, "bada")
        boughtDay = try c.get(.boughtDay, ""); warrantyTo = try c.get(.warrantyTo, ""); toDay = try c.get(.toDay, ""); care = try c.get(.care, [])
        caseID = try c.get(.caseID, ""); note = try c.get(.note, "")
    }
}

/// A dated note about tinnitus or another ear problem, with what was tried.
public struct EarProblem: Record {
    public static let kindName = "Öronbesvär"
    public var id: String
    public var meta: Meta
    public var day: String
    /// An `EarProblemKind` key.
    public var kind: String
    /// "vanster", "hoger", "bada".
    public var side: String
    /// 0–10, or -1 = not said.
    public var strength: Int
    /// What was tried (free text) and whether it helped: "", "ja", "lite", "nej".
    public var tried: String
    public var helped: String
    public var note: String
    public init(id: String = newID("ear"), meta: Meta = Meta(), day: String = "", kind: String = "tinnitus", side: String = "bada", strength: Int = -1,
                tried: String = "", helped: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.kind = kind; self.side = side; self.strength = strength
        self.tried = tried; self.helped = helped; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, kind, side, strength, tried, helped, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); kind = try c.get(.kind, "annat")
        side = try c.get(.side, "bada"); strength = try c.get(.strength, -1); tried = try c.get(.tried, ""); helped = try c.get(.helped, ""); note = try c.get(.note, "")
    }
}

/// A loud day or a noise exposure, and whether protection was worn.
public struct NoiseNote: Record {
    public static let kindName = "Buller"
    public var id: String
    public var meta: Meta
    public var day: String
    public var what: String
    /// Hours of exposure, 0 = not said.
    public var hours: Double
    /// "", "ja" (worn), "nej" (not worn).
    public var protected: String
    public var note: String
    public init(id: String = newID("noise"), meta: Meta = Meta(), day: String = "", what: String = "", hours: Double = 0, protected: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.what = what; self.hours = hours; self.protected = protected; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, what, hours, protected, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); what = try c.get(.what, "")
        hours = try c.get(.hours, 0); protected = try c.get(.protected, ""); note = try c.get(.note, "")
    }
}

// MARK: - Words

public struct HearingSide { public static let all: [(key: String, word: String)] = [("bada", "Båda öronen"), ("vanster", "Vänster öra"), ("hoger", "Höger öra")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Båda öronen" } }
public struct EarProblemKind: Equatable { public let key: String, word: String
    public static let all = [EarProblemKind(key: "tinnitus", word: "Tinnitus (ringning, susning)"), EarProblemKind(key: "vax", word: "Öronvax"),
        EarProblemKind(key: "infektion", word: "Öroninflammation"), EarProblemKind(key: "yrsel", word: "Yrsel"), EarProblemKind(key: "tryck", word: "Tryck eller täppt öra"),
        EarProblemKind(key: "smarta", word: "Öronvärk"), EarProblemKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" } }
public struct HearingCareKind: Equatable { public let key: String, word: String
    public static let all = [HearingCareKind(key: "batteri", word: "Nytt batteri"), HearingCareKind(key: "filter", word: "Nytt filter eller slang"),
        HearingCareKind(key: "service", word: "Service"), HearingCareKind(key: "justering", word: "Justering hos audionom"), HearingCareKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" } }

// MARK: - Rules

public enum HearingRules {
    /// The usual names of the loss, by the average of 500, 1000, 2000 and 4000 Hz (WHO-style steps). Plain words, not a diagnosis.
    public static func earWord(_ v: [Int]) -> String? {
        guard let avg = average(v) else { return nil }
        switch avg {
        case ..<20: return "normal hörsel"
        case ..<35: return "lätt nedsättning"
        case ..<50: return "måttlig nedsättning"
        case ..<65: return "måttlig till grav nedsättning"
        case ..<80: return "grav nedsättning"
        default: return "mycket grav nedsättning"
        }
    }
    /// Average of 500, 1000, 2000 and 4000 Hz in whole dB; nil when fewer than three of the four were measured.
    public static func average(_ v: [Int]) -> Double? {
        let six = HearingTest.six(v)
        let used = [1, 2, 3, 4].map { six[$0] }.filter { $0 != HearingTest.missing }
        guard used.count >= 3 else { return nil }
        return (Double(used.reduce(0, +)) / Double(used.count)).rounded()
    }
    public static func averageLine(_ v: [Int]) -> String {
        guard let a = average(v), let w = earWord(v) else { return "Ej tillräckligt mätt" }
        return "\(Sv.text(a, decimals: 0)) dB — \(w)"
    }
    public static func valueLine(_ v: [Int]) -> String {
        zip(HearingFrequencies.label, HearingTest.six(v)).compactMap { $1 == HearingTest.missing ? nil : "\($0) Hz: \($1) dB" }.joined(separator: " · ")
    }
    public static func speechLine(_ t: HearingTest) -> String {
        var p: [String] = []
        if t.speechLeft >= 0 { p.append("vänster \(t.speechLeft) %") }
        if t.speechRight >= 0 { p.append("höger \(t.speechRight) %") }
        return p.isEmpty ? "" : "Taluppfattning i tystnad: " + p.joined(separator: ", ")
    }
    public static func tests(_ d: AppData, person: String, own: Bool? = nil) -> [HearingTest] {
        d.hearingTests.filter { !$0.isRemoved && $0.meta.personID == person && (own == nil || $0.isOwn == own!) }.sorted { $0.day > $1.day }
    }
    public static func aids(_ d: AppData, person: String, on: Bool? = nil) -> [HearingAid] {
        d.hearingAids.filter { !$0.isRemoved && $0.meta.personID == person && (on == nil || $0.isOn == on!) }.sorted { $0.boughtDay > $1.boughtDay }
    }
    public static func problems(_ d: AppData, person: String) -> [EarProblem] {
        d.earProblems.filter { !$0.isRemoved && $0.meta.personID == person }.sorted { $0.day > $1.day }
    }
    public static func noise(_ d: AppData, person: String) -> [NoiseNote] {
        d.noiseNotes.filter { !$0.isRemoved && $0.meta.personID == person }.sorted { $0.day > $1.day }
    }

    /// Change between two clinic tests, per ear: "Vänster öra: 3 dB sämre än 2024-05-10 (snitt 28 → 31 dB)". Only when both have an average.
    public static func change(newer: HearingTest, older: HearingTest) -> [String] {
        func one(_ name: String, _ n: [Int], _ o: [Int]) -> String? {
            guard let a = average(n), let b = average(o) else { return nil }
            let diff = Int(a - b)
            let how = diff == 0 ? "lika som" : (diff > 0 ? "\(diff) dB sämre än" : "\(-diff) dB bättre än")
            return "\(name): \(how) \(older.day) (snitt \(Sv.text(b, decimals: 0)) → \(Sv.text(a, decimals: 0)) dB)"
        }
        return [one("Vänster öra", newer.left, older.left), one("Höger öra", newer.right, older.right)].compactMap { $0 }
    }
    /// The change since the first clinic test, or [] when there are fewer than two.
    public static func sinceFirst(_ d: AppData, person: String) -> [String] {
        let c = tests(d, person: person, own: false)
        guard c.count >= 2, let first = c.last else { return [] }
        return change(newer: c[0], older: first)
    }

    /// A date-based line for an aid: "Köpt 2024-03-01 · garanti till 2027-03-01 · senast serviceat 2025-09-10".
    public static func aidLine(_ a: HearingAid) -> String {
        var p = [a.name.isEmpty ? "Hörapparat" : a.name, HearingSide.word(a.side)]
        if !a.boughtDay.isEmpty { p.append("köpt \(a.boughtDay)") }
        if !a.warrantyTo.isEmpty { p.append("garanti till \(a.warrantyTo)") }
        if let s = lastService(a) { p.append("senast serviceat \(s)") }
        if !a.toDay.isEmpty { p.append("ur bruk \(a.toDay)") }
        return p.joined(separator: " · ")
    }
    public static func lastService(_ a: HearingAid) -> String? {
        a.care.filter { $0.kind == "service" || $0.kind == "justering" }.map(\.day).max()
    }
    /// A note, never an alarm: "Garantin går ut om 41 dagar", "Garantin gick ut 2026-01-02", or nil.
    public static func warrantyNote(_ a: HearingAid, today: String) -> String? {
        guard a.isOn, !a.warrantyTo.isEmpty else { return nil }
        guard let n = Day.days(from: today, to: a.warrantyTo) else { return nil }
        if n < 0 { return "Garantin gick ut \(a.warrantyTo)" }
        if n == 0 { return "Garantin går ut i dag" }
        return n <= 90 ? "Garantin går ut om \(n) dagar" : nil
    }
    public static func careLine(_ c: HearingCare) -> String { [c.day, HearingCareKind.word(c.kind), c.note].filter { !$0.isEmpty }.joined(separator: " · ") }
    public static func problemLine(_ p: EarProblem) -> String {
        var s = "\(p.day) \(EarProblemKind.word(p.kind)), \(HearingSide.word(p.side).lowercased())"
        if p.strength >= 0 { s += ", \(p.strength) av 10" }
        if !p.tried.isEmpty { s += " — provat: \(p.tried)" + (p.helped.isEmpty ? "" : " (\(SleepHelped.word(p.helped).lowercased()))") }
        return p.note.isEmpty ? s : s + ": " + p.note
    }
    public static func noiseLine(_ n: NoiseNote) -> String {
        var s = "\(n.day) \(n.what.isEmpty ? "Hög ljudnivå" : n.what)"
        if n.hours > 0 { s += ", \(Sv.text(n.hours, decimals: n.hours == n.hours.rounded() ? 0 : 1)) tim" }
        if n.protected == "ja" { s += ", med hörselskydd" } else if n.protected == "nej" { s += ", utan hörselskydd" }
        return n.note.isEmpty ? s : s + ": " + n.note
    }
    /// Loud days in the last `days` days, and how many of them without protection (a count, never a judgement).
    public static func noiseSummary(_ d: AppData, person: String, today: String, days: Int = 90) -> String {
        let from = Day.adding(today, days: -(days - 1)) ?? today
        let ns = noise(d, person: person).filter { $0.day >= from && $0.day <= today }
        guard !ns.isEmpty else { return "" }
        let bare = ns.filter { $0.protected == "nej" }.count
        return "\(ns.count) höga dagar de senaste \(days) dagarna" + (bare > 0 ? ", \(bare) utan hörselskydd" : "")
    }

    /// The page figure on the band: "Senaste hörseltest 2025-05-10" or "".
    public static func figure(_ d: AppData, person: String) -> String {
        guard let t = tests(d, person: person, own: false).first else { return "" }
        return "Senaste hörseltest \(t.day)"
    }
    public static let ownCheckNote = "Egen tonkoll är en grov siffra med dina egna hörlurar. Den är inte ett hörseltest och ger ingen diagnos — gå till en audionom för ett riktigt test."
    public static let footer = "Siffrorna kommer från hörselprov du själv skrivit in. Appen ger inget betyg och inga råd."

    public static func doctorPage(_ d: AppData, person: String, today: String) -> HearingDoctorPage {
        let clinic = tests(d, person: person, own: false)
        func rows(_ t: HearingTest) -> [String] {
            [ "Vänster: " + (valueLine(t.left).isEmpty ? "ej mätt" : valueLine(t.left)), "Höger: " + (valueLine(t.right).isEmpty ? "ej mätt" : valueLine(t.right)) ]
                + (speechLine(t).isEmpty ? [] : [speechLine(t)])
        }
        return HearingDoctorPage(
            latest: clinic.first.map { "\($0.day)\($0.place.isEmpty ? "" : " · " + $0.place)" } ?? "",
            latestRows: clinic.first.map(rows) ?? [],
            first: clinic.count >= 2 ? "\(clinic.last!.day)" : "",
            firstRows: clinic.count >= 2 ? rows(clinic.last!) : [],
            changes: sinceFirst(d, person: person),
            aids: aids(d, person: person).map { aidLine($0) },
            problems: problems(d, person: person).prefix(12).map(problemLine),
            noise: noiseSummary(d, person: person, today: today))
    }
}

public struct HearingDoctorPage: Equatable {
    public var latest: String, first: String, noise: String
    public var latestRows: [String], firstRows: [String], changes: [String], aids: [String], problems: [String]
    public init(latest: String, latestRows: [String], first: String, firstRows: [String], changes: [String], aids: [String], problems: [String], noise: String) {
        self.latest = latest; self.latestRows = latestRows; self.first = first; self.firstRows = firstRows; self.changes = changes
        self.aids = aids; self.problems = problems; self.noise = noise
    }
    public var isEmpty: Bool { latest.isEmpty && aids.isEmpty && problems.isEmpty && noise.isEmpty }
}

// MARK: - The tone check (rough screening on the device; the sound itself is made by the app layer)

public enum ToneCheck {
    /// The levels the app plays, loudest first, on its own scale (dB). The person taps "Jag hör den" at each frequency while the tone gets quieter;
    /// the last level still heard is the result. Never heard at the loudest = `notHeard` (shown as "över 50").
    public static let levels = [50, 40, 30, 20, 10, 0]
    public static let notHeard = 55
    /// One result per frequency (the quietest level heard, or nil = not heard at all) → six thresholds.
    public static func thresholds(quietestHeard: [Int?]) -> [Int] {
        HearingTest.six(quietestHeard.map { $0 ?? notHeard })
    }
    public static func test(person: String, day: String, left: [Int], right: [Int]) -> HearingTest {
        HearingTest(meta: Meta(personID: person), day: day, source: "egen", place: "Egen tonkoll i appen", left: left, right: right, note: HearingRules.ownCheckNote)
    }
}

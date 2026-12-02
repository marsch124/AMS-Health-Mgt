import Foundation

// Sömn (1.3): Garmin's nights on one page (hours, stages, HRV, resting pulse, body battery, stress, night breathing),
// a goal bar, a list of sleep problems with what was tried, a section for snoring / breathing pauses / aids / sleep studies,
// the sleep medicines already in Läkemedel, and one page for the doctor. The owner's answers, 2 Dec 2026.
// Tone: plain and calm — figures only, no score, no red, no "you should". Nothing stored for the nights themselves:
// they are read from Garmin when the page opens (`SleepNight`), so only the three lists below are data format 11.

// MARK: - Records (data format 11)

/// One thing tried against a sleep problem (a medicine from Läkemedel, a habit, a device …).
public struct SleepAttempt: Codable, Equatable {
    public var what: String
    /// A `Medicine` id when it was one of the person's medicines, else "".
    public var medicineID: String
    public var day: String
    /// "", "ja", "lite", "nej".
    public var helped: String
    public init(what: String = "", medicineID: String = "", day: String = "", helped: String = "") {
        self.what = what; self.medicineID = medicineID; self.day = day; self.helped = helped
    }
    enum CodingKeys: String, CodingKey { case what, medicineID, day, helped }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        what = try c.get(.what, ""); medicineID = try c.get(.medicineID, ""); day = try c.get(.day, ""); helped = try c.get(.helped, "")
    }
}

/// A sleep problem the person has (trouble falling asleep, waking at night …), with what was tried.
public struct SleepProblem: Record {
    public static let kindName = "Sömnproblem"
    public var id: String
    public var meta: Meta
    /// A `SleepProblemKind` key.
    public var kind: String
    public var fromDay: String
    /// "" = still there.
    public var toDay: String
    public var tried: [SleepAttempt]
    public var note: String
    public init(id: String = newID("sleepp"), meta: Meta = Meta(), kind: String = "somna", fromDay: String = "", toDay: String = "",
                tried: [SleepAttempt] = [], note: String = "") {
        self.id = id; self.meta = meta; self.kind = kind; self.fromDay = fromDay; self.toDay = toDay; self.tried = tried; self.note = note
    }
    public var isOn: Bool { toDay.isEmpty }
    enum CodingKeys: String, CodingKey { case id, meta, kind, fromDay, toDay, tried, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); kind = try c.get(.kind, "annat")
        fromDay = try c.get(.fromDay, ""); toDay = try c.get(.toDay, ""); tried = try c.get(.tried, []); note = try c.get(.note, "")
    }
}

/// A dated note about snoring, breathing pauses or the like — felt by the person or noticed by someone else.
public struct SnoreNote: Record {
    public static let kindName = "Snarkning"
    public var id: String
    public var meta: Meta
    public var day: String
    /// A `SnoreKind` key.
    public var kind: String
    /// "jag" or "annan" (someone else noticed, e.g. the partner).
    public var who: String
    /// "", "lite", "mycket".
    public var loud: String
    public var note: String
    public init(id: String = newID("snore"), meta: Meta = Meta(), day: String = "", kind: String = "snarkning", who: String = "jag", loud: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.kind = kind; self.who = who; self.loud = loud; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, kind, who, loud, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); kind = try c.get(.kind, "snarkning")
        who = try c.get(.who, "jag"); loud = try c.get(.loud, ""); note = try c.get(.note, "")
    }
}

/// An aid for breathing or sleep (CPAP, mouthguard …) or a sleep study, with the day it started and whether it helped.
public struct SleepAid: Record {
    public static let kindName = "Sömnhjälpmedel"
    public var id: String
    public var meta: Meta
    /// A `SleepAidKind` key.
    public var kind: String
    public var name: String
    public var fromDay: String
    public var toDay: String
    /// "", "ja", "lite", "nej".
    public var helped: String
    /// A health case (`Condition` id) or "".
    public var caseID: String
    public var note: String
    public init(id: String = newID("sleepa"), meta: Meta = Meta(), kind: String = "annat", name: String = "", fromDay: String = "", toDay: String = "",
                helped: String = "", caseID: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.kind = kind; self.name = name; self.fromDay = fromDay; self.toDay = toDay
        self.helped = helped; self.caseID = caseID; self.note = note
    }
    public var isOn: Bool { toDay.isEmpty }
    enum CodingKeys: String, CodingKey { case id, meta, kind, name, fromDay, toDay, helped, caseID, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); kind = try c.get(.kind, "annat"); name = try c.get(.name, "")
        fromDay = try c.get(.fromDay, ""); toDay = try c.get(.toDay, ""); helped = try c.get(.helped, ""); caseID = try c.get(.caseID, ""); note = try c.get(.note, "")
    }
}

// MARK: - Words

public struct SleepProblemKind: Equatable { public let key: String, word: String
    public static let all = [SleepProblemKind(key: "somna", word: "Svårt att somna"), SleepProblemKind(key: "natten", word: "Vaknar på natten"),
        SleepProblemKind(key: "tidigt", word: "Vaknar för tidigt"), SleepProblemKind(key: "orolig", word: "Orolig sömn"),
        SleepProblemKind(key: "trott", word: "Trött trots sömn"), SleepProblemKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" }
}
public struct SnoreKind: Equatable { public let key: String, word: String
    public static let all = [SnoreKind(key: "snarkning", word: "Snarkning"), SnoreKind(key: "uppehall", word: "Andningsuppehåll"),
        SnoreKind(key: "kvavning", word: "Vaknar kvävd eller andfådd"), SnoreKind(key: "muntorr", word: "Torr i munnen på morgonen"), SnoreKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" }
}
public struct SleepAidKind: Equatable { public let key: String, word: String, symbol: String
    public static let all = [SleepAidKind(key: "cpap", word: "CPAP", symbol: "lungs.fill"), SleepAidKind(key: "bettskena", word: "Bettskena", symbol: "mouth.fill"),
        SleepAidKind(key: "nasplaster", word: "Nässtrips eller nässpray", symbol: "nose.fill"), SleepAidKind(key: "sidolage", word: "Sova på sidan", symbol: "bed.double.fill"),
        SleepAidKind(key: "utredning", word: "Sömnutredning", symbol: "stethoscope"), SleepAidKind(key: "annat", word: "Annat", symbol: "ellipsis.circle.fill")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" }
}
public enum SleepHelped {
    public static let all: [(key: String, word: String)] = [("", "Inte sagt"), ("ja", "Hjälpte"), ("lite", "Hjälpte lite"), ("nej", "Hjälpte inte")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "" }
}

// MARK: - A night from Garmin (read when the page opens, never stored)

public struct SleepNight: Equatable {
    /// The day the person woke.
    public var day: String
    public var minutes: Int
    public var deep: Int?, light: Int?, rem: Int?, awake: Int?
    /// "23:10" / "06:40" local, or "".
    public var bed: String, wake: String
    /// Overnight HRV (ms), resting pulse (slag/min).
    public var hrv: Double?, resting: Double?
    /// Body battery gained over the night, and the morning value.
    public var batteryGain: Int?, batteryMorning: Int?
    /// Average stress that day (0–100).
    public var stress: Int?
    /// Night breathing: average and lowest oxygen (%), breaths per minute.
    public var spo2: Double?, spo2Low: Double?, breaths: Double?
    public init(day: String, minutes: Int, deep: Int? = nil, light: Int? = nil, rem: Int? = nil, awake: Int? = nil, bed: String = "", wake: String = "",
                hrv: Double? = nil, resting: Double? = nil, batteryGain: Int? = nil, batteryMorning: Int? = nil, stress: Int? = nil,
                spo2: Double? = nil, spo2Low: Double? = nil, breaths: Double? = nil) {
        self.day = day; self.minutes = minutes; self.deep = deep; self.light = light; self.rem = rem; self.awake = awake; self.bed = bed; self.wake = wake
        self.hrv = hrv; self.resting = resting; self.batteryGain = batteryGain; self.batteryMorning = batteryMorning; self.stress = stress
        self.spo2 = spo2; self.spo2Low = spo2Low; self.breaths = breaths
    }
}

// MARK: - Rules

public struct SleepDoctorPage: Equatable {
    public var nights: Int
    public var summary: [String]
    public var problems: [String]
    public var snoring: [String]
    public var aids: [String]
    public var medicines: [String]
}

public enum SleepRules {
    public static let defaultGoalMinutes = 420

    /// "6 tim 20 min", "7 tim", "45 min".
    public static func duration(_ minutes: Int) -> String {
        let m = max(0, minutes), h = m / 60, r = m % 60
        if h == 0 { return "\(r) min" }
        return r == 0 ? "\(h) tim" : "\(h) tim \(r) min"
    }
    public static func goalMinutes(_ d: AppData, person: String) -> Int {
        let g = d.person(person)?.sleepGoalMinutes ?? 0
        return g >= 120 && g <= 840 ? g : defaultGoalMinutes
    }
    /// 1.5.3 — the quiet line on Idag: "Sömn: 3 av senaste 7 nätterna under 7 h". Only from nights already loaded, only with at least 3 such
    /// nights (counted from TODAY back 7 days), nil when the newest held night is more than a day old, nil otherwise. No score, no colour, no "bör".
    public static func idagLine(_ all: [SleepNight], goal: Int, today: String) -> String? {
        guard goal > 0, let from = Day.adding(today, days: -6), let yesterday = Day.adding(today, days: -1) else { return nil }
        // 1.5.4: held nights are never refreshed on Idag. Nothing newer than yesterday = the count is stale = show nothing.
        guard let newest = all.map(\.day).max(), newest >= yesterday else { return nil }
        let week = Dictionary(grouping: nights(all, from: from, to: today), by: \.day).compactMap { $0.value.max { $0.minutes < $1.minutes } }
        let under = week.filter { $0.minutes < goal }.count
        guard under >= 3 else { return nil }
        let hours = Double(goal) / 60
        return "Sömn: \(under) av senaste 7 nätterna under \(Sv.text(hours, decimals: goal % 60 == 0 ? 0 : 1)) h"
    }
    /// The goal bar: how far the night got toward the goal, 0…1 (a night over the goal is a full bar, never "more is better").
    public static func goalFraction(_ night: SleepNight, goal: Int) -> Double { goal <= 0 ? 0 : min(1, Double(night.minutes) / Double(goal)) }
    /// "6 tim 20 min av 7 tim" — the words next to the bar.
    public static func goalLine(_ night: SleepNight, goal: Int) -> String { "\(duration(night.minutes)) av \(duration(goal))" }

    /// A night's stages as one plain line: "Djup 1 tim 20 min · Lätt 3 tim · REM 1 tim 40 min · Vaken 20 min" ("" when Garmin gave none).
    public static func stagesLine(_ n: SleepNight) -> String {
        var parts: [String] = []
        if let v = n.deep { parts.append("Djup \(duration(v))") }
        if let v = n.light { parts.append("Lätt \(duration(v))") }
        if let v = n.rem { parts.append("REM \(duration(v))") }
        if let v = n.awake { parts.append("Vaken \(duration(v))") }
        return parts.joined(separator: " · ")
    }
    public static func breathingLine(_ n: SleepNight) -> String {
        var parts: [String] = []
        if let v = n.spo2 { parts.append("syresättning \(Sv.text(v, decimals: 0)) %") }
        if let v = n.spo2Low { parts.append("lägst \(Sv.text(v, decimals: 0)) %") }
        if let v = n.breaths { parts.append("\(Sv.text(v, decimals: 0)) andetag/min") }
        return parts.joined(separator: " · ")
    }

    private static func avg(_ v: [Double]) -> Double? { v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }
    private static func weekday(_ day: String) -> String {
        guard let d = Day.date(day) else { return day }
        let names = ["söndag", "måndag", "tisdag", "onsdag", "torsdag", "fredag", "lördag"]
        return names[Calendar(identifier: .gregorian).component(.weekday, from: d) - 1]
    }
    /// Nights with a day in `from…to`, oldest first, nights without sleep left out.
    public static func nights(_ all: [SleepNight], from: String, to: String) -> [SleepNight] {
        all.filter { $0.day >= from && $0.day <= to && $0.minutes > 0 }.sorted { $0.day < $1.day }
    }
    /// Plain figures for a period: average hours, shortest and longest, bed and wake time, stages, HRV, pulse, body battery, breathing.
    public static func summary(_ ns: [SleepNight]) -> [String] {
        guard !ns.isEmpty else { return [] }
        var out: [String] = []
        let mins = ns.map(\.minutes), a = Int((avg(mins.map(Double.init)) ?? 0).rounded())
        out.append("Sömn i snitt \(duration(a)) (kortast \(duration(mins.min() ?? 0)), längst \(duration(mins.max() ?? 0)))")
        func avgMin(_ k: KeyPath<SleepNight, Int?>) -> Int? { avg(ns.compactMap { $0[keyPath: k] }.map(Double.init)).map { Int($0.rounded()) } }
        let st = SleepNight(day: "", minutes: 0, deep: avgMin(\.deep), light: avgMin(\.light), rem: avgMin(\.rem), awake: avgMin(\.awake))
        if !stagesLine(st).isEmpty { out.append("Stadier i snitt: " + stagesLine(st)) }
        if let h = avg(ns.compactMap(\.hrv)) { out.append("HRV på natten i snitt \(Sv.text(h, decimals: 0)) ms") }
        if let r = avg(ns.compactMap(\.resting)) { out.append("Vilopuls i snitt \(Sv.text(r, decimals: 0)) slag/min") }
        if let b = avg(ns.compactMap { $0.batteryGain.map(Double.init) }) { out.append("Body battery laddas i snitt \(Sv.text(b, decimals: 0)) under natten") }
        if let s = avg(ns.compactMap { $0.stress.map(Double.init) }) { out.append("Stress i snitt \(Sv.text(s, decimals: 0)) av 100") }
        let low = ns.compactMap(\.spo2Low).min()
        let ox = avg(ns.compactMap(\.spo2))
        if ox != nil || low != nil {
            out.append("Nattlig syresättning" + (ox.map { " i snitt \(Sv.text($0, decimals: 0)) %" } ?? "") + (low.map { ", lägst \(Sv.text($0, decimals: 0)) %" } ?? ""))
        }
        return out
    }
    /// The Sunday-evening note: last 7 days, plain. Nil when fewer than 3 nights were recorded.
    public static func weekNote(_ all: [SleepNight], today: String) -> String? {
        let from = Day.adding(today, days: -6) ?? today
        let ns = nights(all, from: from, to: today)
        guard ns.count >= 3 else { return nil }
        let a = Int((avg(ns.map { Double($0.minutes) }) ?? 0).rounded())
        let best = ns.max { $0.minutes < $1.minutes }!, short = ns.min { $0.minutes < $1.minutes }!
        return "Veckan: i snitt \(duration(a)). Längst \(weekday(best.day)) (\(duration(best.minutes))), kortast \(weekday(short.day)) (\(duration(short.minutes)))."
    }

    public static func problems(_ d: AppData, person: String, on: Bool? = nil) -> [SleepProblem] {
        d.sleepProblems.filter { !$0.isRemoved && $0.meta.personID == person && (on == nil || $0.isOn == on!) }.sorted { $0.fromDay > $1.fromDay }
    }
    public static func snores(_ d: AppData, person: String) -> [SnoreNote] {
        d.snoreNotes.filter { !$0.isRemoved && $0.meta.personID == person }.sorted { $0.day > $1.day }
    }
    public static func aids(_ d: AppData, person: String, on: Bool? = nil) -> [SleepAid] {
        d.sleepAids.filter { !$0.isRemoved && $0.meta.personID == person && (on == nil || $0.isOn == on!) }.sorted { $0.fromDay > $1.fromDay }
    }
    /// Words (lower case) in a medicine's name, substance, trade name or reason that make it a sleep medicine in the list.
    public static let medicineWords = ["melatonin", "circadin", "zopiklon", "imovane", "zolpidem", "stilnoct", "propavan", "theralen", "mirtazapin", "atarax", "hydroxizin",
                                       "sömn", "insomni", "sover", "sovmedicin", "lavendel", "valeriana", "magnesium"]
    /// The person's own medicines that are about sleep, in use first — shown on the page, and picked when "what was tried" is written.
    public static func sleepMedicines(_ d: AppData, person: String) -> [Medicine] {
        d.medicines.filter { m in
            guard !m.isRemoved, m.meta.personID == person else { return false }
            let hay = [m.name, m.substance, m.tradeName, m.reason].joined(separator: " ").lowercased()
            return medicineWords.contains { hay.contains($0) }
        }.sorted { ($0.inUse ? 0 : 1, $0.name) < ($1.inUse ? 0 : 1, $1.name) }
    }
    /// Evening meals from the Kost diary (19:00 or later) in the last `days` days, for the line "Kvällsmat de senaste dagarna".
    public static func eveningMeals(_ d: AppData, person: String, today: String, days: Int = 7) -> [MealNote] {
        KostRules.recent(d, person: person, today: today, days: days).filter { !$0.time.isEmpty && $0.time >= "19:00" }
    }
    public static func attemptLine(_ a: SleepAttempt) -> String {
        [a.what, a.day, SleepHelped.word(a.helped)].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    public static func problemLine(_ p: SleepProblem) -> String {
        let when = p.isOn ? "sedan \(p.fromDay)" : "\(p.fromDay) till \(p.toDay)"
        return "\(SleepProblemKind.word(p.kind)) — \(when)"
    }
    public static func snoreLine(_ n: SnoreNote) -> String {
        var s = "\(n.day) \(SnoreKind.word(n.kind))" + (n.who == "annan" ? " (märkt av någon annan)" : "")
        if n.loud == "mycket" { s += ", högt" } else if n.loud == "lite" { s += ", svagt" }
        return n.note.isEmpty ? s : s + ": " + n.note
    }
    public static func aidLine(_ a: SleepAid) -> String {
        let name = a.name.isEmpty ? SleepAidKind.word(a.kind) : "\(SleepAidKind.word(a.kind)) \(a.name)"
        let when = a.toDay.isEmpty ? "sedan \(a.fromDay)" : "\(a.fromDay) till \(a.toDay)"
        let h = SleepHelped.word(a.helped)
        return name + " — " + when + (h.isEmpty || a.helped.isEmpty ? "" : ", " + h.lowercased()) + (a.note.isEmpty ? "" : ": " + a.note)
    }

    /// The page figure on the band: "Sömn i snitt 6 tim 40 min senaste 7 nätterna" or "".
    public static func figure(_ all: [SleepNight], today: String) -> String {
        let ns = nights(all, from: Day.adding(today, days: -6) ?? today, to: today)
        guard !ns.isEmpty else { return "" }
        return "Sömn i snitt \(duration(Int((avg(ns.map { Double($0.minutes) }) ?? 0).rounded()))) senaste 7 nätterna"
    }
    public static let footer = "Siffrorna kommer från din Garmin. Appen ger inget betyg och inga sömnråd."

    public static func doctorPage(_ d: AppData, person: String, nights all: [SleepNight], today: String, morning: [MorningNight] = []) -> SleepDoctorPage {
        let ns = nights(all, from: Day.adding(today, days: -29) ?? today, to: today)
        let probs = problems(d, person: person).map { p in
            ([problemLine(p) + (p.note.isEmpty ? "" : ": " + p.note)] + p.tried.map { "   Provat: " + attemptLine($0) }).joined(separator: "\n")
        }
        return SleepDoctorPage(
            nights: ns.count, summary: summary(ns) + [MorningNights.doctorLine(morning, today: today)].filter { !$0.isEmpty }, problems: probs,
            snoring: snores(d, person: person).prefix(12).map(snoreLine),
            aids: aids(d, person: person).map(aidLine),
            medicines: sleepMedicines(d, person: person).filter(\.inUse).map { [$0.name, $0.dosage].filter { !$0.isEmpty }.joined(separator: " · ") })
    }
}

// MARK: - The Morning app

/// Magic Morning Routine is the owner's own app. Sömn opens it, and since 1.5.2 also reads the nights it writes (`MorningNights`, read only, its own list).
public enum MorningAppLink {
    public static let url = "amsmorning://open"
    public static let word = "Öppna Morgonrutinen"
    public static let note = "Morgonrutinen är din egen app för väckning, kvällsrutin och drömmar. Här öppnas den; nätterna den skriver visas ovanför, och inget kopieras in i Hälsa."
}

import Foundation

// Kroppsvård (0.7): chiropractic, massage, physiotherapy and naprapathy in one part. The body is cut into named
// zones (front and back); each zone's colour is the latest pain the person wrote for it, 0–10. Treatments are the
// same `TimelineEntry` rows as in Tidslinje. The app shows what was written — it never advises and never judges.

// MARK: - Zones

/// A rectangle in the body figure's own space: 100 wide, 220 tall, the figure seen from the front.
public struct ZoneRect: Equatable {
    public let x: Double, y: Double, w: Double, h: Double
    public init(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { self.x = x; self.y = y; self.w = w; self.h = h }
    /// The same rectangle on the other side of the figure's middle line.
    public var mirrored: ZoneRect { ZoneRect(100 - x - w, y, w, h) }
    public var midX: Double { x + w / 2 }
}

/// One named place of the body. A paired place exists twice ("axel-h" = right shoulder, "axel-v" = left).
/// The front view shows the person facing you (their right side on your left); the back view shows their back
/// (their right side on your right) — the way a therapist sees them.
public struct BodyZone: Equatable, Identifiable {
    public let key: String, word: String
    /// "h" (höger), "v" (vänster) or "" for a zone in the middle.
    public let side: String
    public let front: ZoneRect?, back: ZoneRect?
    public var id: String { key }
    /// "Axel, höger".
    public var fullWord: String { side == "h" ? word + ", höger" : side == "v" ? word + ", vänster" : word }

    /// base key, word, paired, front rect, back rect — each rect drawn for the zone on the viewer's LEFT.
    private static let table: [(String, String, Bool, ZoneRect?, ZoneRect?)] = [
        ("huvud", "Huvud", false, ZoneRect(38, 0, 24, 26), ZoneRect(38, 0, 24, 26)),
        ("nacke", "Nacke", false, ZoneRect(43, 26, 14, 9), ZoneRect(43, 26, 14, 9)),
        ("brost", "Bröst", false, ZoneRect(26, 35, 48, 27), nil),
        ("mage", "Mage", false, ZoneRect(28, 62, 44, 28), nil),
        ("ljumske", "Höft och ljumske", true, ZoneRect(28, 90, 22, 16), nil),
        ("skuldra", "Skuldra", true, nil, ZoneRect(26, 35, 24, 17)),
        ("brostrygg", "Bröstrygg", false, nil, ZoneRect(28, 52, 44, 22)),
        ("landrygg", "Ländrygg", false, nil, ZoneRect(28, 74, 44, 18)),
        ("sate", "Säte och bäcken", true, nil, ZoneRect(28, 92, 22, 18)),
        ("axel", "Axel", true, ZoneRect(12, 36, 13, 14), ZoneRect(12, 36, 13, 14)),
        ("overarm", "Överarm", true, ZoneRect(11, 50, 12, 22), ZoneRect(11, 50, 12, 22)),
        ("armbage", "Armbåge", true, ZoneRect(10, 72, 12, 10), ZoneRect(10, 72, 12, 10)),
        ("underarm", "Underarm och hand", true, ZoneRect(8, 82, 12, 32), ZoneRect(8, 82, 12, 32)),
        ("lar", "Lår", true, ZoneRect(30, 106, 19, 44), ZoneRect(30, 110, 19, 40)),
        ("kna", "Knä", true, ZoneRect(31, 150, 17, 16), ZoneRect(31, 150, 17, 16)),
        ("underben", "Underben och vad", true, ZoneRect(32, 166, 15, 36), ZoneRect(32, 166, 15, 36)),
        ("fot", "Fot", true, ZoneRect(31, 202, 18, 16), ZoneRect(31, 202, 18, 16)),
    ]

    public static let all: [BodyZone] = table.flatMap { base, word, paired, f, b -> [BodyZone] in
        guard paired else { return [BodyZone(key: base, word: word, side: "", front: f, back: b)] }
        // Their right: on the viewer's left from the front, on the viewer's right from the back.
        return [BodyZone(key: base + "-h", word: word, side: "h", front: f, back: b?.mirrored),
                BodyZone(key: base + "-v", word: word, side: "v", front: f?.mirrored, back: b)]
    }
    public static func of(_ key: String) -> BodyZone? { all.first { $0.key == key } }
    /// "Ländrygg" — an unknown key (a newer version wrote it) reads as itself.
    public static func word(_ key: String) -> String { of(key)?.fullWord ?? key }
    public static func words(_ keys: [String]) -> String { keys.map(word).joined(separator: ", ") }
}

/// How the next day felt after a treatment.
public struct NextDay: Equatable, Identifiable {
    public let key: String, word: String, symbol: String
    public var id: String { key }
    public static let all: [NextDay] = [
        NextDay(key: "battre", word: "Bättre", symbol: "arrow.up.circle"),
        NextDay(key: "samma", word: "Som innan", symbol: "equal.circle"),
        NextDay(key: "samre", word: "Sämre", symbol: "arrow.down.circle"),
    ]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "" }
}

/// How a zone is coloured on the map.
public enum ZoneShade: Equatable {
    /// Nothing written for it.
    case none
    /// Written for, but the latest pain is 0 or older than a year: a light neutral tint ("Har historik").
    case history
    /// Latest pain within the year: 1–3, 4–6, 7–10.
    case low, mid, high
}

/// One pain figure on the line of a zone.
public struct PainPoint: Equatable, Identifiable {
    public enum Source: String, Equatable { case note, before, after }
    public let day: String, pain: Int, source: Source
    /// The pain note's or the visit's id.
    public let recordID: String
    public var id: String { recordID + "-" + source.rawValue }
    /// "före behandling", "efter behandling", "" for a pain note.
    public var sourceWord: String { source == .before ? "före behandling" : source == .after ? "efter behandling" : "" }
}

// MARK: - Rules

public enum KroppsvardRules {
    public static let treatmentKinds = ["kiropraktor", "massage", "fysioterapi", "naprapat"]
    public static let identifierPrefix = "ex-"
    public static let reminderText = LakemedelRules.reminderText

    // Treatments: the same visit rows as in Tidslinje.
    public static func treatments(_ data: AppData, person: String) -> [TimelineEntry] {
        data.of(data.timeline, person).filter { treatmentKinds.contains($0.kind) }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    static func isComing(_ v: TimelineEntry, today: String) -> Bool { (v.status == "planerad" || v.status == "bokad") && v.day >= today }
    public static func coming(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        treatments(data, person: person).filter { isComing($0, today: today) }.sorted { ($0.day, $0.id) < ($1.day, $1.id) }
    }
    public static func past(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        treatments(data, person: person).filter { !isComing($0, today: today) }
    }
    public static func treatments(zone: String, _ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        past(data, person: person, today: today).filter { $0.bodyZones.contains(zone) }
    }
    public static func painNotes(_ data: AppData, person: String) -> [PainNote] {
        data.of(data.painNotes, person).sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }

    /// Every pain figure written for a zone, oldest first: pain notes, and a treatment's before and after (before first).
    public static func points(zone: String, _ data: AppData, person: String, today: String = Day.today) -> [PainPoint] {
        var out = painNotes(data, person: person).filter { $0.zone == zone && $0.day <= today }
            .map { PainPoint(day: $0.day, pain: $0.pain, source: .note, recordID: $0.id) }
        for v in treatments(zone: zone, data, person: person, today: today) where v.day <= today {
            if let b = v.painBefore { out.append(PainPoint(day: v.day, pain: b, source: .before, recordID: v.id)) }
            if let a = v.painAfter { out.append(PainPoint(day: v.day, pain: a, source: .after, recordID: v.id)) }
        }
        let order: [PainPoint.Source: Int] = [.before: 0, .note: 1, .after: 2]
        return out.sorted { ($0.day, order[$0.source]!, $0.recordID) < ($1.day, order[$1.source]!, $1.recordID) }
    }
    public static func latest(zone: String, _ data: AppData, person: String, today: String = Day.today) -> PainPoint? {
        points(zone: zone, data, person: person, today: today).last
    }
    public static func shade(zone: String, _ data: AppData, person: String, today: String = Day.today) -> ZoneShade {
        let hasTreatment = !treatments(zone: zone, data, person: person, today: today).isEmpty
        guard let p = latest(zone: zone, data, person: person, today: today) else { return hasTreatment ? .history : .none }
        let yearAgo = Day.adding(today, years: -1) ?? today
        if p.pain == 0 || p.day <= yearAgo { return .history }
        return p.pain <= 3 ? .low : p.pain <= 6 ? .mid : .high
    }
    /// All zones with something written, for the map.
    public static func map(_ data: AppData, person: String, today: String = Day.today) -> [String: ZoneShade] {
        var out: [String: ZoneShade] = [:]
        for z in BodyZone.all { let s = shade(zone: z.key, data, person: person, today: today); if s != .none { out[z.key] = s } }
        return out
    }
    /// The grey line beside a picked zone: "12 behandlingar · senast 7 av 10 (2026-11-24)".
    public static func zoneLine(zone: String, _ data: AppData, person: String, today: String = Day.today) -> String {
        let n = treatments(zone: zone, data, person: person, today: today).count
        var parts = [n == 0 ? "inga behandlingar" : n == 1 ? "1 behandling" : "\(n) behandlingar"]
        if let p = latest(zone: zone, data, person: person, today: today) { parts.append("senast \(p.pain) av 10 (\(p.day))") }
        return parts.joined(separator: " · ")
    }
    /// The line under the map: "3 zoner med smärta senaste året" or "Inget inskrivet än".
    public static func mapLine(_ map: [String: ZoneShade]) -> String {
        let n = map.values.filter { $0 == .low || $0 == .mid || $0 == .high }.count
        if map.isEmpty { return "Inget inskrivet än" }
        return n == 0 ? "Ingen smärta inskriven senaste året" : n == 1 ? "1 zon med smärta senaste året" : "\(n) zoner med smärta senaste året"
    }
    /// "före 7 → efter 3" (or one of them), "" when neither is written.
    public static func painText(_ v: TimelineEntry) -> String {
        switch (v.painBefore, v.painAfter) {
        case let (b?, a?): return "före \(b) → efter \(a)"
        case let (b?, nil): return "före \(b)"
        case let (nil, a?): return "efter \(a)"
        default: return ""
        }
    }

    // Exercises

    public static func exercises(_ data: AppData, person: String) -> [Exercise] {
        data.of(data.exercises, person).sorted { ($0.startDay, $0.name) > ($1.startDay, $1.name) }
    }
    public static func isActive(_ e: Exercise, today: String = Day.today) -> Bool {
        (e.startDay.isEmpty || e.startDay <= today) && (e.endDay.isEmpty || e.endDay >= today)
    }
    public static func active(_ data: AppData, person: String, today: String = Day.today) -> [Exercise] {
        exercises(data, person: person).filter { isActive($0, today: today) }.sorted { $0.name < $1.name }
    }
    public static func ended(_ data: AppData, person: String, today: String = Day.today) -> [Exercise] {
        exercises(data, person: person).filter { !isActive($0, today: today) }
    }
    public static func isDone(_ e: Exercise, day: String) -> Bool { e.doneDays.contains(day) }
    /// Ticks or unticks a day; the list stays sorted and without repeats.
    public static func toggled(_ e: Exercise, day: String) -> Exercise {
        var e = e
        if e.doneDays.contains(day) { e.doneDays.removeAll { $0 == day } } else { e.doneDays = Array(Set(e.doneDays + [day])).sorted() }
        return e
    }
    /// "4 av 7 dagar senaste veckan" (today included). Only counts, no judgement.
    public static func weekLine(_ e: Exercise, today: String = Day.today) -> String {
        let from = Day.adding(today, days: -6) ?? today
        let n = Set(e.doneDays.filter { $0 >= from && $0 <= today }).count
        return "\(n) av 7 dagar senaste veckan"
    }
    /// "3 × 10 · 2 gånger om dagen".
    public static func amountLine(_ e: Exercise) -> String {
        var parts: [String] = []
        if !e.amount.isEmpty { parts.append(e.amount) }
        parts.append(e.perDay <= 1 ? "en gång om dagen" : "\(e.perDay) gånger om dagen")
        return parts.joined(separator: " · ")
    }
    /// "HH:MM" read into hour and minute; nil for "" or anything else.
    public static func time(_ text: String) -> (hour: Int, minute: Int)? {
        let p = text.split(separator: ":")
        guard p.count == 2, p[0].count <= 2, p[1].count == 2, let h = Int(p[0]), let m = Int(p[1]), (0...23).contains(h), (0...59).contains(m) else { return nil }
        return (h, m)
    }
    public struct Reminder: Equatable { public let personID: String, hour: Int, minute: Int, identifier: String }
    /// One daily reminder per person who has a time set AND at least one exercise going today.
    public static func reminders(_ data: AppData, today: String = Day.today) -> [Reminder] {
        data.people.filter { !$0.isRemoved }.compactMap { p in
            guard let t = time(p.exerciseReminder), !active(data, person: p.id, today: today).isEmpty else { return nil }
            return Reminder(personID: p.id, hour: t.hour, minute: t.minute, identifier: identifierPrefix + p.id)
        }
    }

    // The next-day question

    /// Treatments done in the last three days (not today) whose next day is not said yet — asked on the Today strip.
    public static func askNextDay(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        let from = Day.adding(today, days: -3) ?? today
        return past(data, person: person, today: today).filter { $0.status == "klar" && $0.nextDay.isEmpty && $0.day >= from && $0.day < today }
    }

    /// "Hur kändes dagen efter? Kiropraktor, ländrygg" — opens Kroppsvård, where the question card waits at the top.
    public static func todayItems(_ data: AppData, person: String, today: String = Day.today) -> [TodayItem] {
        askNextDay(data, person: person, today: today).map {
            TodayItem(id: "nextday-" + $0.id, kind: .nextDay, module: "kroppsvard", personID: $0.meta.personID, text: "Hur kändes dagen efter? \($0.title)", day: $0.day, recordID: $0.id)
        }
    }

    /// The band on the first screen: "44 behandlingar · 2 övningar".
    public static func figure(_ data: AppData, person: String, today: String = Day.today) -> String {
        let t = past(data, person: person, today: today).count, e = active(data, person: person, today: today).count
        let tt = t == 1 ? "1 behandling" : "\(t) behandlingar"
        return e == 0 ? tt : tt + " · " + (e == 1 ? "1 övning" : "\(e) övningar")
    }
}

// MARK: - "Visa för behandlaren"

/// What a person shows their therapist: the pain line of the last 12 months (all zones) and the five newest treatments.
public struct KroppsvardTherapistData: Equatable {
    public let points: [PainPoint]
    public let lastFive: [TimelineEntry]
}

extension KroppsvardRules {
    /// Facts only, nothing judged. Points are oldest first; a treatment's before and after share a day.
    public static func therapistView(_ data: AppData, person: String, today: String = Day.today) -> KroppsvardTherapistData {
        let from = Day.adding(today, years: -1) ?? today
        var out: [PainPoint] = []
        for z in BodyZone.all { out += points(zone: z.key, data, person: person, today: today) }
        // A treatment with several zones would repeat its figure: keep each record once.
        var seen = Set<String>()
        let order: [PainPoint.Source: Int] = [.before: 0, .note: 1, .after: 2]
        let pts = out.filter { $0.day > from && seen.insert($0.id).inserted }
            .sorted { ($0.day, order[$0.source]!, $0.recordID) < ($1.day, order[$1.source]!, $1.recordID) }
        return KroppsvardTherapistData(points: pts, lastFive: Array(past(data, person: person, today: today).prefix(5)))
    }
}

import Foundation

// 1.5.2 Sömn — the nights that the owner's separate app "AMS Magic Morning Routine" writes (`Morning-nights/nights.json` in the papers
// folder). READ ONLY and never merged with Garmin's nights: this is its own list. Pure and forgiving: a missing field is nil/empty, a night
// without a valid day is left out, a file from a newer format is ignored with one calm line, a bad file gives nothing and no error.
// Contract: {"version":1,"written":ISO8601,"nights":[{"day":"2026-12-02","bed":ISO|null,"wake":ISO|null,"quality":0-5 (0 = not said),
//            "minutesToSleep":-1,"wakings":-1,"noDream":false,"dreams":[{"text":"…"}]}]}

public struct MorningNight: Equatable, Identifiable {
    public var day: String
    /// "23:10" in the zone the file was read in; "" = not said.
    public var bed: String
    public var wake: String
    /// 0 = not said, else 1–5.
    public var quality: Int
    public var minutesToSleep: Int?
    public var wakings: Int?
    public var noDream: Bool
    public var dreams: [String]
    public var id: String { day }
    public init(day: String, bed: String = "", wake: String = "", quality: Int = 0, minutesToSleep: Int? = nil, wakings: Int? = nil, noDream: Bool = false, dreams: [String] = []) {
        self.day = day; self.bed = bed; self.wake = wake; self.quality = quality; self.minutesToSleep = minutesToSleep; self.wakings = wakings
        self.noDream = noDream; self.dreams = dreams
    }
}

public struct MorningNightsFile: Equatable {
    public var nights: [MorningNight] = []
    /// The file says a format newer than this app reads: nothing is shown but the calm line.
    public var newerFormat = false
    public init(nights: [MorningNight] = [], newerFormat: Bool = false) { self.nights = nights; self.newerFormat = newerFormat }
}

public enum MorningNights {
    public static let newerLine = "Nights file is from a newer Morning app"
    public static let heading = "Från Morgonrutinen"
    public static let howMany = 14

    /// The file's bytes → nights (any order, one per day, the last one of a day wins). A bad file → an empty result.
    public static func parse(_ data: Data, zone: TimeZone = .current) -> MorningNightsFile {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return MorningNightsFile() }
        if let v = int(root["version"]), v > 1 { return MorningNightsFile(nights: [], newerFormat: true) }
        var byDay: [String: MorningNight] = [:]
        for case let raw as [String: Any] in (root["nights"] as? [Any]) ?? [] {
            guard let day = raw["day"] as? String, validDay(day) else { continue }
            let q = int(raw["quality"]) ?? 0
            let dreams = ((raw["dreams"] as? [Any]) ?? []).compactMap { item -> String? in
                let t = ((item as? [String: Any])?["text"] as? String) ?? (item as? String) ?? ""
                let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
                return s.isEmpty ? nil : s
            }
            byDay[day] = MorningNight(day: day, bed: clock(raw["bed"], zone), wake: clock(raw["wake"], zone), quality: (1...5).contains(q) ? q : 0,
                                      minutesToSleep: int(raw["minutesToSleep"]).flatMap { $0 >= 0 ? $0 : nil },
                                      wakings: int(raw["wakings"]).flatMap { $0 >= 0 ? $0 : nil },
                                      noDream: (raw["noDream"] as? Bool) ?? false, dreams: dreams)
        }
        return MorningNightsFile(nights: byDay.values.sorted { $0.day > $1.day }, newerFormat: false)
    }

    /// The nights to show: newest first, none after `today`, at most `limit` (14).
    public static func choose(_ all: [MorningNight], today: String, limit: Int = howMany) -> [MorningNight] {
        Array(all.filter { $0.day <= today }.sorted { $0.day > $1.day }.prefix(limit))
    }

    /// How the night felt, in the app's quiet words (the same five as "Hur känns det just nu?"). "" = not said. No score, no colour.
    public static func feel(_ quality: Int) -> String {
        switch quality {
        case 1: return "Tungt"
        case 2: return "Lite tungt"
        case 3: return "Okej"
        case 4: return "Bra"
        case 5: return "Riktigt bra"
        default: return ""
        }
    }

    /// "Somnade på 20 min · vaknade 2 gånger" — facts the person said, or "".
    public static func detailLine(_ n: MorningNight) -> String {
        var out: [String] = []
        if let m = n.minutesToSleep { out.append("Somnade på \(m) min") }
        if let w = n.wakings { out.append(w == 0 ? "vaknade inte" : w == 1 ? "vaknade 1 gång" : "vaknade \(w) gånger") }
        return out.joined(separator: " · ")
    }

    /// "Till sängs 23:10 · Vaknade 06:40" (only what is known), or "".
    public static func timesLine(_ n: MorningNight) -> String {
        var out: [String] = []
        if !n.bed.isEmpty { out.append("Till sängs " + n.bed) }
        if !n.wake.isEmpty { out.append("Vaknade " + n.wake) }
        return out.joined(separator: " · ")
    }

    /// The one line for the doctor page: how many of the last 30 nights have dreams written in the app. Count only, no text. "" when there is no file data.
    public static func doctorLine(_ all: [MorningNight], today: String) -> String {
        let from = Day.adding(today, days: -29) ?? today
        let inRange = all.filter { $0.day >= from && $0.day <= today }
        guard !inRange.isEmpty else { return "" }
        return "Drömmar i appen: \(inRange.filter { !$0.dreams.isEmpty }.count) av 30 nätter"
    }

    // MARK: helpers
    private static func validDay(_ s: String) -> Bool {
        let p = s.split(separator: "-", omittingEmptySubsequences: false)
        guard p.count == 3, p[0].count == 4, p[1].count == 2, p[2].count == 2, let m = Int(p[1]), let d = Int(p[2]), Int(p[0]) != nil else { return false }
        return (1...12).contains(m) && (1...31).contains(d)
    }
    private static func int(_ any: Any?) -> Int? {
        if let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { return n.intValue }
        if let s = any as? String { return Int(s) }
        return nil
    }
    private static func clock(_ any: Any?, _ zone: TimeZone) -> String {
        guard let s = any as? String, !s.isEmpty else { return "" }
        let a = ISO8601DateFormatter(); a.formatOptions = [.withInternetDateTime]
        let b = ISO8601DateFormatter(); b.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let d = a.date(from: s) ?? b.date(from: s) else { return "" }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}

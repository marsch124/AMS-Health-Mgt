import Foundation

// Reading what Garmin's free, read-only Personal API answers — forgiving, like that other app's reader
// (which this is modelled on: same endpoints, same field names). Anything missing is simply no value.
// Pure functions: the network part is App/GarminClient.swift.

public enum SeriesGarmin {
    static func number(_ any: Any?) -> Double? {
        func sane(_ v: Double?) -> Double? { v.flatMap { $0.isFinite && abs($0) < 1e12 ? $0 : nil } }
        if let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { return sane(n.doubleValue) }
        if let s = any as? String { return sane(Double(s.trimmingCharacters(in: .whitespaces))) }
        return nil
    }
    static func text(_ any: Any?) -> String? { any as? String }
    /// A list, bare or wrapped one level down.
    static func list(_ json: Any?, inside names: [String] = []) -> [[String: Any]] {
        if let a = json as? [[String: Any]] { return a }
        guard let dict = json as? [String: Any] else { return [] }
        for n in names { if let a = dict[n] as? [[String: Any]] { return a } }
        for v in dict.values { if let a = v as? [[String: Any]] { return a } }
        return []
    }

    /// /usersummary-service/v2/dailysummaries → resting heart rate by day.
    public static func restingDays(_ json: Any?) -> [String: Double] {
        var out: [String: Double] = [:]
        for item in list(json, inside: ["data"]) {
            guard let d = text(item["calendarDate"]), Day.isExact(d) else { continue }
            if let r = number((item["heartRate"] as? [String: Any])?["restingValue"]), r > 0 { out[d] = r }
        }
        return out
    }

    /// /hrv-service/hrv/daily/{from}/{to} → the overnight average by day.
    public static func hrvDays(_ json: Any?) -> [String: Double] {
        var out: [String: Double] = [:]
        for s in list(json, inside: ["hrvSummaries"]) {
            if let d = text(s["calendarDate"]), Day.isExact(d), let v = number(s["lastNightAvg"]), v > 0 { out[d] = v }
        }
        return out
    }

    /// /sleep-service/sleep/dailySleepSummariesByDate → hours of sleep by the day he woke.
    public static func sleepDays(_ json: Any?) -> [String: Double] {
        var out: [String: Double] = [:]
        for item in list(json, inside: ["dailySleepDTOs", "sleepSummaries"]) {
            let o = (item["dailySleepDTO"] as? [String: Any]) ?? item
            if let d = text(o["calendarDate"]), Day.isExact(d), let s = number(o["sleepTimeSeconds"]), s > 0 { out[d] = (s / 3600 * 10).rounded() / 10 }
        }
        return out
    }

    /// /weight-service/weight/range/{from}/{to}?includeAll=true → kilograms by day (Garmin gives grams).
    public static func weightDays(_ json: Any?) -> [String: Double] {
        var out: [String: Double] = [:]
        guard let o = json as? [String: Any] else { return out }
        for s in (o["dailyWeightSummaries"] as? [[String: Any]]) ?? [] {
            if let d = text(s["summaryDate"]), Day.isExact(d), let g = number((s["latestWeight"] as? [String: Any])?["weight"]), g > 0 {
                out[d] = (g / 100).rounded() / 10   // grams → kg with one decimal
            }
        }
        return out
    }

    /// /activitylist-service/activities/search/activities → the sessions, and the VO2max estimate of the days that have one.
    public static func activities(_ json: Any?) -> (vo2max: [String: Double], sessions: [TrainingSession]) {
        var vo2: [String: (start: String, value: Double)] = [:]
        var sessions: [TrainingSession] = []
        for a in list(json, inside: ["activities", "activityList"]) {
            guard let local = text(a["startTimeLocal"]), local.count >= 10 else { continue }
            let day = String(local.prefix(10))
            guard Day.isExact(day) else { continue }
            // The day's last estimate wins, whatever the order of the list.
            if let v = number(a["vO2MaxValue"]), v > 0, local >= (vo2[day]?.start ?? "") { vo2[day] = (local, v) }
            let seconds = number(a["duration"]) ?? 0
            let id = number(a["activityId"]).map { String(Int($0)) } ?? local
            let time = local.count >= 16 ? String(local.dropFirst(11).prefix(5)) : ""
            if seconds > 0 { sessions.append(TrainingSession(id: id, day: day, start: time, minutes: (seconds / 60).rounded())) }
        }
        return (vo2.mapValues(\.value), sessions)
    }
}

/// What to ask Garmin for, gently: pieces of a few weeks, only the days not held yet.
public enum SeriesPlan {
    /// How far back the first fetch goes.
    public static let firstHistoryDays = 730
    /// The last days are always asked for again (today's value changes during the day).
    public static let overlapDays = 3

    public struct Piece: Equatable { public var from: String; public var to: String }

    /// The pieces still to fetch: from the day after what is covered (minus the overlap), or two years back the first time,
    /// to today — each at most `piece` days, oldest first, so a fetch that stops halfway keeps a continuous stretch.
    public static func pieces(coveredTo: String, today: String, piece: Int) -> [Piece] {
        guard let t = SeriesDay.number(today) else { return [] }
        var start: Int
        if let c = SeriesDay.number(coveredTo) { start = max(c - overlapDays + 1, t - firstHistoryDays) } else { start = t - firstHistoryDays }
        if start > t { start = t }
        var out: [Piece] = []
        while start <= t {
            let end = min(start + piece - 1, t)
            out.append(Piece(from: SeriesDay.text(start), to: SeriesDay.text(end)))
            start = end + 1
        }
        return out
    }
}

// MARK: - Training in the days before a blood draw (panel A41)

public struct TrainingSession: Codable, Equatable, Identifiable {
    public var id: String
    public var day: String
    /// "07:12" local, "" when unknown.
    public var start: String
    public var minutes: Double
    public init(id: String, day: String, start: String = "", minutes: Double) { self.id = id; self.day = day; self.start = start; self.minutes = minutes }
    enum CodingKeys: String, CodingKey { case id, day, start, minutes }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, ""); day = try c.get(.day, ""); start = try c.get(.start, ""); minutes = try c.get(.minutes, 0)
    }
}

public enum TrainingBefore {
    private static func minutes(_ hhmm: String, fallback: Int) -> Int {
        let p = hhmm.split(separator: ":").compactMap { Int($0) }
        return p.count >= 2 ? p[0] * 60 + p[1] : fallback
    }

    /// "Träning 72 timmar före provet: 2 pass, 3 tim 10 min". A session counts when it starts inside the 72 hours before the
    /// draw (a draw without a time is taken as 08:00; a session without a start time as noon). Nil when no sessions are held at
    /// all (then nothing is known); "inget pass" when sessions are held but none fall in the window.
    public static func summary(sessions: [TrainingSession], drawDay: String, drawTime: String = "") -> String? {
        guard !sessions.isEmpty, let drawN = SeriesDay.number(drawDay) else { return nil }
        let drawAt = drawN * 1440 + minutes(drawTime, fallback: 8 * 60)
        let inside = sessions.filter { s in
            guard let n = SeriesDay.number(s.day) else { return false }
            let at = n * 1440 + minutes(s.start, fallback: 12 * 60)
            return at <= drawAt && at > drawAt - 72 * 60
        }
        let head = "Träning 72 timmar före provet: "
        guard !inside.isEmpty else { return head + "inget pass" }
        let total = Int(inside.map(\.minutes).reduce(0, +).rounded())
        let h = total / 60, m = total % 60
        let time = h > 0 ? (m > 0 ? "\(h) tim \(m) min" : "\(h) tim") : "\(m) min"
        return head + "\(inside.count) pass, \(time)"
    }
}

/// Figures the quarterly lifestyle form can be pre-filled with (always shown as a suggestion the person confirms, never silently saved).
public enum SeriesPrefill {
    /// The mean of the nights held in the 30 days up to `day`, at least ten nights. Nil otherwise.
    public static func sleepHours(_ s: Series?, endingOn day: String) -> Double? {
        guard let s, let end = SeriesDay.number(day) else { return nil }
        let v = s.points.filter { p in SeriesDay.number(p.day).map { $0 <= end && $0 > end - 30 } ?? false }.map(\.value)
        guard v.count >= 10 else { return nil }
        return (v.reduce(0, +) / Double(v.count) * 10).rounded() / 10
    }
    /// Minutes of recorded training per week: the last 28 days divided by four, whole minutes. Nil when no sessions are held.
    public static func trainingMinutesPerWeek(_ log: TrainingLog?, endingOn day: String) -> Int? {
        guard let log, !log.sessions.isEmpty, let end = SeriesDay.number(day) else { return nil }
        let total = log.sessions.filter { s in SeriesDay.number(s.day).map { $0 <= end && $0 > end - 28 } ?? false }.map(\.minutes).reduce(0, +)
        return Int((total / 4).rounded())
    }
}

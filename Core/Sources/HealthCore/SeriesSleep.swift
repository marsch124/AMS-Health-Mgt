import Foundation

// 1.3 Sömn (lane "data") — Garmin's nights as `SleepNight`s. Pure and forgiving, like SeriesGarmin (same helpers, same habits):
// every field optional, unknown → nil, a wrapper (`dailySleepDTO`, `data`) is tolerated, a night without sleep time is left out.
// The network part is App/Sources/SomnNights.swift. Nothing here is stored.
// Field names: Garmin's Personal API as the owner's AMS-Garmin-MCP shows it (sleepTimeSeconds … lowestSpO2Value;
// per-day stress.avgLevel, bodyBattery.chargedValue/latestValue). sleepScores is ignored on purpose (no Garmin score in this app).

public enum SeriesSleep {
    private static func minutes(_ seconds: Any?) -> Int? {
        SeriesGarmin.number(seconds).flatMap { $0 >= 0 ? Int(($0 / 60).rounded()) : nil }
    }
    private static func positive(_ any: Any?) -> Double? { SeriesGarmin.number(any).flatMap { $0 > 0 ? $0 : nil } }
    private static func whole(_ any: Any?) -> Int? { SeriesGarmin.number(any).flatMap { $0 >= 0 ? Int($0.rounded()) : nil } }

    /// Milliseconds since 1970 (SeriesGarmin.number refuses anything above 1e12, which a timestamp in ms is).
    private static func stamp(_ any: Any?) -> Double? {
        if let n = any as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { return n.doubleValue > 0 && n.doubleValue < 1e14 ? n.doubleValue : nil }
        if let s = any as? String, let v = Double(s), v > 0, v < 1e14 { return v }
        return nil
    }

    /// "23:10" from a Garmin timestamp in milliseconds. The "Local" timestamps are the wall clock written as if it were UTC, so they
    /// are read in UTC; a "GMT" one is shown in the given time zone (this device's by default).
    static func clock(_ ms: Any?, local: Bool, zone: TimeZone = .current) -> String {
        guard let v = stamp(ms) else { return "" }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = local ? (TimeZone(identifier: "UTC") ?? zone) : zone
        let c = cal.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: v / 1000))
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    /// The day of a "Local" timestamp (the day he woke), for replies that carry no calendarDate.
    private static func day(ofLocal ms: Any?) -> String? {
        guard let v = stamp(ms) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        let c = cal.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: v / 1000))
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public struct DaySummary: Equatable {
        public var stress: Int?, charged: Int?, latest: Int?
    }

    /// /usersummary-service/v2/dailysummaries → stress.avgLevel and the body battery figures by day.
    public static func summaryDays(_ json: Any?) -> [String: DaySummary] {
        var out: [String: DaySummary] = [:]
        for item in SeriesGarmin.list(json, inside: ["data"]) {
            guard let d = SeriesGarmin.text(item["calendarDate"]), Day.isExact(d) else { continue }
            // Garmin writes -1 for "no stress figure", so only a positive level counts.
            let stress = (item["stress"] as? [String: Any]).flatMap { positive($0["avgLevel"]) }.map { Int($0.rounded()) }
            let bb = item["bodyBattery"] as? [String: Any]
            out[d] = DaySummary(stress: stress, charged: bb.flatMap { whole($0["chargedValue"]) }, latest: bb.flatMap { whole($0["latestValue"]) })
        }
        return out
    }

    /// The nights, newest first. `sleep` is the reply of dailySleepSummariesByDate; `summaries` the per-day summaries (stress,
    /// body battery, a resting-pulse fallback); `hrv` is `SeriesGarmin.hrvDays` and fills what the night itself lacks.
    public static func nights(sleep: Any?, summaries: Any? = nil, hrv: [String: Double] = [:], zone: TimeZone = .current) -> [SleepNight] {
        let perDay = summaryDays(summaries)
        let rest = SeriesGarmin.restingDays(summaries)
        var byDay: [String: SleepNight] = [:]
        for item in SeriesGarmin.list(sleep, inside: ["dailySleepDTOs", "sleepSummaries"]) {
            let o = (item["dailySleepDTO"] as? [String: Any]) ?? item
            guard let total = minutes(o["sleepTimeSeconds"]), total > 0 else { continue }
            let given = SeriesGarmin.text(o["calendarDate"]).flatMap { Day.isExact($0) ? $0 : nil }
            guard let day = given ?? day(ofLocal: o["sleepEndTimestampLocal"]) else { continue }
            let extra = perDay[day]
            let local = o["sleepStartTimestampLocal"] != nil || o["sleepEndTimestampLocal"] != nil
            let n = SleepNight(
                day: day, minutes: total,
                deep: minutes(o["deepSleepSeconds"]), light: minutes(o["lightSleepSeconds"]), rem: minutes(o["remSleepSeconds"]), awake: minutes(o["awakeSleepSeconds"]),
                bed: clock(local ? o["sleepStartTimestampLocal"] : o["sleepStartTimestampGMT"], local: local, zone: zone),
                wake: clock(local ? o["sleepEndTimestampLocal"] : o["sleepEndTimestampGMT"], local: local, zone: zone),
                hrv: positive(o["avgOvernightHrv"]) ?? hrv[day], resting: positive(o["restingHeartRate"]) ?? rest[day],
                batteryGain: SeriesGarmin.number(o["bodyBatteryChange"]).map { Int($0.rounded()) } ?? extra?.charged, batteryMorning: extra?.latest,
                stress: extra?.stress,
                spo2: positive(o["averageSpO2Value"]), spo2Low: positive(o["lowestSpO2Value"]), breaths: positive(o["averageRespirationValue"]))
            // Two rows for one day (a nap beside the night): the longer sleep is the night.
            if let have = byDay[day], have.minutes >= n.minutes { continue }
            byDay[day] = n
        }
        return byDay.values.sorted { $0.day > $1.day }
    }
}

import Foundation
import HealthCore

// 1.3 Sömn (lane "data") — the nights of one person, read from Garmin when the Sömn page opens (never stored).
// Same client and key as KostGarmin / the other Garmin series. Three calls, one pass, no more than once per 10 minutes per person:
//   GET /sleep-service/sleep/dailySleepSummariesByDate?startDate&endDate   (the nights)
//   GET /usersummary-service/v2/dailysummaries?startDate&endDate           (stress, body battery, resting pulse)
//   GET /hrv-service/hrv/daily/{from}/{to}                                  (overnight HRV)
// [] without a Garmin key, in a UI test / sample run, offline or when Garmin answers nothing. Never on the main thread.

enum SomnNights {
    /// What the page shows when there is no key: said plainly, once, by the page.
    static func hasKey(person: String) -> Bool { !offline && GarminKeys.isSaved(person: person) }
    static var offline: Bool { RunMode.isUITest || RunMode.value("look") != nil || ProcessInfo.processInfo.arguments.contains("-sample") }

    /// 1.5.3: the nights the app already holds in memory (from the last time Sömn or the Sunday note asked Garmin), without any age limit and
    /// without ever asking Garmin. For the quiet sleep line on Idag. Never written to disk; gone when the app closes.
    private final class Held: @unchecked Sendable {
        let lock = NSLock()
        var byPerson: [String: [SleepNight]] = [:]
    }
    private static let held = Held()
    static let loadedNote = Notification.Name("somnNightsLoaded")
    static func alreadyLoaded(person: String) -> [SleepNight] {
        held.lock.lock(); defer { held.lock.unlock() }
        return held.byPerson[person] ?? []
    }
    private static func remember(_ nights: [SleepNight], person: String) {
        held.lock.lock(); held.byPerson[person] = nights; held.lock.unlock()
        NotificationCenter.default.post(name: loadedNote, object: nil)
    }

    private actor Cache {
        static let shared = Cache()
        static let keepFor: TimeInterval = 10 * 60
        private var held: [String: (at: Date, nights: [SleepNight])] = [:]
        func get(_ key: String) -> [SleepNight]? {
            guard let h = held[key], Date().timeIntervalSince(h.at) < Self.keepFor else { return nil }
            return h.nights
        }
        func put(_ key: String, _ nights: [SleepNight]) { held[key] = (Date(), nights) }
        func forget(person: String) { held = held.filter { !$0.key.hasPrefix(person + "|") } }
    }

    /// The last `days` nights (newest first) for one person; [] when there is nothing to show. Asks Garmin at most once per 10 minutes
    /// (a failed or empty answer is not remembered, so the next opening tries again).
    static func load(person: String, days: Int = 30) async -> [SleepNight] {
        guard !offline, GarminKeys.isSaved(person: person) else { return [] }
        let to = Day.today
        guard let from = Day.adding(to, days: -(days - 1)) else { return [] }
        let key = "\(person)|\(from)|\(to)"
        if let hit = await Cache.shared.get(key) { remember(hit, person: person); return hit }
        let nights = await Task.detached(priority: .utility) { await fetch(person: person, from: from, to: to) }.value
        if !nights.isEmpty { await Cache.shared.put(key, nights); remember(nights, person: person) }
        return nights
    }

    /// Forget what is held (the key was changed or removed, or the person's data was erased).
    static func forget(person: String) async {
        await Cache.shared.forget(person: person)
        held.lock.lock(); held.byPerson[person] = nil; held.lock.unlock()
    }

    private static func fetch(person: String, from: String, to: String) async -> [SleepNight] {
        let g = GarminClient.shared
        guard let sleep = (try? await g.get("/sleep-service/sleep/dailySleepSummariesByDate", ["startDate": from, "endDate": to], person: person)) ?? nil else { return [] }
        // The two extras are best effort: a night without them is still a night.
        let summaries = (try? await g.get("/usersummary-service/v2/dailysummaries", ["startDate": from, "endDate": to], person: person)) ?? nil
        let hrv = (try? await g.get("/hrv-service/hrv/daily/\(from)/\(to)", person: person)) ?? nil
        return SeriesSleep.nights(sleep: sleep, summaries: summaries, hrv: SeriesGarmin.hrvDays(hrv))
    }
}

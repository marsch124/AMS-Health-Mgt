import Foundation
import CoreLocation
import UserNotifications
import HealthCore

// 1.1 Hud (lane "foto") — UV today. Open-Meteo daily `uv_index_max`, 7 days. The place comes from CoreLocation "when in use"
// (reduced accuracy is fine; the coordinates are rounded to two decimals before they are sent and nothing else goes with them).
// No place → Norrköping. The forecast and the place's name are kept in UserDefaults on this device only. Never in a test run.

@MainActor
final class UVClient: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = UVClient()

    @Published private(set) var forecast: [UVDay] = []
    @Published private(set) var place = ""
    @Published private(set) var fetched: Date?

    static let fallbackPlace = "Norrköping (ingen plats vald)"
    private static let fallbackLat = 58.59, fallbackLon = 16.18
    private static let maxAge: TimeInterval = 3 * 3600
    private enum Keys { static let forecast = "hud.uv.forecast", place = "hud.uv.place", fetched = "hud.uv.fetched" }

    /// Test runs, pictures and sample mode never touch the network or the location service.
    static var offline: Bool { RunMode.isUITest || RunMode.value("look") != nil || ProcessInfo.processInfo.arguments.contains("-sample") }

    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?
    private var mayAsk = false

    override init() {
        super.init()
        manager.delegate = self
        #if os(iOS)
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        #else
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        #endif
        let c = Self.cached()
        forecast = c.forecast; place = c.place; fetched = c.fetched
    }

    // MARK: Cache (also read by the Today line, which must not wait for anything)

    nonisolated static func cached(_ d: UserDefaults = .standard) -> (forecast: [UVDay], place: String, fetched: Date?) {
        let f = d.data(forKey: Keys.forecast).flatMap { try? JSONDecoder().decode([UVDay].self, from: $0) } ?? []
        return (f, d.string(forKey: Keys.place) ?? "", d.object(forKey: Keys.fetched) as? Date)
    }

    private func store(_ f: [UVDay], place: String) {
        let d = UserDefaults.standard
        if let raw = try? JSONEncoder().encode(f) { d.set(raw, forKey: Keys.forecast) }
        d.set(place, forKey: Keys.place); d.set(Date(), forKey: Keys.fetched)
        forecast = f; self.place = place; fetched = Date()
    }

    static func stamp(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "sv_SE"); f.dateFormat = "yyyy-MM-dd HH:mm"; return f.string(from: date)
    }

    /// Invented forecast for pictures and sample mode: today strong, one more strong day later this week.
    static func sampleForecast() -> [UVDay] {
        (0..<7).map { i in UVDay(day: Day.adding(Day.today, days: i) ?? Day.today, max: [7, 4, 2, 6, 3, 5, 8][i]) }
    }

    // MARK: Load

    /// `askPlace`: the Hud page may ask for the place (the first time the system asks in words); at app start it only uses a place already allowed.
    func load(askPlace: Bool) async {
        if Self.offline { return }
        let today = Day.today
        let needsPlace = askPlace && place == Self.fallbackPlace && manager.authorizationStatus == .notDetermined   // the first visit to the Hud page may ask
        if !needsPlace, let f = fetched, Date().timeIntervalSince(f) < Self.maxAge, forecast.contains(where: { $0.day == today }) { return }
        mayAsk = askPlace
        var lat = Self.fallbackLat, lon = Self.fallbackLon, name = Self.fallbackPlace
        if let loc = await currentLocation() {
            lat = (loc.coordinate.latitude * 100).rounded() / 100; lon = (loc.coordinate.longitude * 100).rounded() / 100
            name = await Self.placeName(loc) ?? "Din plats"
        }
        guard let days = await Task.detached(priority: .utility, operation: { await Self.fetch(lat: lat, lon: lon) }).value else { return }   // offline: keep the cached one
        store(days, place: name)
        await UVNotifier.replan(from: days)
    }

    nonisolated static func fetch(lat: Double, lon: Double) async -> [UVDay]? {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [URLQueryItem(name: "latitude", value: String(format: "%.2f", lat)), URLQueryItem(name: "longitude", value: String(format: "%.2f", lon)),
                        URLQueryItem(name: "daily", value: "uv_index_max"), URLQueryItem(name: "forecast_days", value: "7"), URLQueryItem(name: "timezone", value: "auto")]
        guard let url = c.url else { return nil }
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10; cfg.timeoutIntervalForResource = 10
        cfg.httpCookieStorage = nil; cfg.urlCredentialStorage = nil; cfg.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0", "Accept": "application/json"]
        let session = URLSession(configuration: cfg)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, resp) = try? await session.data(from: url), (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return parse(data)
    }

    /// {"daily":{"time":["2026-12-02",…],"uv_index_max":[0.4,…]}} — a day with no number is left out.
    nonisolated static func parse(_ data: Data) -> [UVDay]? {
        guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let daily = o["daily"] as? [String: Any],
              let times = daily["time"] as? [String], let uv = daily["uv_index_max"] as? [Any] else { return nil }
        let days = zip(times, uv).compactMap { t, v -> UVDay? in (v as? NSNumber).map { UVDay(day: t, max: $0.doubleValue) } }
        return days.isEmpty ? nil : days
    }

    nonisolated private static func placeName(_ loc: CLLocation) async -> String? {
        guard let p = try? await CLGeocoder().reverseGeocodeLocation(loc).first else { return nil }
        return p.locality ?? p.subAdministrativeArea ?? p.administrativeArea
    }

    // MARK: Location

    private func isAllowed(_ s: CLAuthorizationStatus) -> Bool {
        #if os(iOS)
        return s == .authorizedWhenInUse || s == .authorizedAlways
        #else
        return s == .authorizedAlways
        #endif
    }

    private func currentLocation() async -> CLLocation? {
        let s = manager.authorizationStatus
        if s == .denied || s == .restricted { return nil }
        if s == .notDetermined && !mayAsk { return nil }
        if waiting != nil { return nil }
        return await withCheckedContinuation { (c: CheckedContinuation<CLLocation?, Never>) in
            waiting = c
            if s == .notDetermined { manager.requestWhenInUseAuthorization() } else { manager.requestLocation() }
            Task { try? await Task.sleep(nanoseconds: 10_000_000_000); finish(nil) }     // never wait for the place forever
        }
    }

    private func finish(_ loc: CLLocation?) {
        guard let c = waiting else { return }
        waiting = nil
        c.resume(returning: loc)
    }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let l = locations.last
        Task { @MainActor in finish(l) }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { Task { @MainActor in finish(nil) } }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        Task { @MainActor in
            guard waiting != nil else { return }
            let s = m.authorizationStatus
            if isAllowed(s) { m.requestLocation() } else if s != .notDetermined { finish(nil) }
        }
    }
}

// MARK: - Morning notes

/// 08:00 local notes for strong-sun days from the forecast (ids `UVRules.identifierPrefix + day`). The lock screen shows only
/// `UVRules.morningText` — no name, no illness. One device alerts (the same switch as the other reminders) and the per-device
/// switch "Stark sol på morgonen" (default on) must be on.
@MainActor
enum UVNotifier {
    /// Re-plan from the cache (app start, switch changed).
    static func reschedule(_ store: Store) async {
        guard !store.isTestRun, !UVClient.offline else { return }
        await replan(from: UVClient.cached().forecast, store: store)
    }

    /// Re-plan from a fresh forecast (the client calls this when the forecast changes).
    static func replan(from forecast: [UVDay]) async {
        guard let store = UVStart.store else { return }
        await replan(from: forecast, store: store)
    }

    private static func replan(from forecast: [UVDay], store: Store) async {
        guard !store.isTestRun else { return }
        let prefix = UVRules.identifierPrefix
        await Task.detached {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
        }.value
        guard store.device.uvMorning, store.device.summaryHere, !store.needsUpdate else { return }
        let s = await SummaryNotifier.status()
        guard s == .authorized || s == .provisional else { return }
        let center = UNUserNotificationCenter.current()
        let cal = Calendar.current
        for d in UVRules.strongDays(forecast) {
            guard let day = Day.date(d.day) else { continue }
            var parts = cal.dateComponents([.year, .month, .day], from: day); parts.hour = 8; parts.minute = 0
            guard let fire = cal.date(from: parts), fire > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = UVRules.morningText(d)
            content.sound = .default
            try? await center.add(UNNotificationRequest(identifier: prefix + d.day, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}

/// What starts when the app opens: the "Stark sol idag" line on the Today strip (from the cache) and the forecast refresh + morning notes.
@MainActor
enum UVStart {
    static var store: Store?
    private static var registered = false

    static func begin(_ store: Store) {
        self.store = store
        guard !store.isTestRun, !UVClient.offline else { return }
        if !registered {
            registered = true
            Today.extra.append { _, person, today in
                guard let d = UVClient.cached().forecast.first(where: { $0.day == today }), UVRules.isStrong(d.max) else { return [] }
                return [TodayItem(id: "strongsun-" + today, kind: .strongSun, module: "hud", personID: person, text: "Stark sol idag · " + UVRules.line(d.max), day: today)]
            }
        }
        Task {
            await UVClient.shared.load(askPlace: false)      // only a place already allowed; the Hud page may ask
            await UVNotifier.reschedule(store)
        }
    }
}

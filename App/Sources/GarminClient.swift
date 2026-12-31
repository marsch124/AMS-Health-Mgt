import Foundation
import Security
import HealthCore

// Garmin's free, read-only Personal API, as another app of the owner reads it: the key is turned into an access token that
// lasts about a day (kept in memory only) and a few GET calls fetch the daily values. One key PER PERSON: typed
// here it stays in the Keychain of this device; or the person uses the key AMS Triathlon Training keeps in iCloud Keychain (1.6.3).
// Never written to a file, never printed or logged.
// Nothing here returns the key; an error says what went wrong in plain words and never what was sent.

enum GarminFailure: Error, Equatable {
    case noKey, keyRefused, offline, other
    var words: String {
        switch self {
        case .noKey: return "Ingen nyckel är sparad."
        case .keyRefused: return "Garmin tog inte emot nyckeln."
        case .offline: return "Kunde inte nå Garmin. Försök igen om en stund."
        case .other: return "Garmin svarade inte som väntat."
        }
    }
}

/// The key of one person. Typed here: in this device's Keychain (after the first unlock, never in a backup or on a new phone,
/// never synced). Or Triathlon's key, see below.
enum GarminKeys {
    private static let service = "com.schabbauer.AMSHealthMgt.garmin"
    private static func match(_ person: String) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "personal-key-" + person,
                                kSecAttrSynchronizable as String: false]
        #if os(macOS)
        q[kSecUseDataProtectionKeychain as String] = true
        #endif
        return q
    }
    /// "Is a key saved?" is asked on every redraw of the pages that show device values, so the answer is remembered for a while and
    /// the Keychain is asked rarely. Not for ever: the shared key, and who uses it, may arrive from another device or app.
    private static let lock = NSLock()
    private static var known: [String: (saved: Bool, at: Date)] = [:]
    /// Goes up with every save and remove.
    private static var round = 0
    private static func remember(_ saved: Bool?, _ person: String) { lock.lock(); known[person] = saved.map { ($0, Date()) }; round += 1; lock.unlock() }

    // MARK: The key of AMS Triathlon Training (1.6.3)

    /// Triathlon's own iCloud Keychain item (allowed by `keychain-access-groups`). Only read here, never changed or removed.
    private static let shared: [String: Any] =
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.schabbauer.AMSWorkoutSync.garmin", kSecAttrAccount as String: "personal-key",
         kSecAttrAccessGroup as String: "D24ENP83QQ.com.schabbauer.AMSWorkoutSync", kSecAttrSynchronizable as String: true, kSecUseDataProtectionKeychain as String: true]
    /// Which person uses it: the person's id, or "none" after "Ta bort nyckeln". Travels with iCloud Keychain, so it is chosen once.
    private static let who: [String: Any] =
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "triathlon-key-person",
         kSecAttrSynchronizable as String: true, kSecUseDataProtectionKeychain as String: true]

    /// Does this person use Triathlon's key, and is it there?
    static func usesShared(_ person: String) -> Bool { copy(who) == person && there(shared) }
    /// It can be offered: the key is there and none of the people here uses it (an erased person does not count).
    static func sharedIsFree(people: [String]) -> Bool {
        guard there(shared) else { return false }
        guard let chosen = copy(who) else { return true }
        return !people.contains(chosen)
    }
    /// Asked again here: the other person may have taken it since the page was drawn.
    static func useShared(person: String, people: [String]) -> Bool {
        guard sharedIsFree(people: people), choose(person) else { return false }
        SecItemDelete(match(person) as CFDictionary)
        remember(nil, person)
        return true
    }
    private static func choose(_ value: String) -> Bool {
        let v: [String: Any] = [kSecValueData as String: Data(value.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        if SecItemUpdate(who as CFDictionary, v as CFDictionary) == errSecSuccess { return true }
        return SecItemAdd(who.merging(v) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    // MARK: Save, read, remove

    @discardableResult static func save(_ key: String, person: String) -> Bool {
        SecItemDelete(match(person) as CFDictionary)
        var item = match(person)
        item[kSecValueData as String] = Data(key.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let ok = SecItemAdd(item as CFDictionary, nil) == errSecSuccess
        remember(ok ? true : nil, person)
        return ok
    }
    static func read(person: String) -> String? {
        if copy(who) == person, let key = copy(shared) {
            SecItemDelete(match(person) as CFDictionary)   // a copy typed on this device earlier is not needed any more
            return key
        }
        return copy(match(person))
    }
    /// The key typed here goes; Triathlon's key stays where it is, this person just stops using it.
    static func remove(person: String) {
        if copy(who) == person { _ = choose("none") }
        SecItemDelete(match(person) as CFDictionary)
        remember(nil, person)
    }
    /// Only a clear yes or no is remembered: "the Keychain cannot be read right now" is asked again next time.
    static func isSaved(person: String) -> Bool {
        lock.lock(); let have = known[person]; let began = round; lock.unlock()
        if let have, abs(have.at.timeIntervalSinceNow) < 60 { return have.saved }
        let status = look(match(person))
        let saved = status == errSecSuccess || usesShared(person)
        guard saved || status == errSecItemNotFound else { return false }
        lock.lock(); if round == began { known[person] = (saved, Date()) }; lock.unlock()   // not when a key was saved or removed meanwhile
        return saved
    }
    /// The next question looks for itself (coming back to the app: a key may have arrived).
    static func lookAgain() { lock.lock(); known = [:]; round += 1; lock.unlock() }

    private static func there(_ item: [String: Any]) -> Bool { look(item) == errSecSuccess }
    private static func look(_ item: [String: Any]) -> OSStatus {
        var q = item
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(q as CFDictionary, nil)
    }
    private static func copy(_ item: [String: Any]) -> String? {
        var q = item
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data, let t = String(data: d, encoding: .utf8), !t.isEmpty else { return nil }
        return t
    }
}

actor GarminClient {
    static let shared = GarminClient()
    private static let base = "https://personal.connectapi.garmin.com"
    private static let tokenPath = "/personalapitoken-service/personal-api/personal-api-key/token"

    private var tokens: [String: (value: String, expires: Date)] = [:]
    /// One pass at a time per person: a newer pass makes an older one invalid, so callers that arrive meanwhile wait for the same one.
    private var minting: [String: Task<(value: String, expires: Date), Error>] = [:]
    private let session: URLSession

    init() {
        // Nothing kept on disk: no cache, no cookies.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.urlCache = nil
        config.httpCookieStorage = nil
        session = URLSession(configuration: config)
    }

    // MARK: Token

    /// Goes up with every `forget`: a pass asked for before it is not kept.
    private var round: [String: Int] = [:]
    /// After a key was chosen, saved or removed: the old pass could belong to someone else.
    func forget(person: String) { round[person, default: 0] += 1; tokens[person] = nil; minting[person]?.cancel(); minting[person] = nil }

    /// Asks Garmin for an access token with the saved key; throws when it will not give one. Used by "Testa".
    func check(person: String) async throws {
        tokens[person] = nil
        guard let key = GarminKeys.read(person: person) else { throw GarminFailure.noKey }
        _ = try await mint(key: key, person: person)
    }

    private func mint(key: String, person: String) async throws -> (value: String, expires: Date) {
        guard let url = URL(string: Self.base + Self.tokenPath) else { throw GarminFailure.other }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let began = round[person, default: 0]
        // No Accept header on purpose: Garmin answers 406 when asked for JSON here.
        request.setValue("ApiKey " + key, forHTTPHeaderField: "Authorization")
        let (data, status) = try await send(request)
        if status == 401 || status == 403 { throw GarminFailure.keyRefused }
        guard (200..<300).contains(status) else { throw GarminFailure.other }
        var text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        // The answer is the bare token; a wrapped one is tolerated.
        if text.hasPrefix("{"), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let inner = (obj["access_token"] ?? obj["accessToken"] ?? obj["token"]) as? String { text = inner }
        guard !text.isEmpty else { throw GarminFailure.other }
        let made = (text, Self.expiry(of: text) ?? Date().addingTimeInterval(24 * 3600))
        if began == round[person, default: 0] { tokens[person] = made }
        return made
    }

    /// The "exp" in the middle part of the token, if it has one.
    private static func expiry(of token: String) -> Date? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var b64 = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let exp = obj["exp"] as? Double, exp > 0 else { return nil }
        return Date(timeIntervalSince1970: exp)
    }

    private func validToken(_ person: String) async throws -> String {
        if let t = tokens[person], t.expires.timeIntervalSinceNow > 5 * 60 { return t.value }
        if let m = minting[person] { return try await m.value.value }
        guard let key = GarminKeys.read(person: person) else { throw GarminFailure.noKey }
        let task = Task { try await self.mint(key: key, person: person) }
        minting[person] = task
        defer { minting[person] = nil }
        return try await task.value.value
    }

    private func send(_ request: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch { throw GarminFailure.offline }
    }

    // MARK: Calls

    /// One GET, read as JSON. Nil when Garmin has nothing for it. The key, the connection and a refused pass end the read.
    func get(_ path: String, _ query: [String: String] = [:], person: String) async throws -> Any? {
        var comps = URLComponents(string: Self.base + path)
        if !query.isEmpty { comps?.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        guard let url = comps?.url else { throw GarminFailure.other }
        for attempt in 0..<3 {
            var request = URLRequest(url: url)
            let used = try await validToken(person)
            request.setValue("Bearer " + used, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, status) = try await send(request)
            if status == 401 {
                if tokens[person]?.value == used { tokens[person] = nil }
                if attempt < 2 { continue }
                throw GarminFailure.keyRefused
            }
            if status == 403 { throw GarminFailure.keyRefused }
            guard (200..<300).contains(status), !data.isEmpty else { return nil }
            return try? JSONSerialization.jsonObject(with: data)
        }
        return nil
    }

    // MARK: What the app fetches (the same endpoints that app uses), a day range per call

    /// Each returns nil when Garmin gave no answer at all (an error or an empty reply) — then the piece is not marked as fetched
    /// and is asked for again next time. An answer with no values is a real "nothing that day".
    func resting(person: String, from: String, to: String) async throws -> [String: Double]? {
        try await get("/usersummary-service/v2/dailysummaries", ["startDate": from, "endDate": to], person: person).map { SeriesGarmin.restingDays($0) }
    }
    func hrv(person: String, from: String, to: String) async throws -> [String: Double]? {
        try await get("/hrv-service/hrv/daily/\(from)/\(to)", person: person).map { SeriesGarmin.hrvDays($0) }
    }
    func sleep(person: String, from: String, to: String) async throws -> [String: Double]? {
        try await get("/sleep-service/sleep/dailySleepSummariesByDate", ["startDate": from, "endDate": to], person: person).map { SeriesGarmin.sleepDays($0) }
    }
    func weight(person: String, from: String, to: String) async throws -> [String: Double]? {
        try await get("/weight-service/weight/range/\(from)/\(to)", ["includeAll": "true"], person: person).map { SeriesGarmin.weightDays($0) }
    }
    /// VO2max estimates of the days that have one, and the sessions (for the training before a blood draw).
    func activities(person: String, from: String, to: String) async throws -> (vo2max: [String: Double], sessions: [TrainingSession])? {
        try await get("/activitylist-service/activities/search/activities", ["startDate": from, "endDate": to, "limit": "99", "start": "0"], person: person).map { SeriesGarmin.activities($0) }
    }
}

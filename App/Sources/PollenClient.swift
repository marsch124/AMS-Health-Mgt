import Foundation
import HealthCore

/// Fetches the public pollen forecast for Norrköping. Sends nothing about the user (no ids, generic User-Agent), at most once
/// per 6 hours, raw answers kept as files in Caches; never in a test or picture run. Every failure is a silent state.
@MainActor final class PollenClient: ObservableObject {
    @Published private(set) var state: PollenState = .nothing
    @Published private(set) var fetched: Date?
    private(set) var types: [PollenType] = []
    private(set) var levels: [PollenLevelDefinition] = PollenRules.publishedLevels
    private static let maxAge: TimeInterval = 6 * 3600
    private static var offline: Bool { RunMode.isUITest || RunMode.value("look") != nil || ProcessInfo.processInfo.arguments.contains("-sample") }

    private static var folder: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("Pollen", isDirectory: true)
    }
    nonisolated private static let names = ["forecast.json", "types.json", "levels.json"]

    private static func today() -> String { PollenRules.fetchedWord(Date()).prefix(10).description }

    func load() async {
        if Self.offline { return }
        let folder = Self.folder
        let day = Self.today()
        let cached = await Task.detached { Self.readCache(folder) }.value
        apply(cached.forecast, cached.types, cached.levels, cached.date, day)
        if let d = cached.date, Date().timeIntervalSince(d) < Self.maxAge, cached.forecast != nil { return }
        let fresh = await Task.detached { await Self.fetchAll() }.value
        guard let f = fresh.0, let t = fresh.1, let l = fresh.2 else { return }   // offline: keep the cached one
        Self.writeCache(folder, f, t, l)
        let now = Date()
        apply(f, t, l, now, day)
    }

    private func apply(_ f: Data?, _ t: Data?, _ l: Data?, _ date: Date?, _ day: String) {
        guard let f else { return }
        types = t.map(PollenRules.decodeTypes) ?? []
        levels = l.map(PollenRules.decodeLevels) ?? PollenRules.publishedLevels
        state = PollenRules.state(PollenRules.decodeForecast(f), types: types, levels: levels, day: day)
        fetched = date
    }

    nonisolated private static func readCache(_ folder: URL?) -> (forecast: Data?, types: Data?, levels: Data?, date: Date?) {
        guard let folder else { return (nil, nil, nil, nil) }
        let urls = names.map { folder.appendingPathComponent($0) }
        let date = (try? FileManager.default.attributesOfItem(atPath: urls[0].path))?[.modificationDate] as? Date
        return (try? Data(contentsOf: urls[0]), try? Data(contentsOf: urls[1]), try? Data(contentsOf: urls[2]), date)
    }

    nonisolated private static func writeCache(_ folder: URL?, _ f: Data, _ t: Data, _ l: Data) {
        guard let folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (n, d) in zip(names, [f, t, l]) { try? d.write(to: folder.appendingPathComponent(n), options: .atomic) }
    }

    nonisolated private static func get(_ url: URL) async -> Data? {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 10; c.timeoutIntervalForResource = 10
        c.httpCookieStorage = nil; c.urlCredentialStorage = nil; c.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0", "Accept": "application/json"]
        var r = URLRequest(url: url); r.timeoutInterval = 10
        let session = URLSession(configuration: c)
        defer { session.finishTasksAndInvalidate() }
        guard let (d, resp) = try? await session.data(for: r), (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return d
    }

    nonisolated private static func fetchAll() async -> (Data?, Data?, Data?) {
        async let f = get(PollenRules.forecastURL), t = get(PollenRules.typesURL), l = get(PollenRules.levelsURL)
        let (fd, td, ld) = await (f, t, l)
        // Keep an answer only if it decodes.
        guard let fd, PollenRules.decodeForecast(fd) != nil, let td, !PollenRules.decodeTypes(td).isEmpty, let ld else { return (nil, nil, nil) }
        return (fd, td, ld)
    }
}

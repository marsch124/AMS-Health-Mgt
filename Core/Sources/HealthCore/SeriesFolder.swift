import Foundation

/// Which ONE source each measure of each person is read from. Synced in the app's own folder so the Mac sees the iPhone's choice.
public struct SeriesChoices: Codable, Equatable {
    public struct Entry: Codable, Equatable {
        public var source: String
        public var at: Date
        public init(source: String, at: Date) { self.source = source; self.at = at }
        enum CodingKeys: String, CodingKey { case source, at }
        public init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); source = try c.get(.source, ""); at = try c.get(.at, .distantPast) }
    }
    /// "personID|kind" → the chosen source.
    public var entries: [String: Entry] = [:]
    public init() {}
    enum CodingKeys: String, CodingKey { case entries }
    public init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); entries = try c.get(.entries, [:]) }

    static func key(_ person: String, _ kind: MeasureKind) -> String { "\(person)|\(kind.rawValue)" }
    public func chosen(person: String, kind: MeasureKind) -> String? { entries[Self.key(person, kind)]?.source }
    public mutating func choose(_ source: String, person: String, kind: MeasureKind, at: Date = Date()) {
        entries[Self.key(person, kind)] = Entry(source: source, at: at)
    }
    public static func merged(_ a: SeriesChoices, _ b: SeriesChoices) -> SeriesChoices {
        var out = a
        for (k, e) in b.entries where (out.entries[k]?.at ?? .distantPast) <= e.at { out.entries[k] = e }
        return out
    }
}

/// The training sessions held for one person (Garmin), for "Träning 72 timmar före provet".
public struct TrainingLog: Codable, Equatable {
    public var person: String
    public var sessions: [TrainingSession]
    public var coveredTo: String
    public init(person: String, sessions: [TrainingSession] = [], coveredTo: String = "") { self.person = person; self.sessions = sessions; self.coveredTo = coveredTo }
    enum CodingKeys: String, CodingKey { case person, sessions, coveredTo }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        person = try c.get(.person, ""); sessions = try c.get(.sessions, []); coveredTo = try c.get(.coveredTo, "")
    }
    public static func merged(_ a: TrainingLog, _ b: TrainingLog) -> TrainingLog {
        var byID: [String: TrainingSession] = [:]
        for s in a.sessions + b.sessions { byID[s.id] = s }
        return TrainingLog(person: a.person, sessions: byID.values.sorted { ($0.day, $0.start) < ($1.day, $1.start) }, coveredTo: max(a.coveredTo, b.coveredTo))
    }
}

/// The small files in `<app folder>/Serier/`. Every save reads what is on disk first and merges (newest write per day wins),
/// so an iPhone and a Mac writing at the same moment lose nothing.
public struct SeriesFolder {
    public let url: URL
    public init(home: URL) {
        url = home.appendingPathComponent("Serier", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private static func safe(_ s: String) -> String { String(s.unicodeScalars.map { $0.isASCII && ($0.properties.isAlphabetic || $0.properties.numericType != nil || $0 == "_" || $0 == "-") ? Character($0) : "_" }) }
    /// Every file of one person (series, training, and iCloud's stand-ins for files not downloaded yet) — for erasing.
    public func files(of person: String) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.filter { Erase.isSeriesFile($0, safeID: Self.safe(person)) }.map { url.appendingPathComponent($0) }
    }

    /// Removes those files (coordinated, so another device's write is not torn). Returns how many went.
    @discardableResult
    public func remove(person: String) -> Int {
        var n = 0
        for f in files(of: person) {
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: f, options: .forDeleting, error: &err) { u in
                if (try? FileManager.default.removeItem(at: u)) != nil { n += 1 }
            }
        }
        return n
    }

    public func fileURL(person: String, kind: String, source: String) -> URL {
        url.appendingPathComponent("\(Self.safe(person))__\(Self.safe(kind))__\(SeriesSource.slug(source)).json")
    }
    private var choicesURL: URL { url.appendingPathComponent("Val.json") }
    private func trainingURL(_ person: String) -> URL { url.appendingPathComponent("\(Self.safe(person))__pass__garmin.json") }

    private func read(_ u: URL) -> Data? {
        var out: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: u, options: [], error: &err) { out = try? Data(contentsOf: $0) }
        return out
    }
    private func write(_ data: Data, to u: URL) -> Bool {
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: u, options: .forMerging, error: &err) { t in
            do { try data.write(to: t, options: .atomic); ok = true } catch { ok = false }
        }
        return ok && err == nil
    }

    /// What is on disk before a save. A file that is there but cannot be read or understood (not downloaded yet,
    /// evicted by iCloud, an I/O error, a newer format) is never written over (M2): the save waits for the next fetch.
    enum OnDisk<T> { case none, value(T), unreadable }
    func onDisk<T: Decodable>(_ u: URL, as: T.Type) -> OnDisk<T> {
        let fm = FileManager.default
        let placeholder = u.deletingLastPathComponent().appendingPathComponent("." + u.lastPathComponent + ".icloud")
        if fm.fileExists(atPath: placeholder.path) {
            try? fm.startDownloadingUbiquitousItem(at: u)
            return .unreadable
        }
        guard fm.fileExists(atPath: u.path) else { return .none }
        guard let raw = read(u), let v = try? JSONDecoder.app.decode(T.self, from: raw) else { return .unreadable }
        return .value(v)
    }

    public func load(person: String, kind: String, source: String) -> Series? {
        read(fileURL(person: person, kind: kind, source: source)).flatMap { try? JSONDecoder.app.decode(Series.self, from: $0) }
    }

    /// Every series in the folder. Files iCloud has not downloaded yet are asked for (they appear on the next call).
    public func all() -> [Series] {
        let names = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        var out: [Series] = []
        for u in names {
            let n = u.lastPathComponent
            if n.hasPrefix("."), n.hasSuffix(".icloud") {
                try? FileManager.default.startDownloadingUbiquitousItem(at: url.appendingPathComponent(String(n.dropFirst().dropLast(7))))
                continue
            }
            guard u.pathExtension == "json", n.contains("__"), !n.contains("__pass__"), let raw = read(u), let s = try? JSONDecoder.app.decode(Series.self, from: raw),
                  !s.person.isEmpty, !s.kind.isEmpty else { continue }
            out.append(s)
        }
        return out.sorted { $0.id < $1.id }
    }

    /// Saves a series merged with what is on disk. Returns what is now held.
    @discardableResult
    public func save(_ s: Series) -> Series {
        let u = fileURL(person: s.person, kind: s.kind, source: s.source)
        let merged: Series
        switch onDisk(u, as: Series.self) {
        case .unreadable: return s
        case .none: merged = s
        case .value(let have): merged = Series.merged(have, s)
        }
        if let raw = try? JSONEncoder.line.encode(merged) { _ = write(raw, to: u) }
        return merged
    }

    public func loadChoices() -> SeriesChoices { read(choicesURL).flatMap { try? JSONDecoder.app.decode(SeriesChoices.self, from: $0) } ?? SeriesChoices() }
    @discardableResult
    public func save(_ c: SeriesChoices) -> SeriesChoices {
        let merged: SeriesChoices
        switch onDisk(choicesURL, as: SeriesChoices.self) {
        case .unreadable: return c
        case .none: merged = c
        case .value(let have): merged = SeriesChoices.merged(have, c)
        }
        if let raw = try? JSONEncoder.line.encode(merged) { _ = write(raw, to: choicesURL) }
        return merged
    }

    public func loadTraining(person: String) -> TrainingLog? { read(trainingURL(person)).flatMap { try? JSONDecoder.app.decode(TrainingLog.self, from: $0) } }
    @discardableResult
    public func save(_ t: TrainingLog) -> TrainingLog {
        let merged: TrainingLog
        switch onDisk(trainingURL(t.person), as: TrainingLog.self) {
        case .unreadable: return t
        case .none: merged = t
        case .value(let have): merged = TrainingLog.merged(have, t)
        }
        if let raw = try? JSONEncoder.line.encode(merged) { _ = write(raw, to: trainingURL(t.person)) }
        return merged
    }
}

// MARK: - Invented series for tests and guide pictures

public enum SeriesSample {
    /// Deterministic: the same values every run (a formula of the day's number, no random seed, no clock except the end day).
    public static func make(today: String = Day.today) -> (series: [Series], training: [TrainingLog]) {
        guard let end = SeriesDay.number(today) else { return ([], []) }
        let stamp = Date(timeIntervalSince1970: 1_790_000_000)
        func wave(_ i: Int, _ period: Double, _ amp: Double, _ phase: Double = 0) -> Double { sin(Double(i) / period * 2 * .pi + phase) * amp }
        func noise(_ i: Int, _ salt: Int) -> Double { Double(((i &* 7919 &+ salt &* 104729) % 1000 + 1000) % 1000) / 1000 - 0.5 }
        struct Plan { var kind: MeasureKind; var source: String; var every: Int; var value: (Int, Int) -> Double }   // (days back, index) → value
        var out: [Series] = []
        var logs: [TrainingLog] = []
        for (pi, person) in [Sample.erik, Sample.maria].enumerated() {
            let p = Double(pi)
            let plans: [Plan] = [
                Plan(kind: .restingPulse, source: SeriesSource.garmin, every: 1) { back, i in (46 + p * 9 + Double(back) / 365 * 3 + wave(i, 90, 1.5) + noise(i, 1) * 2).rounded() },
                Plan(kind: .hrv, source: SeriesSource.garmin, every: 1) { back, i in (58 - p * 14 - Double(back) / 365 * 4 + wave(i, 60, 5) + noise(i, 2) * 10).rounded() },
                Plan(kind: .vo2max, source: SeriesSource.garmin, every: 6) { back, i in ((53 - p * 8 - Double(back) / 365 * 1.5 + noise(i, 3) * 0.8) * 10).rounded() / 10 },
                Plan(kind: .sleepHours, source: SeriesSource.garmin, every: 1) { back, i in ((7.1 - p * 0.3 + wave(i, 30, 0.3) + noise(i, 7) * 1.2) * 10).rounded() / 10 },
                Plan(kind: .weight, source: SeriesSource.apple, every: 3) { back, i in ((78.1 - p * 14 + Double(back) / 365 * 0.6 + wave(i, 50, 0.4) + noise(i, 4) * 0.3) * 10).rounded() / 10 },
                Plan(kind: .systolic, source: SeriesSource.apple, every: 11) { back, i in (121 + p * 1 + Double(back) / 365 * 2 + noise(i, 5) * 8).rounded() },
                Plan(kind: .diastolic, source: SeriesSource.apple, every: 11) { back, i in (76 + Double(back) / 365 * 1 + noise(i, 6) * 6).rounded() },
            ]
            for plan in plans {
                var pts: [SeriesPoint] = []
                var back = 800
                while back >= 0 {
                    if back % plan.every == 0 { pts.append(SeriesPoint(day: SeriesDay.text(end - back), value: plan.value(back, 800 - back), at: stamp)) }
                    back -= 1
                }
                out.append(Series(person: person, kind: plan.kind.rawValue, source: plan.source, points: pts, coveredFrom: SeriesDay.text(end - 800), coveredTo: today, fetchedAt: stamp))
            }
            // A few sessions a week, the same pattern every run.
            var sessions: [TrainingSession] = []
            for back in stride(from: 120, through: 0, by: -1) where (back * 5 + pi) % 7 < 3 {
                sessions.append(TrainingSession(id: "s_\(person)_\(back)", day: SeriesDay.text(end - back), start: "07:30", minutes: Double(40 + (back * 13) % 70)))
            }
            logs.append(TrainingLog(person: person, sessions: sessions, coveredTo: today))
        }
        return (out, logs)
    }
}

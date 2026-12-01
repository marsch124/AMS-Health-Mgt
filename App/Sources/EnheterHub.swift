import Foundation
import SwiftUI
import HealthCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Everything about device series in one place: what is held, which ONE source each measure is read from, and the fetching
/// (Garmin on any device, Apple Health on the iPhone). Series live as small files in `<app folder>/Serier/` — never in health.json.
/// A `-sample` test run holds invented series in memory only and fetches nothing.
@MainActor
final class EnheterHub: ObservableObject {
    static let shared = EnheterHub()

    @Published private(set) var series: [Series] = []
    @Published private(set) var choices = SeriesChoices()
    @Published private(set) var training: [String: TrainingLog] = [:]
    /// A plain line per person about the last fetch.
    @Published private(set) var status: [String: String] = [:]
    @Published private(set) var busy: Set<String> = []
    @Published private(set) var appleLine: String?

    private weak var store: Store?
    private var folder: SeriesFolder?
    private var isSample = false
    private var attached = false
    private var lastAuto: Date?

    /// Called once from the app's start (and by every screen of this part, harmlessly again).
    func attach(_ store: Store) {
        guard !attached else { return }
        attached = true
        self.store = store
        let args = ProcessInfo.processInfo.arguments
        if store.isTestRun {
            guard args.contains("-sample") else { return }
            isSample = true
            let s = SeriesSample.make()
            series = s.series
            training = Dictionary(uniqueKeysWithValues: s.training.map { ($0.person, $0) })
            return
        }
        folder = SeriesFolder(home: store.home)
        reload()
        #if canImport(UIKit)
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.appOpened() } }
        #elseif canImport(AppKit)
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.appOpened() } }
        #endif
        appOpened()
    }

    /// Reads the folder again (another device may have written a series through iCloud).
    func reload() {
        guard let folder else { return }
        var t: [String: TrainingLog] = [:]
        for p in store?.data.livePeople ?? [] { if let log = folder.loadTraining(person: p.id) { t[p.id] = log } }
        apply(series: folder.all(), choices: folder.loadChoices(), training: t)
    }

    /// The same reading, off the main thread: Settings asks for it while the page is being scrolled, and the files can be in iCloud.
    func reloadInBackground() async {
        guard let folder else { return }
        let people = store?.data.livePeople.map(\.id) ?? []
        let read = await Task.detached(priority: .userInitiated) { () -> ([Series], SeriesChoices, [String: TrainingLog]) in
            var t: [String: TrainingLog] = [:]
            for id in people { if let log = folder.loadTraining(person: id) { t[id] = log } }
            return (folder.all(), folder.loadChoices(), t)
        }.value
        apply(series: read.0, choices: read.1, training: read.2)
    }

    /// Only what really differs is set: an unchanged folder re-draws nothing.
    private func apply(series s: [Series], choices c: SeriesChoices, training t: [String: TrainingLog]) {
        if series != s { series = s }
        if choices != c { choices = c }
        if training != t { training = t }
        let line = HealthKitReader.shortHistoryLine(s.filter { $0.person == store?.device.operatorID })
        if appleLine != line { appleLine = line }
    }

    /// Refresh when the app opens (and when it comes back to the front), at most every half hour.
    func appOpened() {
        reload()
        if let last = lastAuto, Date().timeIntervalSince(last) < 30 * 60 { return }
        lastAuto = Date()
        Task { await refreshAll(manual: false) }
    }

    // MARK: Asking what is held

    func held(person: String, kind: MeasureKind, source: String) -> Series? { series.first { $0.person == person && $0.kind == kind.rawValue && $0.source == source } }
    func heldSeries(person: String) -> [Series] { series.filter { $0.person == person && !$0.isEmpty }.sorted { ($0.kind, $0.source) < ($1.kind, $1.source) } }
    func hasGarminKey(_ person: String) -> Bool { GarminKeys.isSaved(person: person) }

    /// The ONE source a measure is read from: the person's choice, else Garmin (with a key or Garmin values held) or Apple Hälsa.
    func source(person: String, kind: MeasureKind) -> String {
        if let c = choices.chosen(person: person, kind: kind) { return c }
        let fromGarmin = series.contains { $0.person == person && $0.kind == kind.rawValue && $0.source == SeriesSource.garmin && !$0.isEmpty }
        return SeriesChoice.defaultSource(kind: kind, hasGarminKey: hasGarminKey(person), heldFromGarmin: fromGarmin)
    }
    func choose(_ source: String, person: String, kinds: [MeasureKind]) {
        guard !isSample else { return }
        for k in kinds { choices.choose(source, person: person, kind: k) }
        if let folder { choices = folder.save(choices) }
    }
    func chosenSeries(person: String, kinds: [MeasureKind]) -> [Series] {
        kinds.compactMap { held(person: person, kind: $0, source: source(person: person, kind: $0)) }
    }

    /// The lines of a card for one person: the chosen device source, and what was typed — each its own line.
    /// Sinne (0.8): sleep hours from the chosen device series and typed values.
    func sleepLines(person: String, data: AppData) -> [TrendLine] {
        let typed = data.measurements.filter { $0.meta.personID == person }
        return Trend.lines(kind: .sleepHours, measurements: typed, series: chosenSeries(person: person, kinds: [.sleepHours]))
    }

    func lines(_ card: Trend.Card, person: String, data: AppData) -> [TrendLine] {
        let typed = data.measurements.filter { $0.meta.personID == person }
        let chosen = chosenSeries(person: person, kinds: card.kinds)
        if card == .bloodPressure {
            return Trend.pressureLines(measurements: typed, systolic: chosen.filter { $0.kind == MeasureKind.systolic.rawValue }, diastolic: chosen.filter { $0.kind == MeasureKind.diastolic.rawValue })
        }
        return Trend.lines(kind: card.kinds[0], measurements: typed, series: chosen)
    }

    /// The one sentence for a card and a person, or nil when nothing is held.
    func summary(_ card: Trend.Card, person: String, data: AppData) -> String? {
        Trend.primary(lines(card, person: person, data: data)).flatMap { Trend.summary(card: card, line: $0, today: Day.today) }
    }

    /// For the band of "Livslängd" / the card "Kondition och kropp": "Vilopuls 46 · Vikt 78,4 kg" (the figures of the cards that have one).
    func figureLine(person: String, data: AppData) -> String {
        var parts: [String] = []
        for card in [Trend.Card.restingPulse, .weight, .bloodPressure] {
            guard let p = Trend.primary(lines(card, person: person, data: data)), let v = p.last else { continue }
            let f = card == .bloodPressure ? "\(Trend.figure(v.value, decimals: 0))/\(Trend.figure(v.value2 ?? 0, decimals: 0))" : Trend.figure(v.value, decimals: card.decimals)
            parts.append("\(card.name) \(f)")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Hooks for the quarterly form (suggestions the person confirms)

    func sleepHoursSuggestion(person: String, day: String = Day.today) -> Double? { SeriesPrefill.sleepHours(held(person: person, kind: .sleepHours, source: SeriesSource.garmin), endingOn: day) }
    func trainingMinutesPerWeekSuggestion(person: String, day: String = Day.today) -> Int? { SeriesPrefill.trainingMinutesPerWeek(training[person], endingOn: day) }
    /// "Träning 72 timmar före provet: 2 pass, 3 tim 10 min" for a blood draw, or nil when no Garmin sessions are held.
    func trainingBefore(person: String, drawDay: String, drawTime: String = "") -> String? { TrainingBefore.summary(sessions: training[person]?.sessions ?? [], drawDay: drawDay, drawTime: drawTime) }

    // MARK: Fetching

    func isBusy(_ person: String) -> Bool { busy.contains(person) }

    func refreshAll(manual: Bool) async {
        guard let store, !isSample, folder != nil else { return }
        for p in store.data.livePeople {
            if hasGarminKey(p.id) { await fetchGarmin(person: p.id, force: manual) }
        }
        if HealthKitReader.isAvailable, appleOn(store.device.operatorID) { await readApple(person: store.device.operatorID, full: false) }
        reload()
    }

    /// "Testa": does Garmin accept this person's key?
    func testKey(person: String) async -> String {
        do { try await GarminClient.shared.check(person: person); return "Garmin tog emot nyckeln." }
        catch let f as GarminFailure { return f.words }
        catch { return GarminFailure.other.words }
    }

    private func pause() async { try? await Task.sleep(nanoseconds: 400_000_000) }

    /// Garmin for one person: resting pulse, overnight HRV, sleep, weight and VO2max/sessions — a day range per call, a pause between
    /// calls, each piece saved at once, and only the days not held yet (the last three are always asked for again).
    func fetchGarmin(person: String, force: Bool) async {
        guard let folder, !busy.contains(person) else { return }
        if !force, let at = held(person: person, kind: .restingPulse, source: SeriesSource.garmin)?.fetchedAt, Date().timeIntervalSince(at) < 30 * 60 { return }
        busy.insert(person)
        defer { busy.remove(person); reload() }
        let today = Day.today
        typealias Fetch = (String, String) async throws -> [String: Double]?
        let c = GarminClient.shared
        let plans: [(MeasureKind, Int, Fetch)] = [
            (.restingPulse, 84, { try await c.resting(person: person, from: $0, to: $1) }),
            (.hrv, 31, { try await c.hrv(person: person, from: $0, to: $1) }),
            (.sleepHours, 31, { try await c.sleep(person: person, from: $0, to: $1) }),
            (.weight, 90, { try await c.weight(person: person, from: $0, to: $1) }),
        ]
        var failure: String?
        var fetchedDays = 0
        do {
            for (kind, size, fetch) in plans {
                var s = folder.load(person: person, kind: kind.rawValue, source: SeriesSource.garmin) ?? Series(person: person, kind: kind.rawValue, source: SeriesSource.garmin)
                for piece in SeriesPlan.pieces(coveredTo: s.coveredTo, today: today, piece: size) {
                    guard let values = try await fetch(piece.from, piece.to) else { break }
                    s.write(values, at: Date(), covering: piece.from, to: piece.to)
                    s = folder.save(s)
                    fetchedDays += values.count
                    await pause()
                }
            }
            // VO2max and the sessions come from the same list of activities.
            var vo2 = folder.load(person: person, kind: MeasureKind.vo2max.rawValue, source: SeriesSource.garmin) ?? Series(person: person, kind: MeasureKind.vo2max.rawValue, source: SeriesSource.garmin)
            var log = folder.loadTraining(person: person) ?? TrainingLog(person: person)
            for piece in SeriesPlan.pieces(coveredTo: vo2.coveredTo, today: today, piece: 31) {
                guard let a = try await c.activities(person: person, from: piece.from, to: piece.to) else { break }
                vo2.write(a.vo2max, at: Date(), covering: piece.from, to: piece.to)
                vo2 = folder.save(vo2)
                log.sessions += a.sessions
                log.coveredTo = piece.to
                log = folder.save(log)
                fetchedDays += a.vo2max.count
                await pause()
            }
        } catch let f as GarminFailure { failure = f.words } catch { failure = GarminFailure.other.words }
        if let failure { status[person] = "Garmin: \(failure)" }
        else { status[person] = "Garmin hämtades \(Self.stamp()). \(fetchedDays) nya eller uppdaterade dagar." }
    }

    // MARK: Apple Hälsa (this iPhone's own person)

    func appleOn(_ person: String) -> Bool { store?.defaults.bool(forKey: "healthKitOn-" + person) ?? false }
    func setApple(_ on: Bool, person: String) async {
        store?.defaults.set(on, forKey: "healthKitOn-" + person)
        objectWillChange.send()
        if on {
            _ = await HealthKitReader.askPermission()
            await readApple(person: person, full: true)
        }
    }

    /// Reads Health: the whole history the first time (ten years), later only the days since the last read (minus a few).
    func readApple(person: String, full: Bool) async {
        guard let folder, HealthKitReader.isAvailable, !busy.contains(person) else { return }
        busy.insert(person)
        defer { busy.remove(person); reload() }
        let today = Day.today
        let covered = full ? "" : (held(person: person, kind: .restingPulse, source: SeriesSource.apple)?.coveredTo ?? "")
        let from = covered.isEmpty ? (SeriesDay.adding(today, days: -3650) ?? today) : (SeriesDay.adding(covered, days: -SeriesPlan.overlapDays) ?? today)
        let result = await HealthKitReader.read(from: from, to: today)
        let now = Date()
        var n = 0
        for kind in [MeasureKind.restingPulse, .vo2max, .hrv, .weight, .systolic, .diastolic] {
            var s = folder.load(person: person, kind: kind.rawValue, source: SeriesSource.apple) ?? Series(person: person, kind: kind.rawValue, source: SeriesSource.apple)
            s.write(result[kind] ?? [:], at: now, covering: from, to: today)
            folder.save(s)
            n += result[kind]?.count ?? 0
        }
        status[person] = "Apple Hälsa lästes \(Self.stamp()). \(n) dagar."
    }

    static func stamp() -> String { Day.today + " " + Date().formatted(date: .omitted, time: .shortened) }

    /// "Vilopuls 731 dagar" lines for the settings page.
    func holdings(person: String) -> [String] {
        heldSeries(person: person).compactMap { s in
            guard let k = s.measureKind else { return nil }
            return "\(s.source) · \(k.name): \(s.days) dagar"
        }
    }
    func lastFetched(person: String) -> Date? { series.filter { $0.person == person }.compactMap(\.fetchedAt).max() }
}

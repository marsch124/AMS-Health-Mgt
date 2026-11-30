import Foundation
import HealthCore
#if canImport(HealthKit)
import HealthKit
#endif

/// Apple Health, read only — nothing is ever written to it. Only on iPhone and iPad: the Mac has no Health data, so the
/// iPhone reads and the Mac sees the values through the app's own iCloud folder (HKHealthStore.isHealthDataAvailable() is false there).
/// Values come as one per day. They belong to the person who uses this iPhone (`store.device.operatorID`).
enum HealthKitReader {
    /// Said in words BEFORE Apple's permission sheet.
    static let beforeAsking = "För att visa flera års historik behöver appen få läsa \"Alla data\" i Apples ruta (iOS 27 kan erbjuda \"Senaste 30 dagarna\" – då blir historiken kort). Appen läser bara och skriver ingenting till Apple Hälsa."

    static var isAvailable: Bool {
        #if canImport(HealthKit)
        return HKHealthStore.isHealthDataAvailable()
        #else
        return false
        #endif
    }

    /// A plain line when the history looks short — nil when it looks long enough (or nothing is held at all).
    static func shortHistoryLine(_ held: [Series]) -> String? {
        let apple = held.filter { $0.source == SeriesSource.apple && !$0.isEmpty }
        guard let first = apple.compactMap(\.firstDay).min(), let last = apple.compactMap(\.lastDay).max(), let span = SeriesDay.between(first, last) else { return nil }
        return span < 365 ? "Historiken från Apple Hälsa är kort (\(span + 1) dagar). Om du bara tillät de senaste 30 dagarna: ändra i Inställningar › Hälsa › Dataåtkomst och enheter › AMS Health Mgt, och tryck sedan Läs in igen." : nil
    }

    #if canImport(HealthKit)
    private static let store = HKHealthStore()

    private struct Spec { let kind: MeasureKind; let id: HKQuantityTypeIdentifier; let unit: HKUnit }
    private static var specs: [Spec] {
        [Spec(kind: .restingPulse, id: .restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute())),
         Spec(kind: .vo2max, id: .vo2Max, unit: HKUnit(from: "mL/(kg*min)")),
         Spec(kind: .hrv, id: .heartRateVariabilitySDNN, unit: .secondUnit(with: .milli)),
         Spec(kind: .weight, id: .bodyMass, unit: .gramUnit(with: .kilo)),
         Spec(kind: .systolic, id: .bloodPressureSystolic, unit: .millimeterOfMercury()),
         Spec(kind: .diastolic, id: .bloodPressureDiastolic, unit: .millimeterOfMercury())]
    }

    /// Apple's permission sheet (read only). Whether the person said yes cannot be told — a denied read just returns nothing.
    static func askPermission() async -> Bool {
        guard isAvailable else { return false }
        let types = Set(specs.compactMap { HKObjectType.quantityType(forIdentifier: $0.id) })
        return await withCheckedContinuation { c in
            store.requestAuthorization(toShare: [], read: types) { ok, _ in c.resume(returning: ok) }
        }
    }

    /// Daily values from `from` (a day) to today, per measure. Only days that have a value are returned.
    static func read(from: String, to: String) async -> [MeasureKind: [String: Double]] {
        guard isAvailable, let start = Day.date(from) else { return [:] }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Stockholm") ?? .current
        var out: [MeasureKind: [String: Double]] = [:]
        for spec in specs {
            guard let type = HKObjectType.quantityType(forIdentifier: spec.id) else { continue }
            let values: [String: Double] = await withCheckedContinuation { c in
                let q = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: HKQuery.predicateForSamples(withStart: start, end: nil, options: []),
                                                    options: .discreteAverage, anchorDate: cal.startOfDay(for: start), intervalComponents: DateComponents(day: 1))
                q.initialResultsHandler = { _, results, _ in
                    var day: [String: Double] = [:]
                    results?.enumerateStatistics(from: start, to: Date()) { stat, _ in
                        guard let avg = stat.averageQuantity()?.doubleValue(for: spec.unit), avg.isFinite, avg > 0 else { return }
                        let v = spec.kind == .weight ? (avg * 10).rounded() / 10 : spec.kind == .vo2max ? (avg * 10).rounded() / 10 : avg.rounded()
                        day[Day.text(stat.startDate)] = v
                    }
                    c.resume(returning: day)
                }
                store.execute(q)
            }
            if !values.isEmpty { out[spec.kind] = values }
        }
        return out
    }
    #else
    static func askPermission() async -> Bool { false }
    static func read(from: String, to: String) async -> [MeasureKind: [String: Double]] { [:] }
    #endif
}

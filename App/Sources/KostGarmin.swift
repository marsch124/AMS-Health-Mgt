import Foundation
import HealthCore

// 1.2 Kost (lane "foto") — Garmin water per day for the page's "Vikt och vatten" line.
// Read with the same Personal API pass and key as the other Garmin series (GarminClient). Hydration only:
//   GET /usersummary-service/stats/hydration/daily/{from}/{to} -> [{ calendarDate, valueInML, goalInML, ... }]
//   (shape taken from the owner's AMS-Garmin-MCP, SPEC.md "New in 1.4.0"; an empty list = nothing logged).
// Garmin's food log (/nutrition-service/food/logs/{day}) is NOT read: its reply shape is not documented here, and Kost
// never counts calories anyway. Never called in a test run, never on the main thread, and nothing is shown without a key.

struct KostWaterDay: Equatable {
    let day: String
    let ml: Int
    let goalMl: Int?
}

enum KostGarmin {
    /// Pure: the reply as water days (newest first); rows without a valid day or with 0 ml are left out.
    static func waterDays(_ json: Any?) -> [KostWaterDay] {
        let rows: [[String: Any]] = (json as? [[String: Any]]) ?? ((json as? [String: Any])?["hydration"] as? [[String: Any]]) ?? []
        func num(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap(Double.init) }
        var out: [KostWaterDay] = []
        for r in rows {
            guard let d = r["calendarDate"] as? String, Day.isExact(d), let v = num(r["valueInML"]), v > 0 else { continue }
            let g = num(r["goalInML"]).flatMap { $0 > 0 ? Int($0.rounded()) : nil }
            out.append(KostWaterDay(day: d, ml: Int(v.rounded()), goalMl: g))
        }
        return out.sorted { $0.day > $1.day }
    }

    /// The last `days` days of water for one person; [] without a Garmin key, in a test run, offline or when nothing is logged.
    static func water(person: String, days: Int = 7) async -> [KostWaterDay] {
        guard !RunMode.isUITest, GarminKeys.isSaved(person: person) else { return [] }
        let to = Day.today
        guard let from = Day.adding(to, days: -(days - 1)) else { return [] }
        let json = try? await GarminClient.shared.get("/usersummary-service/stats/hydration/daily/\(from)/\(to)", person: person)
        return waterDays(json ?? nil)
    }

    /// "Vatten idag 1 800 ml (mål 2 500 ml)" — the newest day with water, said with its day when it is not today. Nil = say nothing.
    static func line(_ days: [KostWaterDay]) -> String? {
        guard let d = days.first else { return nil }
        let amount = Sv.text(Double(d.ml), decimals: 0) + " ml"
        let goal = d.goalMl.map { " (mål \(Sv.text(Double($0), decimals: 0)) ml)" } ?? ""
        return (d.day == Day.today ? "Vatten idag " : "Vatten \(d.day) ") + amount + goal
    }
}

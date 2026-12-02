import Foundation

// 1.5.3 Sömn — the Garmin nights handed to the owner's separate app "AMS Magic Morning Routine" as a small file,
// `Health-nights/garmin-nights.json` in the papers folder. Pure: this file only builds the bytes and decides whether to write.
// Contract: {"version":1,"written":ISO8601,"nights":[{"day","minutes","deep","light","rem","awake","bed":"HH:MM","wake":"HH:MM","hrv","resting"}]}
// newest first, the last 30 nights, unknown = null. ONLY stage numbers and times: no notes, no problems, no snoring, nothing else from Sömn.

public enum GarminNightsShare {
    public static let version = 1
    public static let keep = 30
    public static let folder = "Health-nights"
    public static let fileName = "garmin-nights.json"

    /// The bytes of the file for these nights (any order → newest first, at most 30). Nil when there is no night to share.
    public static func encode(_ nights: [SleepNight], written: Date = Date()) -> Data? {
        let chosen = nights.filter { $0.minutes > 0 && Day.isExact($0.day) }.sorted { $0.day > $1.day }.prefix(keep)
        guard !chosen.isEmpty else { return nil }
        func n(_ v: Int?) -> Any { v.map { $0 as Any } ?? NSNull() }
        func t(_ s: String) -> Any { s.isEmpty ? NSNull() : s }
        func d(_ v: Double?) -> Any { v.map { Int($0.rounded()) as Any } ?? NSNull() }
        let rows: [[String: Any]] = chosen.map {
            ["day": $0.day, "minutes": $0.minutes, "deep": n($0.deep), "light": n($0.light), "rem": n($0.rem), "awake": n($0.awake),
             "bed": t($0.bed), "wake": t($0.wake), "hrv": d($0.hrv), "resting": d($0.resting)]
        }
        let iso = ISO8601DateFormatter(); iso.formatOptions = [.withInternetDateTime]
        let root: [String: Any] = ["version": version, "written": iso.string(from: written), "nights": rows]
        return try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    /// What to put in the file now, given what is already there (nil = leave the file exactly as it is):
    /// a file with a higher version is never touched, and a file that has nights is never replaced by an empty list.
    public static func payload(nights: [SleepNight], existing: Data?, written: Date = Date()) -> Data? {
        if let existing, let root = (try? JSONSerialization.jsonObject(with: existing)) as? [String: Any] {
            if let v = (root["version"] as? NSNumber)?.intValue, v > version { return nil }
        }
        return encode(nights, written: written)   // empty → nil, so an empty list never replaces anything
    }
}

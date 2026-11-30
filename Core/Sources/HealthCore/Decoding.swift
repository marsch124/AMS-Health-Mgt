import Foundation

// Every record decodes TOLERANTLY towards what is MISSING: a missing key gets its default and an unknown key is
// ignored — so a newer version never fails to read an older file, and an older device never fails to read a newer one.
// But a key that is THERE with the wrong kind of value makes the record unreadable, and an unreadable record is kept
// exactly as it is in the file (see `lossy`), never replaced by defaults: defaults would be saved back and the real
// content lost (safety review D4).

public extension KeyedDecodingContainer {
    /// The value, or the fallback when the key is missing or null. Throws when the value is of the wrong kind.
    func get<T: Decodable>(_ key: Key, _ fallback: T) throws -> T { try decodeIfPresent(T.self, forKey: key) ?? fallback }
    func opt<T: Decodable>(_ key: Key) throws -> T? { try decodeIfPresent(T.self, forKey: key) }

    /// A list read element by element. What cannot be read is handed back untouched, to be written back as it was.
    /// Throws only when an entry cannot even be KEPT as it is (a number no computer number can hold): then the whole
    /// file counts as damaged and a person decides — the rest of the list is never silently dropped.
    func lossy<T: Decodable>(_ key: Key) throws -> (items: [T], unreadable: [JSONValue]) {
        guard contains(key) else { return ([], []) }
        guard var list = try? nestedUnkeyedContainer(forKey: key) else {
            // The key holds something that is not a list: keep it whole.
            if let raw = try? decode(JSONValue.self, forKey: key), raw != .null { return ([], [raw]) }
            return ([], [])
        }
        var items: [T] = [], bad: [JSONValue] = []
        while !list.isAtEnd {
            let raw = try list.decode(JSONValue.self)
            if raw != .null, let item = raw.decoded(T.self) { items.append(item) } else if raw != .null { bad.append(raw) }
        }
        return (items, bad)
    }
}

/// Any JSON value, kept exactly — for records this version cannot read.
public enum JSONValue: Codable, Equatable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): if v == v.rounded(), abs(v) < 9_007_199_254_740_992 { try c.encode(Int64(v)) } else { try c.encode(v) }
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }
    func decoded<T: Decodable>(_ type: T.Type) -> T? {
        guard let bytes = try? JSONEncoder().encode(self) else { return nil }
        return try? JSONDecoder.app.decode(T.self, from: bytes)
    }
}

public extension Date {
    /// A moment cut to whole milliseconds — what the file holds. Stamps are made with this, so a record read back
    /// from the file is exactly equal to the one in memory.
    var toMillisecond: Date { Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate * 1000).rounded() / 1000) }
    static var stamp: Date { Date().toMillisecond }
}

/// A record that can be merged between devices: the newest change wins, removed ones carry a tombstone.
public protocol Record: Codable, Identifiable, Equatable where ID == String {
    var id: String { get set }
    var meta: Meta { get set }
    /// The Swedish word for this kind of record, for the change log ("Vaccindos", "Blodvärde").
    static var kindName: String { get }
}
public extension Record {
    var isRemoved: Bool { meta.deletedAt != nil }
    var personID: String { meta.personID }
}

/// Newest change per record wins; records only one side knows are kept. Order: a's order, then b's new ones.
/// Two different versions with the very same time are settled the same way on every device (never by which side
/// was given first), so two devices cannot each keep their own.
public func mergeRecords<T: Record>(_ a: [T], _ b: [T]) -> [T] {
    var byID: [String: T] = [:]
    var order: [String] = []
    for r in a { if byID[r.id] == nil { order.append(r.id) }; byID[r.id] = r }
    for r in b {
        if let have = byID[r.id] {
            if r.meta.modifiedAt > have.meta.modifiedAt { byID[r.id] = r }
            else if r.meta.modifiedAt == have.meta.modifiedAt, r != have, tieKey(r) > tieKey(have) { byID[r.id] = r }
        } else { byID[r.id] = r; order.append(r.id) }
    }
    return order.compactMap { byID[$0] }
}
private func tieKey<T: Record>(_ r: T) -> String {
    ((try? JSONEncoder.line.encode(r)).flatMap { String(data: $0, encoding: .utf8) }) ?? r.id
}

public func newID(_ prefix: String) -> String { prefix + "_" + UUID().uuidString.prefix(12).lowercased() }

public extension JSONDecoder {
    /// Reads moments with or without parts of a second (older files have none).
    static let app: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let text = try dec.singleValueContainer().decode(String.self)
            if let v = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return v.toMillisecond }
            if let v = try? Date(text, strategy: Date.ISO8601FormatStyle()) { return v }
            throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "not a moment: \(text)"))
        }
        return d
    }()
}
public extension JSONEncoder {
    private static func moments(_ e: JSONEncoder) {
        e.dateEncodingStrategy = .custom { date, enc in
            var c = enc.singleValueContainer()
            try c.encode(Moment.text(date))
        }
    }
    static let app: JSONEncoder = { let e = JSONEncoder(); moments(e); e.outputFormatting = [.sortedKeys, .prettyPrinted]; return e }()
    /// One line, for the change log.
    static let line: JSONEncoder = { let e = JSONEncoder(); moments(e); e.outputFormatting = [.sortedKeys]; return e }()
}

/// A moment as the file holds it: "2026-11-30T10:00:00.163Z", from WHOLE milliseconds counted by ourselves.
public enum Moment {
    public static func text(_ date: Date) -> String {
        let ms = (date.timeIntervalSince1970 * 1000).rounded()
        let whole = (ms / 1000).rounded(.down)
        let part = Int(ms - whole * 1000)
        let base = Date(timeIntervalSince1970: whole).formatted(Date.ISO8601FormatStyle())      // "…T10:00:00Z"
        return base.dropLast() + "." + String(format: "%03d", part) + "Z"
    }
}

// MARK: - Days as text

/// A day as the papers print it: "2026-11-30". A day nobody remembers exactly may be "2019-06" or "2019".
/// Kept as text so nothing is ever shifted by a time zone.
public enum Day {
    private static let f: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Europe/Stockholm"); return f
    }()
    public static func text(_ date: Date) -> String { f.string(from: date) }
    public static var today: String { text(Date()) }
    /// The first day the text can mean: "2019" → 1 Jan 2019, "2019-06" → 1 Jun 2019.
    public static func date(_ text: String) -> Date? {
        let t = text.trimmingCharacters(in: .whitespaces)
        switch t.count {
        case 10: return f.date(from: t)
        case 7: return f.date(from: t + "-01")
        case 4: return f.date(from: t + "-01-01")
        default: return nil
        }
    }
    /// How exactly the day is known.
    public static func isExact(_ text: String) -> Bool { text.count == 10 && date(text) != nil }
    public static func isValid(_ text: String) -> Bool { date(text) != nil }
    /// Whole days from a to b (b later = positive). Nil when either is unreadable.
    public static func days(from a: String, to b: String) -> Int? {
        guard let x = date(a), let y = date(b) else { return nil }
        // The same zone the days were read in: with the device's own zone a count across a clock change was one day off abroad.
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return cal.dateComponents([.day], from: x, to: y).day
    }
    public static func adding(_ text: String, years: Int = 0, months: Int = 0, days: Int = 0) -> String? {
        guard let d = date(text) else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        guard let out = cal.date(byAdding: DateComponents(year: years, month: months, day: days), to: d) else { return nil }
        return self.text(out)
    }
    /// Age in whole years on a day.
    public static func age(born: String, on day: String) -> Int? {
        guard let b = date(born), let d = date(day) else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return cal.dateComponents([.year], from: b, to: d).year
    }
    /// As shown on screen: "2026-11-30" stays as 1177 prints it; "2019-06" → "juni 2019"; "2019" → "2019".
    public static func shown(_ text: String) -> String {
        guard text.count == 7, let d = date(text) else { return text }
        // The same zone the day was read in — without it a device west of Sweden showed "2019-06" as "maj 2019".
        let m = DateFormatter(); m.locale = Locale(identifier: "sv_SE"); m.timeZone = TimeZone(identifier: "Europe/Stockholm"); m.dateFormat = "LLLL yyyy"
        return m.string(from: d)
    }
}

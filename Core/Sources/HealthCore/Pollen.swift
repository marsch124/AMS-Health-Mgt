import Foundation

// Pollen i Norrköping — the public forecast of Palynologiska laboratoriet, Naturhistoriska riksmuseet (api.pollenrapporten.se v1,
// no key, CC-BY-ND: names, level words and the forecast text are shown UNCHANGED). A level is a published word, never advice.

/// One forecast. Every field is optional on the wire so a changed answer never stops the app.
public struct PollenForecast: Codable, Equatable, Sendable {
    public var startDate: String?
    public var endDate: String?
    public var text: String?
    public var isEndOfSeason: Bool?
    public var levelSeries: [PollenLevelPoint]?
    public init(startDate: String? = nil, endDate: String? = nil, text: String? = nil, isEndOfSeason: Bool? = nil, levelSeries: [PollenLevelPoint]? = nil) {
        self.startDate = startDate; self.endDate = endDate; self.text = text; self.isEndOfSeason = isEndOfSeason; self.levelSeries = levelSeries
    }
}

public struct PollenLevelPoint: Codable, Equatable, Sendable {
    public var pollenId: String?
    public var level: Int?
    /// "2026-08-17T00:00:00"
    public var time: String?
    public init(pollenId: String? = nil, level: Int? = nil, time: String? = nil) { self.pollenId = pollenId; self.level = level; self.time = time }
}

public struct PollenForecastAnswer: Codable, Equatable, Sendable {
    public var items: [PollenForecast]?
    public init(items: [PollenForecast]? = nil) { self.items = items }
}

public struct PollenType: Codable, Equatable, Sendable {
    public var id: String?
    public var name: String?
    public init(id: String? = nil, name: String? = nil) { self.id = id; self.name = name }
}
public struct PollenTypesAnswer: Codable, Equatable, Sendable {
    public var items: [PollenType]?
    public init(items: [PollenType]? = nil) { self.items = items }
}

public struct PollenLevelDefinition: Codable, Equatable, Sendable {
    public var level: Int?
    public var name: String?
    public init(level: Int? = nil, name: String? = nil) { self.level = level; self.name = name }
}
public struct PollenLevelsAnswer: Codable, Equatable, Sendable {
    public var items: [PollenLevelDefinition]?
    public init(items: [PollenLevelDefinition]? = nil) { self.items = items }
}

/// One row of the card: the pollen type as published, its level number and the level's published Swedish word.
public struct PollenLine: Equatable, Sendable {
    public let name: String
    public let level: Int
    public let levelName: String
    public init(name: String, level: Int, levelName: String) { self.name = name; self.level = level; self.levelName = levelName }
}

public enum PollenState: Equatable, Sendable {
    case season([PollenLine], String)
    case outOfSeason(String)
    case nothing
}

public enum PollenRules {
    // Region in ONE place.
    public static let regionID = "2a2a2a2a-2a2a-4a2a-aa2a-2a2a303a3135"
    public static let regionName = "Norrköping"
    public static let heading = "Pollen i Norrköping"
    public static let attribution = "Palynologiska laboratoriet, Naturhistoriska riksmuseet"
    public static let publicPage = URL(string: "https://pollenrapporten.se")!
    public static let maxLevel = 7
    public static let noTextOutOfSeason = "Pollensäsongen är slut för i år."
    public static let noAnswer = "Ingen prognos just nu."

    private static let base = "https://api.pollenrapporten.se/v1"
    public static var forecastURL: URL { URL(string: "\(base)/forecasts?region_id=\(regionID)&current=true")! }
    public static var typesURL: URL { URL(string: "\(base)/pollen-types?limit=100")! }
    public static var levelsURL: URL { URL(string: "\(base)/pollen-level-definitions?limit=100")! }

    /// The level words as published (read 2026-12-01); used only when the definitions call has no answer.
    public static let publishedLevels: [PollenLevelDefinition] = [
        .init(level: 0, name: "Inga halter"), .init(level: 1, name: "Låga"), .init(level: 2, name: "Låga till måttliga"),
        .init(level: 3, name: "Måttliga"), .init(level: 4, name: "Måttliga till höga"), .init(level: 5, name: "Höga"),
        .init(level: 6, name: "Höga till mycket höga"), .init(level: 7, name: "Mycket höga")]

    /// "Source line" time, "2026-12-01 14:05".
    public static func fetchedWord(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(format: "%04d-%02d-%02d %02d:%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    /// The lines of one day ("2026-08-17"): only pollen types that have a level that day, highest first, then by name.
    public static func today(_ forecast: PollenForecast, types: [PollenType], levels: [PollenLevelDefinition] = publishedLevels, day: String) -> [PollenLine] {
        var best: [String: Int] = [:]
        for p in forecast.levelSeries ?? [] {
            guard let id = p.pollenId, let level = p.level, let time = p.time, time.hasPrefix(day) else { continue }
            best[id] = max(best[id] ?? level, level)
        }
        let words = Dictionary(levels.compactMap { d in d.level.flatMap { l in d.name.map { (l, $0) } } }, uniquingKeysWith: { a, _ in a })
        let names = Dictionary(types.compactMap { t in t.id.flatMap { i in t.name.map { (i, $0) } } }, uniquingKeysWith: { a, _ in a })
        return best.compactMap { id, level -> PollenLine? in
            guard let name = names[id], let word = words[level] ?? publishedLevels.first(where: { $0.level == level })?.name else { return nil }
            return PollenLine(name: name, level: level, levelName: word)
        }
        .sorted { $0.level != $1.level ? $0.level > $1.level : $0.name < $1.name }
    }

    public static func state(_ forecast: PollenForecast?, types: [PollenType], levels: [PollenLevelDefinition] = publishedLevels, day: String) -> PollenState {
        guard let f = forecast else { return .nothing }
        let text = (f.text ?? "")
        let lines = today(f, types: types, levels: levels, day: day)
        if f.isEndOfSeason == true || (f.levelSeries ?? []).isEmpty { return .outOfSeason(text) }
        if lines.isEmpty && text.isEmpty { return .nothing }
        return .season(lines, text)
    }

    public static func decodeForecast(_ data: Data) -> PollenForecast? { (try? JSONDecoder().decode(PollenForecastAnswer.self, from: data))?.items?.first }
    public static func decodeTypes(_ data: Data) -> [PollenType] { (try? JSONDecoder().decode(PollenTypesAnswer.self, from: data))?.items ?? [] }
    public static func decodeLevels(_ data: Data) -> [PollenLevelDefinition] {
        let l = (try? JSONDecoder().decode(PollenLevelsAnswer.self, from: data))?.items ?? []
        return l.isEmpty ? publishedLevels : l
    }
}

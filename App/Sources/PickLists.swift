import Foundation
import HealthCore

/// What stands in the lists with a search (`SearchPick.swift`, 1.6.4): the same choices in the same order as the menus they replaced.
/// Data only, so `swift test` checks it (the test target reads this file and SearchPick.swift through links).
enum PickLists {
    /// "Inget besök", "Inget", "Alla": always on top, its value is "".
    static func none(_ word: String) -> PickItem<String> { PickItem(id: "", name: word, pinned: true) }

    /// A chosen value that the list no longer has (removed, or written by a newer version) stays as a line, so Spara never drops it silently.
    static func keeping(_ chosen: String, _ items: [PickItem<String>], word: String? = nil) -> [PickItem<String>] {
        chosen.isEmpty || items.contains { $0.id == chosen } ? items : items + [PickItem(id: chosen, name: word ?? chosen)]
    }

    private static func line(_ parts: [String]) -> String { parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " · ") }

    /// "2026-11-12 · Läkarbesök" with who it was with under it.
    static func visits(_ list: [TimelineEntry], untitled: String? = nil) -> [PickItem<String>] {
        list.map { v in
            let kind = VisitKind.of(v.kind)
            return PickItem(id: v.id, name: Day.shown(v.day) + " · " + (v.title.isEmpty ? untitled ?? kind.word : v.title),
                            detail: line([v.title.isEmpty || kind.key == "annat" ? "" : kind.word, v.contact]))
        }
    }
    static func medicines(_ list: [Medicine]) -> [PickItem<String>] {
        list.map { PickItem(id: $0.id, name: $0.name, detail: line([$0.strength, $0.inUse ? "" : "Används inte nu"])) }
    }
    static func cases(_ list: [Condition]) -> [PickItem<String>] {
        list.map { PickItem(id: $0.id, name: $0.name, detail: line([$0.types.joined(separator: ", "), $0.endDay.isEmpty ? "" : "avslutat " + Day.shown($0.endDay)])) }
    }
    static func contacts(_ list: [Contact]) -> [PickItem<String>] {
        list.map { PickItem(id: $0.id, name: $0.name, detail: line([ContactKind.of($0.kind).word, $0.address]), symbol: ContactKind.of($0.kind).symbol) }
    }
    static func names(_ list: [String]) -> [PickItem<String>] { list.map { PickItem(id: $0, name: $0) } }
    static let visitKinds = VisitKind.all.map { PickItem(id: $0.key, name: $0.word, symbol: $0.symbol) }
    static let zones = BodyZone.all.map { PickItem(id: $0.key, name: $0.fullWord) }

    /// "TBE", without the explanation in brackets.
    static func short(_ disease: String) -> String { disease.components(separatedBy: " (").first ?? disease }
    static func products(_ facts: VaccineFacts) -> [PickItem<String>] {
        facts.products.map { p in
            PickItem(id: p.name, name: p.name, detail: facts.diseases.filter { p.diseases.contains($0.key) }.map { short($0.name) }.joined(separator: ", "))
        }
    }
    static func diseases(_ facts: VaccineFacts) -> [PickItem<String>] { facts.diseases.map { PickItem(id: $0.key, name: $0.name) } }
    /// What the row says: the short names, or nil (then it says "Välj…").
    static func diseaseWords(_ chosen: Set<String>, _ facts: VaccineFacts) -> String? {
        let names = facts.diseases.filter { chosen.contains($0.key) }.map { short($0.name) }
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }
}

extension Set {
    /// One tap in a list where several can be ticked.
    mutating func toggle(_ x: Element) { if contains(x) { remove(x) } else { insert(x) } }
}

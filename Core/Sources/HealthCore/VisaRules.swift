import Foundation

// The rules behind the timeline and the directory ("visa" lane): kinds and their words, planned versus done,
// the year headings with their figures, searching, costs, and which contacts are the same.

/// One kind of visit: its key as stored, its Swedish word and its SF Symbol — one table for the whole app.
public struct VisitKind: Equatable, Identifiable {
    public let key: String, word: String, symbol: String
    public var id: String { key }
    public static let all: [VisitKind] = [
        VisitKind(key: "kiropraktor", word: "Kiropraktor", symbol: "figure.stand"),
        VisitKind(key: "tandlakare", word: "Tandläkare", symbol: "mouth"),
        VisitKind(key: "lakarbesok", word: "Läkarbesök", symbol: "stethoscope"),
        VisitKind(key: "vaccination", word: "Vaccination", symbol: "syringe"),
        VisitKind(key: "samtal", word: "Samtal", symbol: "bubble.left.and.bubble.right"),
        VisitKind(key: "massage", word: "Massage", symbol: "hand.raised"),
        VisitKind(key: "fysioterapi", word: "Fysioterapi", symbol: "figure.strengthtraining.functional"),
        VisitKind(key: "naprapat", word: "Naprapat", symbol: "figure.flexibility"),
        VisitKind(key: "hudlakare", word: "Hudläkare", symbol: "hand.raised"),
        VisitKind(key: "halsokontroll", word: "Hälsokontroll", symbol: "heart.text.square"),
        VisitKind(key: "blodprov", word: "Blodprov", symbol: "drop"),
        VisitKind(key: "fystest", word: "Fystest", symbol: "figure.run"),
        VisitKind(key: "ansiktsbehandling", word: "Ansiktsbehandling", symbol: "face.smiling"),
        VisitKind(key: "kinaterapi", word: "Kinaterapi", symbol: "leaf"),
        VisitKind(key: "webbmote", word: "Webbmöte", symbol: "video"),
        VisitKind(key: "annat", word: "Annat", symbol: "calendar"),
    ]
    /// An unknown key (a newer version wrote it) reads as "Annat" instead of failing.
    public static func of(_ key: String) -> VisitKind { all.first { $0.key == key } ?? all.last! }
}

/// The kinds of place in the directory.
public struct ContactKind: Equatable, Identifiable {
    public let key: String, word: String, symbol: String
    public var id: String { key }
    public static let all: [ContactKind] = [
        ContactKind(key: "vardcentral", word: "Vårdcentral", symbol: "cross.case"),
        ContactKind(key: "tandlakare", word: "Tandläkare", symbol: "mouth"),
        ContactKind(key: "kiropraktor", word: "Kiropraktor", symbol: "figure.stand"),
        ContactKind(key: "labb", word: "Labb", symbol: "testtube.2"),
        ContactKind(key: "vaccination", word: "Vaccinationsmottagning", symbol: "syringe"),
        ContactKind(key: "apotek", word: "Apotek", symbol: "pills"),
        ContactKind(key: "sjukhus", word: "Sjukhus", symbol: "building.2"),
        ContactKind(key: "person", word: "Person", symbol: "person"),
        ContactKind(key: "annat", word: "Annat", symbol: "mappin"),
    ]
    public static func of(_ key: String) -> ContactKind { all.first { $0.key == key } ?? all.last! }
}

/// One year of the timeline with its figures.
public struct VisaYear: Equatable {
    /// "2021" (plain text, never grouped) or "Utan datum".
    public var year: String
    public var visits: [TimelineEntry]
    public var cost: Double
    /// "2021 · 12 besök · 7 800 kr" — the cost is left out when no visit has one.
    public var heading: String {
        var s = "\(year) · \(visits.count) besök"
        if cost > 0 { s += " · " + Sv.kronor(cost) }
        return s
    }
}

public enum Visa {
    public static let noDate = "Utan datum"

    /// Planned = status "planerad" or "bokad", or a day after today. A day only partly known ("2027") counts from its first day.
    public static func isPlanned(_ e: TimelineEntry, today: String) -> Bool {
        if e.status == "planerad" || e.status == "bokad" { return true }
        guard let d = Day.date(e.day), let t = Day.date(today) else { return false }
        return d > t
    }

    /// Soonest first for the coming ones.
    public static func upcoming(_ entries: [TimelineEntry], today: String) -> [TimelineEntry] {
        entries.filter { isPlanned($0, today: today) }.sorted { ($0.day, $0.id) < ($1.day, $1.id) }
    }

    /// Done visits (everything that is not planned) in year sections, newest year first, newest visit first inside.
    public static func years(_ entries: [TimelineEntry], today: String) -> [VisaYear] {
        let done = entries.filter { !isPlanned($0, today: today) }
        var byYear: [String: [TimelineEntry]] = [:]
        for e in done { byYear[yearText(e.day), default: []].append(e) }
        let keys = byYear.keys.sorted { a, b in
            if a == noDate { return false }
            if b == noDate { return true }
            return a > b
        }
        return keys.map { k in
            let v = byYear[k]!.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
            return VisaYear(year: k, visits: v, cost: totalCost(v))
        }
    }

    public static func yearText(_ day: String) -> String {
        let y = String(day.prefix(4))
        return y.count == 4 && y.allSatisfy(\.isNumber) ? y : noDate
    }

    public static func totalCost(_ entries: [TimelineEntry]) -> Double { entries.reduce(0) { $0 + ($1.cost ?? 0) } }

    /// Only the kinds that exist, in the table's order.
    public static func existingKinds(_ entries: [TimelineEntry]) -> [VisitKind] {
        let have = Set(entries.map(\.kind))
        return VisitKind.all.filter { have.contains($0.key) }
    }

    /// Kind chips (empty set = all) and a search over title, text, contact and the kind's word.
    public static func filter(_ entries: [TimelineEntry], kinds: Set<String>, query: String) -> [TimelineEntry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return entries.filter { e in
            if !kinds.isEmpty && !kinds.contains(e.kind) { return false }
            if q.isEmpty { return true }
            return [e.title, RichNote.plain(e.text), e.contact, VisitKind.of(e.kind).word, e.day].contains { $0.lowercased().contains(q) }
        }
    }

    /// "2021-03-28 – 2021-04-20", "sedan 2019-04-01", "" when no day is known.
    public static func period(_ start: String, _ end: String) -> String {
        switch (start.isEmpty, end.isEmpty) {
        case (true, true): return ""
        case (false, true): return "sedan " + Day.shown(start)
        case (true, false): return "till " + Day.shown(end)
        default: return start == end ? Day.shown(start) : Day.shown(start) + " – " + Day.shown(end)
        }
    }

    // MARK: Directory

    /// How many visits point at a contact: by its id, or by the name written on the visit.
    public static func visitCount(of c: Contact, in data: AppData) -> Int {
        let name = norm(c.name)
        return data.timeline.filter { !$0.isRemoved && ($0.directoryID == c.id || (!name.isEmpty && $0.directoryID.isEmpty && norm($0.contact) == name)) }.count
    }

    /// The visits of a contact (same rule as the count).
    public static func visits(of c: Contact, in data: AppData) -> [TimelineEntry] {
        let name = norm(c.name)
        return data.timeline.filter { !$0.isRemoved && ($0.directoryID == c.id || (!name.isEmpty && $0.directoryID.isEmpty && norm($0.contact) == name)) }
            .sorted { $0.day > $1.day }
    }

    static func norm(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Groups of two or more contacts with the same name — the screen suggests merging them.
    public static func duplicateGroups(_ contacts: [Contact]) -> [[Contact]] {
        var groups: [String: [Contact]] = [:]
        for c in contacts where !c.isRemoved && !norm(c.name).isEmpty { groups[norm(c.name), default: []].append(c) }
        return groups.values.filter { $0.count > 1 }.map { $0.sorted { $0.id < $1.id } }.sorted { $0[0].name < $1[0].name }
    }

    /// What must change when `drop` is merged into `keep`: every visit and every "listed at" that pointed at `drop`
    /// now points at `keep`; empty fields of `keep` are filled from `drop`. Nothing is deleted here — the caller
    /// saves these and removes `drop` with an undo.
    public static func mergePlan(keep: Contact, drop: Contact, in data: AppData) -> (contact: Contact, visits: [TimelineEntry], people: [Person]) {
        var k = keep
        if k.phone.isEmpty { k.phone = drop.phone }
        if k.address.isEmpty { k.address = drop.address }
        if k.web.isEmpty { k.web = drop.web }
        if !drop.note.isEmpty && !k.note.contains(drop.note) { k.note = k.note.isEmpty ? drop.note : k.note + "\n" + drop.note }
        var moved = Visa.visits(of: drop, in: data)
        for i in moved.indices { moved[i].directoryID = keep.id }
        let people = data.people.filter { !$0.isRemoved && $0.listedAtID == drop.id }.map { p -> Person in var q = p; q.listedAtID = keep.id; return q }
        return (k, moved, people)
    }

    /// A telephone number as a `tel:` link: digits and a leading plus only.
    public static func telephoneLink(_ phone: String) -> String? {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        return digits.contains(where: \.isNumber) ? "tel:" + digits : nil
    }
}

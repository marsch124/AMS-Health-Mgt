import Foundation

// Sinne (0.8): the Mind part. Two faces kept apart:
// - the daily side has WORDS and no numbers: a feeling is one tap on a word, a diary line, what stresses, what calms;
//   no streaks, nothing counts days, a day without a note leaves no gap and no mark;
// - "För vården": the totals of questionnaires (PHQ-9, GAD-7, MADRS-S …) as number + date + which form, typed off the
//   paper — no colour bands, no verdict words. The app never asks the questions itself and never judges.
// Therapy talks are the same `TimelineEntry` rows as in Tidslinje (kind "samtal").

/// One word for how it feels. Order: heaviest first. The symbol is weather — never a face, never a number.
public struct Feeling: Equatable, Identifiable {
    public let key: String, word: String, symbol: String
    public var id: String { key }
    public static let all: [Feeling] = [
        Feeling(key: "tungt", word: "Tungt", symbol: "cloud.rain"),
        Feeling(key: "lite-tungt", word: "Lite tungt", symbol: "cloud"),
        Feeling(key: "okej", word: "Okej", symbol: "cloud.sun"),
        Feeling(key: "bra", word: "Bra", symbol: "sun.min"),
        Feeling(key: "riktigt-bra", word: "Riktigt bra", symbol: "sun.max"),
    ]
    public static func of(_ key: String) -> Feeling? { all.first { $0.key == key } }
    /// An unknown key (a newer version wrote it) reads as itself.
    public static func word(_ key: String) -> String { of(key)?.word ?? key }
}

/// A questionnaire the clinic may hand out. `maxTotal` is only shown as "av 27"; the app never grades it.
public struct KnownForm: Equatable, Identifiable {
    public let name: String, maxTotal: Int, about: String
    public var id: String { name }
    public static let all: [KnownForm] = [
        KnownForm(name: "PHQ-9", maxTotal: 27, about: "nedstämdhet, senaste två veckorna"),
        KnownForm(name: "GAD-7", maxTotal: 21, about: "oro och ångest, senaste två veckorna"),
        KnownForm(name: "MADRS-S", maxTotal: 54, about: "nedstämdhet, senaste tre dagarna"),
    ]
    public static func of(_ name: String) -> KnownForm? { all.first { $0.name.lowercased() == name.trimmingCharacters(in: .whitespaces).lowercased() } }
}

public struct HelpLine: Codable, Equatable, Identifiable {
    public let key, name, who, number, dial, hours, what, url, pageDate, checked: String
    public var id: String { key }
}

public struct SinneFacts: Codable, Equatable {
    public let checked: String
    public let abroad: String
    public let lines: [HelpLine]
    public static let empty = SinneFacts(checked: "", abroad: "", lines: [])
    public static let shared: SinneFacts = {
        // Without the file the card shows only 112 — the app must never stop. `Tools/release.sh` checks the file is in the build.
        guard let url = Bundle.module.url(forResource: "sinne-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(SinneFacts.self, from: data) else { return .fallback }
        return f
    }()
    static let fallback = SinneFacts(checked: "", abroad: "", lines: [
        HelpLine(key: "112", name: "112", who: "SOS Alarm", number: "112", dial: "112", hours: "", what: "Vid fara för liv.", url: "https://www.sosalarm.se/", pageDate: "", checked: "")])
}

public enum SinneRules {
    public static let kinds = ["kansla", "dagbok", "stress", "lugn"]

    /// Every live line of one kind for the person ("" = both), newest first.
    public static func notes(_ data: AppData, person: String, kind: String) -> [MindNote] {
        data.of(data.mindNotes, person).filter { $0.kind == kind }.sorted { ($0.day, $0.time, $0.id) > ($1.day, $1.time, $1.id) }
    }
    /// Feelings of the last `days` days up to today, newest first. Days without a feeling simply are not there.
    public static func feelings(_ data: AppData, person: String, today: String, days: Int = 14) -> [MindNote] {
        let from = Day.adding(today, days: -(days - 1)) ?? today
        return notes(data, person: person, kind: "kansla").filter { $0.day >= from && $0.day <= today && !$0.feeling.isEmpty }
    }
    /// Stress and calm lines are a list, not a log: sorted by their words.
    public static func list(_ data: AppData, person: String, kind: String) -> [MindNote] {
        data.of(data.mindNotes, person).filter { $0.kind == kind }.sorted { $0.text.localizedCompare($1.text) == .orderedAscending }
    }

    /// Therapy talks (Tidslinje rows of kind "samtal"): the ones done (newest first) and the booked ones still to come (soonest first).
    public static func sessions(_ data: AppData, person: String, today: String) -> (done: [TimelineEntry], coming: [TimelineEntry]) {
        let all = data.timeline(for: person).filter { $0.kind == "samtal" }
        let coming = all.filter { $0.day > today || ($0.day == today && $0.status == "bokad") }.sorted { $0.day < $1.day }
        let done = all.filter { e in !coming.contains { $0.id == e.id } }
        return (done, coming)
    }

    /// "Inför samtalet": what was written since the last talk that has happened (or the last 30 days when there is none).
    public struct SinceLast: Equatable {
        public let fromDay: String
        public let lastTalk: TimelineEntry?
        public let feelings: [MindNote]
        public let diary: [MindNote]
    }
    public static func sinceLastTalk(_ data: AppData, person: String, today: String) -> SinceLast {
        let last = sessions(data, person: person, today: today).done.first { $0.day <= today }
        let from = last?.day ?? (Day.adding(today, days: -30) ?? today)
        let after = { (n: MindNote) in last == nil ? n.day >= from : n.day > from }
        return SinceLast(fromDay: from, lastTalk: last,
                         feelings: notes(data, person: person, kind: "kansla").filter { after($0) && $0.day <= today },
                         diary: notes(data, person: person, kind: "dagbok").filter { after($0) && $0.day <= today })
    }

    /// Questionnaire totals grouped by form (forms in the order PHQ-9, GAD-7, MADRS-S, then others A–Ö), each oldest first.
    public static func scores(_ data: AppData, person: String) -> [(form: String, scores: [FormScore])] {
        let live = data.of(data.formScores, person)
        let names = Set(live.map { KnownForm.of($0.form)?.name ?? $0.form })
        let known = KnownForm.all.map(\.name).filter(names.contains)
        let other = names.subtracting(known).sorted { $0.localizedCompare($1) == .orderedAscending }
        return (known + other).map { n in
            (n, live.filter { (KnownForm.of($0.form)?.name ?? $0.form) == n }.sorted { ($0.day, $0.id) < ($1.day, $1.id) })
        }
    }
    /// "7 av 27" for a known form, "7" otherwise. No verdict words, ever.
    public static func totalText(_ s: FormScore) -> String {
        if let k = KnownForm.of(s.form) { return "\(s.total) av \(k.maxTotal)" }
        return "\(s.total)"
    }
    /// A total that cannot be right for a known form (below 0 or above its maximum). Used by the form's Spara.
    public static func totalIsValid(form: String, total: Int) -> Bool {
        guard total >= 0 else { return false }
        if let k = KnownForm.of(form) { return total <= k.maxTotal }
        return true
    }

    /// Band figure: "2 samtal · 5 i dagboken"; "inget skrivet än" when the part is empty. Never a count of days.
    public static func figure(_ data: AppData, person: String, today: String = Day.today) -> String {
        let talks = sessions(data, person: person, today: today).done.count
        let diary = notes(data, person: person, kind: "dagbok").count
        var parts: [String] = []
        if talks > 0 { parts.append("\(talks) samtal") }
        if diary > 0 { parts.append("\(diary) i dagboken") }
        return parts.isEmpty ? "inget skrivet än" : parts.joined(separator: " · ")
    }

    /// "i snitt 7,1 tim per natt de senaste 7 nätterna (6 med mätning)" — nil when no night of the last `days` has a value.
    /// Shown beside HRV with no claim of cause.
    public static func sleepLine(_ points: [TrendPoint], today: String, days: Int = 7) -> String? {
        let from = Day.adding(today, days: -(days - 1)) ?? today
        let v = points.filter { $0.day >= from && $0.day <= today && !$0.weekly }.map(\.value)
        guard !v.isEmpty else { return nil }
        let avg = Sv.text(v.reduce(0, +) / Double(v.count), decimals: 1)
        return "i snitt \(avg) tim per natt de senaste \(days) nätterna (\(v.count) med mätning)"
    }

    /// The help lines, from the facts file (checked dates inside).
    public static var helpLines: [HelpLine] { SinneFacts.shared.lines }
}

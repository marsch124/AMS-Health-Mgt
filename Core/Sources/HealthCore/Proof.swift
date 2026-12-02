import Foundation

// "Årligt bevis" (1.0): once a year the app proves that what it keeps can really be read back — a fresh safety copy
// post for post, AND every original paper against the fingerprint taken when it was filed. Pure rules; the app does
// the reading (Store.runYearlyProof) and hands the facts in.

/// What the check found for one original paper.
public enum PaperState: String, Equatable {
    /// The file is there and its fingerprint is the one taken when it was filed.
    case same
    /// The file is there; no fingerprint was taken when it was filed (old imports), so only "finns" can be said.
    case present
    /// iCloud has the file but this device has not fetched it — it could not be read here.
    case notDownloaded
    /// The file is there but is no longer the bytes that were filed.
    case changed
    case missing
}

public struct ProofReport: Equatable {
    public var day: String
    /// The fresh safety copy was written, read back byte for byte, decoded and counted.
    public var copyReadBack: Bool
    public var records: Int
    /// Papers that have a file.
    public var papers: Int
    public var same: Int
    public var present: Int
    /// Titles, so the person can find them in Dokument.
    public var notDownloaded: [String]
    public var changed: [String]
    public var missing: [String]
    public init(day: String, copyReadBack: Bool, records: Int, papers: Int = 0, same: Int = 0, present: Int = 0, notDownloaded: [String] = [], changed: [String] = [], missing: [String] = []) {
        self.day = day; self.copyReadBack = copyReadBack; self.records = records; self.papers = papers; self.same = same; self.present = present
        self.notDownloaded = notDownloaded; self.changed = changed; self.missing = missing
    }
    /// Nothing is lost or changed. Papers this device has not fetched do not fail the proof — they are said plainly.
    public var passed: Bool { copyReadBack && changed.isEmpty && missing.isEmpty }
    /// Everything was really read on this device.
    public var whole: Bool { passed && notDownloaded.isEmpty }
}

public enum ProofRules {
    public static let everyDays = 365
    /// A new file is not asked for a proof in its first month.
    public static let firstAfterDays = 30

    public static func paperState(expected: String, actual: String?, notDownloaded: Bool) -> PaperState {
        if notDownloaded { return .notDownloaded }
        guard let actual else { return .missing }
        if expected.isEmpty { return .present }
        return expected == actual ? .same : .changed
    }

    /// The oldest day anything was written in the file ("" for an empty file).
    static func firstDay(_ data: AppData) -> String {
        let first = data.people.filter { !$0.isRemoved && $0.meta.createdAt > .distantPast }.map(\.meta.createdAt).min()
        return first.map(Day.text) ?? ""
    }

    /// Days until the next proof is due (0 or less = due now); nil for an empty file.
    public static func daysLeft(_ data: AppData, today: String = Day.today) -> Int? {
        if let last = data.settings.lastRestoreProofAt {
            guard let since = Day.days(from: Day.text(last), to: today) else { return nil }
            return everyDays - since
        }
        let first = firstDay(data)
        guard !first.isEmpty, let since = Day.days(from: first, to: today) else { return nil }
        return firstAfterDays - since
    }
    public static func due(_ data: AppData, today: String = Day.today) -> Bool { (daysLeft(data, today: today) ?? 1) <= 0 }

    /// One calm line on the Today strip, for both people, until the proof has been run.
    public static func todayItems(_ data: AppData, today: String = Day.today) -> [TodayItem] {
        guard due(data, today: today) else { return [] }
        let text = data.settings.lastRestoreProofAt == nil ? "Bevisa att säkerhetskopian går att läsa" : "Dags för årets bevis av säkerhetskopian"
        return [TodayItem(id: "restore-proof", kind: .restoreProof, module: "dokument", personID: "", text: text, day: today)]
    }

    public static func headline(_ r: ProofReport) -> String {
        if !r.copyReadBack { return "Beviset misslyckades: kopian gick inte att läsa tillbaka." }
        if !r.passed { return "Kopian är hel, men \(r.changed.count + r.missing.count) originalpapper stämmer inte." }
        return r.whole ? "Beviset lyckades: allt gick att läsa tillbaka." : "Beviset lyckades för allt som finns på den här enheten."
    }

    public struct Line: Equatable, Identifiable {
        public enum Tone: String { case good, missing, plain }
        public var id: String
        public var text: String
        public var tone: Tone
        /// Titles to list under the line.
        public var titles: [String] = []
    }

    static func n(_ count: Int, _ one: String, _ many: String) -> String { "\(count) \(count == 1 ? one : many)" }

    public static func lines(_ r: ProofReport) -> [Line] {
        var out = [Line(id: "copy", text: r.copyReadBack ? "\(n(r.records, "post", "poster")) i en ny kopia — läst tillbaka och jämförd, post för post." : "Den nya kopian gick inte att läsa tillbaka.",
                        tone: r.copyReadBack ? .good : .missing)]
        if r.papers == 0 { out.append(Line(id: "papers", text: "Inga originalpapper att kontrollera.", tone: .plain)); return out }
        if r.same > 0 { out.append(Line(id: "same", text: "\(n(r.same, "originalpapper", "originalpapper")) är exakt som när de sparades.", tone: .good)) }
        if r.present > 0 { out.append(Line(id: "present", text: "\(n(r.present, "originalpapper", "originalpapper")) finns, men saknar avtryck från när de sparades och kan bara räknas.", tone: .plain)) }
        if !r.notDownloaded.isEmpty { out.append(Line(id: "cloud", text: "\(n(r.notDownloaded.count, "originalpapper", "originalpapper")) ligger i iCloud men är inte hämtade till den här enheten och kunde inte läsas här.", tone: .plain, titles: r.notDownloaded)) }
        if !r.changed.isEmpty { out.append(Line(id: "changed", text: "\(n(r.changed.count, "originalpapper", "originalpapper")) har ändrats sedan de sparades.", tone: .missing, titles: r.changed)) }
        if !r.missing.isEmpty { out.append(Line(id: "missing", text: "\(n(r.missing.count, "originalpapper", "originalpapper")) saknas i mappen.", tone: .missing, titles: r.missing)) }
        return out
    }

    /// What to do next, when something is not right ("" when all is well).
    public static func advice(_ r: ProofReport) -> String {
        if !r.copyReadBack { return "Gör en ny kopia under Säkerhetskopior och försök igen. Fungerar det inte: gör en krypterad export på en annan enhet." }
        if !r.missing.isEmpty || !r.changed.isEmpty { return "Titta efter filerna i ”Senast raderade” i Filer, eller hämta dem ur den senaste krypterade exporten." }
        if !r.notDownloaded.isEmpty { return "Vill du ha allt läst: öppna pappersmappen i Filer, välj ”Hämta nu” och kör beviset igen — eller kör det på Macen." }
        return ""
    }

    /// The short line kept with the settings ("2026-12-02: 412 poster och 141 originalpapper lästa.").
    public static func note(_ r: ProofReport) -> String {
        guard r.copyReadBack else { return "\(r.day): misslyckades." }
        var t = "\(r.day): \(n(r.records, "post", "poster")) och \(r.same + r.present) av \(r.papers) originalpapper lästa"
        if !r.missing.isEmpty || !r.changed.isEmpty { t += ", \(r.missing.count + r.changed.count) stämmer inte" }
        return t + "."
    }

    /// The export is the copy outside iCloud; the yearly page says how old it is.
    public static func exportLine(last: Date?, today: String = Day.today) -> (text: String, old: Bool) {
        guard let last else { return ("Ingen krypterad export är gjord än. Den är kopian som finns kvar även om iCloud försvinner.", true) }
        let since = Day.days(from: Day.text(last), to: today) ?? 0
        return since > everyDays ? ("Senaste krypterade export: \(Day.text(last)) — mer än ett år sedan.", true) : ("Senaste krypterade export: \(Day.text(last)).", false)
    }
}

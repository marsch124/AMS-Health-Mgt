import Foundation

/// One line on the "Idag" strip. At most three are shown; on a day with none the strip folds away.
public struct TodayItem: Identifiable, Equatable {
    public enum Kind: String { case plannedDose, booster, outOfRange, unclear, letter, form
        // 0.5 — Hälsoärenden: before a booked visit, the 30-second note after a visit, a next step with a day.
        case visitPrep, afterVisit, nextStep
        // 0.5 — Läkemedel: medicines due today, a prescription about to run out, the list to compare before a visit.
        case medicine, prescription, listCheck
        // 0.7 — Kroppsvård: how the day after a treatment felt.
        case nextDay
        // 0.9 — Allergier: an adrenaline pen whose printed date is near or has passed.
        case penExpiry
        // 1.0 — the yearly proof that the safety copy and the original papers read back.
        case restoreProof
        // 1.1 — Hud: the own skin check every three months, the yearly doctor check, a strong-sun day.
        case skinCheck, skinDoctor, strongSun }
    public var id: String
    public var kind: Kind
    /// Which part it belongs to (a module key) — gives the symbol and the colour.
    public var module: String
    public var personID: String
    public var text: String
    /// The day it is about; overdue when before today.
    public var day: String
    public var overdue: Bool
    /// The record to open.
    public var recordID: String
    public init(id: String, kind: Kind, module: String, personID: String, text: String, day: String, overdue: Bool = false, recordID: String = "") {
        self.id = id; self.kind = kind; self.module = module; self.personID = personID; self.text = text; self.day = day; self.overdue = overdue; self.recordID = recordID
    }
}

public enum Today {
    /// What is due for a person today (person "" = both). Each part of the app adds its own lines here.
    public static func items(_ data: AppData, person: String, today: String = Day.today) -> [TodayItem] {
        var out: [TodayItem] = []
        // A dose I planned myself, from the day it is planned for.
        for d in data.of(data.doses, person) where !d.given && Day.isValid(d.day) && d.day <= today {
            out.append(TodayItem(id: "plan-" + d.id, kind: .plannedDose, module: "vaccin", personID: d.meta.personID,
                                 text: "\(d.product) \(d.doseLabel.lowercased())".trimmingCharacters(in: .whitespaces), day: d.day, overdue: d.day < today, recordID: d.id))
        }
        // A new blood value outside the lab's own range stays here until someone has looked at it (his pick).
        for v in data.of(data.labs, person) where v.seenAt == nil && (v.position == .over || v.position == .under) {
            let word = v.position == .over ? "över referens" : "under referens"
            out.append(TodayItem(id: "lab-" + v.id, kind: .outOfRange, module: "livslangd", personID: v.meta.personID,
                                 text: "\(v.analysis) \(v.printed) \(v.unit) · \(word)", day: v.sampleDay, recordID: v.id))
        }
        // A dose that is due by a named, dated schedule — said a month ahead (his pick), TBE in good time before the tick season.
        out += VaccineRules.todayItems(data, person: person, today: today, noticeDays: data.settings.boosterNoticeDays)
        // The two-minute form, once each quarter per person (his words).
        out += Poang.todayItems(data, person: person, today: today)
        out += ArendenRules.todayItems(data, person: person, today: today)
        out += LakemedelRules.todayItems(data, person: person, today: today)
        out += KroppsvardRules.todayItems(data, person: person, today: today)
        out += AllergiRules.todayItems(data, person: person, today: today)
        out += HudRules.todayItems(data, person: person, today: today)
        out += ProofRules.todayItems(data, today: today)
        out += extra.flatMap { $0(data, person, today) }
        // The yearly proof comes once a year and must be seen: it stands first, never behind "och N till".
        func rank(_ i: TodayItem) -> Int { i.kind == .restoreProof ? 0 : i.overdue ? 1 : 2 }
        return out.sorted { (rank($0), $0.day) < (rank($1), $1.day) }
    }
    /// Lines other parts add (boosters by the official rule, the quarterly form, letters).
    public static var extra: [(AppData, String, String) -> [TodayItem]] = []
}

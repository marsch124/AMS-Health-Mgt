import Foundation

// The rules of Läkemedel (0.5): what is in use, what is due today and what the person did about it, a prescription
// about to run out, the lines the part puts on the Today strip, the reminders at fixed times, the FASS link.
// 🚨 The app informs and never advises: it never says a medicine is safe, never checks clashes, never suggests starting
// or stopping anything. Dated facts (links, phone numbers) live in Resources/lakemedel-facts.json with source + date.

// MARK: - The dated facts

public struct LakemedelFact: Codable, Equatable, Identifiable {
    public var key: String
    public var title: String
    public var text: String
    /// A second sentence (or the lead-in to the phone number).
    public var note: String
    public var phone: String
    public var url: String
    public var sourceName: String
    public var checked: String
    public var id: String { key }
    /// "Källa: 1177: Förgiftning · kontrollerad 2026-11-30" — every fact shows where it is from and when it was checked.
    public var sourceLine: String { "Källa: \(sourceName) · kontrollerad \(checked)" }
}

public struct LakemedelFacts: Codable, Equatable {
    public var checked: String
    public var facts: [LakemedelFact]
    public func fact(_ key: String) -> LakemedelFact? { facts.first { $0.key == key } }
    public static let shared: LakemedelFacts = {
        // These facts are links, phone numbers and one sentence about prescriptions. Without the file the page shows
        // no sources — it must never stop the app (30 Nov 2026: a stale build left the file out and the app stopped
        // when Läkemedel was opened). `Tools/release.sh` refuses to upload a build without it, and a test reads it.
        guard let url = Bundle.module.url(forResource: "lakemedel-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url), let facts = try? JSONDecoder().decode(LakemedelFacts.self, from: data) else {
            return LakemedelFacts(checked: "", facts: [])
        }
        return facts
    }()
}

// MARK: - Sorts

/// The kinds of product in the one list, with their Swedish words. "" = not said (an old record) — it shows no word.
public struct MedicineKind: Equatable, Identifiable {
    public let key: String, word: String
    public var id: String { key }
    public static let all: [MedicineKind] = [
        MedicineKind(key: "recept", word: "Receptbelagt läkemedel"),
        MedicineKind(key: "receptfritt", word: "Receptfritt läkemedel"),
        MedicineKind(key: "vaxtbaserat", word: "Växtbaserat läkemedel"),
        MedicineKind(key: "naturlakemedel", word: "Naturläkemedel"),
        MedicineKind(key: "kosttillskott", word: "Kosttillskott"),
        MedicineKind(key: "annat", word: "Annat"),
    ]
    /// The word on a line; "" when the sort is not said.
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "" }
    static func order(_ key: String) -> Int { all.firstIndex { $0.key == key } ?? all.count }
}

// MARK: - What a moment looks like today

public enum MomentState: String, Equatable { case open, later, taken, skipped }

/// One moment of one medicine on one day, with what the person did about it.
public struct DueLine: Identifiable, Equatable {
    public var medicineID: String
    public var personID: String
    public var day: String
    /// "08:00" or "Efter frukost", as written on the medicine.
    public var slot: String
    public var isClock: Bool
    public var state: MomentState
    public var intake: Intake?
    public var id: String { Intake.id(medicine: medicineID, day: day, slot: slot) }
}

/// A medicine taken when needed, with today's intakes (each press of "Tagit nu" is one).
public struct AsNeededLine: Identifiable, Equatable {
    public var medicineID: String
    public var personID: String
    public var today: [Intake]
    public var id: String { medicineID }
}

public enum PrescriptionNote: Equatable {
    case noWithdrawals
    /// `daysLeft` is negative once the day has passed.
    case validUntil(day: String, daysLeft: Int)
}

/// A reminder at a fixed time (one daily repeating notification per medicine and time).
public struct ReminderTime: Equatable {
    public var medicineID: String
    public var time: String
    public var hour: Int
    public var minute: Int
    public var identifier: String
}

public enum LakemedelRules {
    /// A prescription is called "going out" from this many days before its last day.
    public static let prescriptionNoticeDays = 30
    /// The list is called old (compare it again before a visit) after this many days.
    public static let listCheckDays = 30
    public static let identifierPrefix = "med-"
    public static let reminderText = "Dags för din påminnelse"

    // MARK: Time helpers (Stockholm, like every day in the app)

    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Stockholm")!; return c }
    /// "08:12" — the clock in Stockholm.
    public static func clock(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    /// The moment of a medicine taken when needed: "vb-0715" for 07:15.
    public static func asNeededSlot(at date: Date) -> String { "vb-" + clock(date).replacingOccurrences(of: ":", with: "") }
    /// A date at a clock time on a day (for the invented sample).
    public static func moment(day: String, time: String) -> Date? {
        guard let d = Day.date(day), let t = Reminders.parse(time) else { return nil }
        return calendar.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: d)
    }

    /// "8:00" or "08:00" → "08:00"; nil for anything that is not a clock time (a routine like "Efter frukost").
    public static func clockSlot(_ slot: String) -> String? {
        guard let t = Reminders.parse(slot.trimmingCharacters(in: .whitespaces)) else { return nil }
        return String(format: "%02d:%02d", t.hour, t.minute)
    }
    /// Times first by the clock, then the routines in the order they were written.
    public static func orderedSlots(_ slots: [String]) -> [String] {
        let clocks = slots.compactMap(clockSlot).sorted()
        let routines = slots.filter { clockSlot($0) == nil && !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        var seen = Set<String>()
        return (clocks + routines).filter { seen.insert($0).inserted }
    }

    // MARK: Lists

    public static func inUse(_ data: AppData, person: String) -> [Medicine] {
        data.of(data.medicines, person).filter(\.inUse).sorted {
            (MedicineKind.order($0.kind), $0.name.lowercased(), $0.id) < (MedicineKind.order($1.kind), $1.name.lowercased(), $1.id)
        }
    }
    /// Stopped medicines: the most recently stopped first.
    public static func stopped(_ data: AppData, person: String) -> [Medicine] {
        data.of(data.medicines, person).filter { !$0.inUse }.sorted { ($0.endDay, $0.name, $0.id) > ($1.endDay, $1.name, $1.id) }
    }
    /// "Exempeltablett 10 mg"
    public static func title(_ m: Medicine) -> String { [m.name, m.strength].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ") }
    /// "08:00 · Efter frukost", "Vid behov" or "" (no fixed moment).
    public static func momentsText(_ m: Medicine) -> String {
        if m.asNeeded { return "Vid behov" }
        return orderedSlots(m.slots).joined(separator: " · ")
    }

    // MARK: Due today

    private static func started(_ m: Medicine, _ today: String) -> Bool {
        guard Day.isValid(m.startDay), let t = Day.date(today), let s = Day.date(m.startDay) else { return true }
        return s <= t
    }

    /// Every moment due today for the people shown, in the order of the day: clock times by the clock, then routines in the
    /// order they were written. A medicine taken when needed has no moments here.
    public static func dueToday(_ data: AppData, person: String, today: String = Day.today) -> [DueLine] {
        let ticks = Dictionary(data.intakes.filter { !$0.isRemoved }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var keyed: [((Int, String, Int, Int), DueLine)] = []
        for (mi, m) in data.medicines.enumerated() where !m.isRemoved && m.inUse && !m.asNeeded && started(m, today) && (person.isEmpty || m.meta.personID == person) {
            for (si, slot) in orderedSlots(m.slots).enumerated() {
                let isClock = clockSlot(slot) != nil
                let intake = ticks[Intake.id(medicine: m.id, day: today, slot: slot)]
                let state: MomentState = intake.map { $0.status == "tagit" ? .taken : $0.status == "hoppat" ? .skipped : .later } ?? .open
                let line = DueLine(medicineID: m.id, personID: m.meta.personID, day: today, slot: slot, isClock: isClock, state: state, intake: intake)
                keyed.append((isClock ? (0, slot, mi, si) : (1, "", mi, si), line))
            }
        }
        return keyed.sorted { $0.0 < $1.0 }.map(\.1)
    }

    /// Medicines taken when needed, with what was taken today.
    public static func asNeededToday(_ data: AppData, person: String, today: String = Day.today) -> [AsNeededLine] {
        inUse(data, person: person).filter { $0.asNeeded && started($0, today) }.map { m in
            let taken = data.intakes.filter { !$0.isRemoved && $0.medicineID == m.id && $0.day == today && $0.slot.hasPrefix("vb-") }
                .sorted { ($0.slot, $0.id) < ($1.slot, $1.id) }
            return AsNeededLine(medicineID: m.id, personID: m.meta.personID, today: taken)
        }
    }

    /// Medicines (not moments) that still have a moment open or put off today — one number for the tile, the figure and the strip.
    public static func leftToday(_ data: AppData, person: String, today: String = Day.today) -> Int {
        Set(dueToday(data, person: person, today: today).filter { $0.state == .open || $0.state == .later }.map(\.medicineID)).count
    }

    /// The mark of a status: "tagit" → Klar, "senare" → Senare, "hoppat" → Hoppade över.
    public static func mark(forStatus status: String) -> Mark {
        switch status { case "tagit": return .done; case "senare": return .later; default: return .skipped }
    }
    /// "Klar 08:12", "Senare", "Hoppade över — ont i magen".
    public static func statusWord(_ i: Intake) -> String {
        switch i.status {
        case "tagit": return i.at.map { "Klar " + clock($0) } ?? "Klar"
        case "senare": return "Senare"
        default:
            let why = i.why.trimmingCharacters(in: .whitespacesAndNewlines)
            return why.isEmpty ? "Hoppade över" : "Hoppade över — " + why
        }
    }
    /// The moment as a person reads it: "Vid behov 07:15" for a press of "Tagit nu", else the slot as written.
    public static func momentWord(_ slot: String) -> String {
        guard slot.hasPrefix("vb-") else { return slot.isEmpty ? "Vid behov" : slot }
        let t = slot.dropFirst(3)
        return t.count == 4 ? "Vid behov \(t.prefix(2)):\(t.suffix(2))" : "Vid behov"
    }

    /// A tick. Its id comes from the medicine, the day and the moment, so the same tick on two devices is one record.
    public static func makeIntake(medicine m: Medicine, slot: String, day: String = Day.today, status: String, why: String = "", now: Date = Date(), by: String = "") -> Intake {
        Intake(id: Intake.id(medicine: m.id, day: day, slot: slot), meta: Meta(personID: m.meta.personID, provenance: .typed, now: now, by: by),
               medicineID: m.id, day: day, slot: slot, status: status, why: why.trimmingCharacters(in: .whitespacesAndNewlines), at: now)
    }

    /// The last days of one medicine's intakes, newest first (the detail page shows 14 days).
    public static func recentIntakes(_ data: AppData, medicine id: String, today: String = Day.today, days: Int = 14) -> [Intake] {
        guard let from = Day.adding(today, days: -(days - 1)) else { return [] }
        return data.intakes.filter { !$0.isRemoved && $0.medicineID == id && $0.day >= from && $0.day <= today }
            .sorted { ($0.day, $0.at ?? .distantPast, $0.slot) > ($1.day, $1.at ?? .distantPast, $1.slot) }
    }

    // MARK: Prescriptions

    /// Only for a medicine in use that has the prescription facts: "Inga uttag kvar", or "giltig till" within 30 days (or passed).
    public static func prescriptionNote(_ m: Medicine, today: String = Day.today) -> PrescriptionNote? {
        guard m.inUse else { return nil }
        if m.withdrawalsLeft == 0 { return .noWithdrawals }
        if Day.isExact(m.validUntil), let left = Day.days(from: today, to: m.validUntil), left <= prescriptionNoticeDays { return .validUntil(day: m.validUntil, daysLeft: left) }
        return nil
    }
    public static func prescriptionsSoon(_ data: AppData, person: String, today: String = Day.today) -> [Medicine] {
        inUse(data, person: person).filter { prescriptionNote($0, today: today) != nil }
    }
    /// "Uttag kvar: 2 · Giltig till 2027-03-14", or "" when the medicine has neither.
    public static func prescriptionLine(_ m: Medicine) -> String {
        var parts: [String] = []
        if let n = m.withdrawalsLeft { parts.append("Uttag kvar: \(n)") }
        if !m.validUntil.isEmpty { parts.append("Giltig till " + Day.shown(m.validUntil)) }
        return parts.joined(separator: " · ")
    }

    // MARK: Words

    /// "4 används nu" or "4 används nu · 2 kvar idag".
    public static func figure(_ data: AppData, person: String, today: String = Day.today) -> String {
        let n = data.of(data.medicines, person).filter(\.inUse).count
        let left = leftToday(data, person: person, today: today)
        return left > 0 ? "\(n) används nu · \(left) kvar idag" : "\(n) används nu"
    }

    /// The link to FASS' own search for the name, built the same way every time.
    public static func fassURL(_ name: String) -> URL? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+#?/:;,@$")
        guard let q = trimmed.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "https://fass.se/search?query=" + q)
    }

    // MARK: Reminders at a fixed time

    /// One entry per medicine in use that has "Påminn vid klockslaget" on, per clock time. The notification itself says only
    /// "Dags för din påminnelse" — never the name.
    public static func reminders(_ data: AppData) -> [ReminderTime] {
        var out: [ReminderTime] = []
        for m in data.medicines where !m.isRemoved && m.inUse && m.timeCritical && !m.asNeeded {
            for slot in orderedSlots(m.slots) {
                guard let c = clockSlot(slot), let t = Reminders.parse(c) else { continue }
                out.append(ReminderTime(medicineID: m.id, time: c, hour: t.hour, minute: t.minute, identifier: identifierPrefix + m.id + "-" + c.replacingOccurrences(of: ":", with: "")))
            }
        }
        return out
    }

    // MARK: The Today strip

    public static func todayItems(_ data: AppData, person: String, today: String = Day.today) -> [TodayItem] {
        var out: [TodayItem] = []
        let people = data.livePeople.filter { person.isEmpty || $0.id == person }
        for p in people {
            // ONE line per person, never one per medicine.
            let left = leftToday(data, person: p.id, today: today)
            if left > 0 {
                out.append(TodayItem(id: "med-today-" + p.id, kind: .medicine, module: "lakemedel", personID: p.id,
                                     text: "\(left) läkemedel kvar att ta idag", day: today))
            }
            for m in prescriptionsSoon(data, person: p.id, today: today) {
                guard let note = prescriptionNote(m, today: today) else { continue }
                switch note {
                case .noWithdrawals:
                    out.append(TodayItem(id: "med-rx-" + m.id, kind: .prescription, module: "lakemedel", personID: p.id, text: "Inga uttag kvar på \(m.name)", day: today, recordID: m.id))
                case .validUntil(let day, let left):
                    let text = left >= 0 ? "Recept på \(m.name) giltigt till \(Day.shown(day))" : "Recept på \(m.name) gick ut \(Day.shown(day))"
                    out.append(TodayItem(id: "med-rx-" + m.id, kind: .prescription, module: "lakemedel", personID: p.id, text: text, day: day, recordID: m.id))
                }
            }
            if let visit = listCheckVisit(data, person: p, today: today) {
                out.append(TodayItem(id: "med-list-" + p.id, kind: .listCheck, module: "lakemedel", personID: p.id, text: "Jämför läkemedelslistan inför besöket", day: visit.day, recordID: visit.id))
            }
        }
        return out
    }

    /// The kinds of visit where a medicine list is asked for.
    static let listCheckKinds: Set<String> = ["lakarbesok", "halsokontroll", "webbmote", "tandlakare"]
    /// A planned visit today…today+2, medicines in use, and the list not compared with 1177 or the pharmacy for over 30 days (or never).
    static func listCheckVisit(_ data: AppData, person p: Person, today: String) -> TimelineEntry? {
        guard !inUse(data, person: p.id).isEmpty else { return nil }
        if Day.isValid(p.medicineListCheckedDay), let age = Day.days(from: p.medicineListCheckedDay, to: today), age <= listCheckDays { return nil }
        guard let last = Day.adding(today, days: 2) else { return nil }
        return data.of(data.timeline, p.id).filter { listCheckKinds.contains($0.kind) && Visa.isPlanned($0, today: today) && $0.day >= today && $0.day <= last }
            .sorted { ($0.day, $0.id) < ($1.day, $1.id) }.first
    }

    // MARK: Profile and the doctor's page

    /// The medicines in use for the profile page and the doctor's page, in the order a GP reads: name, strength, dose, why, start, who.
    public static func summaryLines(_ data: AppData, person: String) -> [SummaryLine] {
        inUse(data, person: person).map { m in
            var parts: [String] = []
            func add(_ s: String, _ prefix: String = "") { let t = s.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { parts.append(prefix + t) } }
            add(m.dosage, "Dos: ")
            add(momentsText(m).replacingOccurrences(of: " · ", with: ", "), "När: ")
            add(m.reason, "Varför: ")
            add(m.startDay.isEmpty ? "" : Day.shown(m.startDay), "Start: ")
            add(m.prescriber, "Skrivet av: ")
            parts.append(Summary.sourceWord(m.meta))
            return SummaryLine(text: title(m), detail: parts.joined(separator: " · "))
        }
    }
}

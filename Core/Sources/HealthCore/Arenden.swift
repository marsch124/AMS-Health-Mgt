import Foundation

/// One line of "Ändrat sedan förra besöket": a name with its figure beside it.
public struct ArendenChangeLine: Equatable, Identifiable {
    public var id: String
    public var name: String
    public var figure: String
}

/// What changed for a booked visit's cases since the last finished visit of the same cases (or since the cases began).
public struct ArendenChange: Equatable {
    /// The day the span starts after ("" = from the beginning).
    public var sinceDay: String
    /// true = `sinceDay` is a finished visit; false = the day the case began.
    public var sinceVisit: Bool
    public var lines: [ArendenChangeLine]
    public var isEmpty: Bool { lines.isEmpty }
    /// "Inget nytt sedan förra besöket (2026-10-02)."
    public var emptyText: String {
        let day = sinceDay.isEmpty ? "" : " (\(Day.shown(sinceDay)))"
        return "Inget nytt sedan \(sinceVisit ? "förra besöket" : "ärendet började")\(day)."
    }
}

/// The rules of Hälsoärenden: what is ongoing, what a case folder holds, what changed since the last visit,
/// and the lines the part puts on the Today strip. The app informs; it never judges a level or a trend.
public enum ArendenRules {
    static let afterNoteExcludedKinds: Set<String> = ["vaccination", "blodprov", "fystest"]

    // MARK: Which cases

    /// Ongoing cases (no end day): newest start first, cases without a start day last.
    public static func ongoing(_ data: AppData, person: String) -> [Condition] {
        data.of(data.conditions, person).filter { $0.endDay.isEmpty }
            .sorted { a, b in
                if a.startDay.isEmpty != b.startDay.isEmpty { return !a.startDay.isEmpty }
                return (a.startDay, a.id) > (b.startDay, b.id)
            }
    }
    /// Finished cases: the one that ended last first.
    public static func closed(_ data: AppData, person: String) -> [Condition] {
        data.of(data.conditions, person).filter { !$0.endDay.isEmpty }.sorted { ($0.endDay, $0.id) > ($1.endDay, $1.id) }
    }
    public static func condition(_ id: String, in data: AppData) -> Condition? { data.conditions.first { $0.id == id && !$0.isRemoved } }

    // MARK: The case folder

    /// Lines of one kind inside a case, newest day first (same day: the one written last first).
    public static func notes(of conditionID: String, kind: String, in data: AppData) -> [CaseNote] {
        data.caseNotes.filter { !$0.isRemoved && $0.conditionID == conditionID && $0.kind == kind }
            .sorted { ($0.day, $0.meta.createdAt, $0.id) > ($1.day, $1.meta.createdAt, $1.id) }
    }
    public static func openQuestions(of conditionID: String, in data: AppData) -> [CaseNote] { notes(of: conditionID, kind: "fraga", in: data).filter { $0.doneAt == nil } }
    public static func answeredQuestions(of conditionID: String, in data: AppData) -> [CaseNote] { notes(of: conditionID, kind: "fraga", in: data).filter { $0.doneAt != nil } }
    /// Open steps: the ones with a day first (earliest day first), then the ones without.
    public static func openSteps(of conditionID: String, in data: AppData) -> [CaseNote] {
        notes(of: conditionID, kind: "steg", in: data).filter { $0.doneAt == nil }
            .sorted { a, b in
                if a.dueDay.isEmpty != b.dueDay.isEmpty { return !a.dueDay.isEmpty }
                return (a.dueDay, a.id) < (b.dueDay, b.id)
            }
    }
    public static func doneSteps(of conditionID: String, in data: AppData) -> [CaseNote] { notes(of: conditionID, kind: "steg", in: data).filter { $0.doneAt != nil } }

    /// Open questions on the person's ongoing cases (the tile and the figure).
    public static func openQuestionCount(_ data: AppData, person: String) -> Int {
        ongoing(data, person: person).reduce(0) { $0 + openQuestions(of: $1.id, in: data).count }
    }
    public static func openStepCount(_ data: AppData, person: String) -> Int {
        ongoing(data, person: person).reduce(0) { $0 + openSteps(of: $1.id, in: data).count }
    }

    /// Visits that belong to a case, newest first.
    public static func visits(of conditionID: String, in data: AppData) -> [TimelineEntry] {
        data.timeline.filter { !$0.isRemoved && $0.conditionIDs.contains(conditionID) }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    /// The person's visits that are not yet linked to this case, newest first (for "Koppla ett besök").
    public static func unlinkedVisits(for conditionID: String, in data: AppData) -> [TimelineEntry] {
        guard let c = condition(conditionID, in: data) else { return [] }
        return data.of(data.timeline, c.meta.personID).filter { !$0.conditionIDs.contains(conditionID) }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    public static func medicines(of conditionID: String, in data: AppData) -> [Medicine] {
        data.medicines.filter { !$0.isRemoved && $0.conditionIDs.contains(conditionID) }.sorted { ($0.inUse ? 1 : 0, $0.startDay) > ($1.inUse ? 1 : 0, $1.startDay) }
    }
    public static func ownCare(of conditionID: String, in data: AppData) -> [OwnCare] {
        data.ownCare.filter { !$0.isRemoved && $0.conditionIDs.contains(conditionID) }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    /// Own care that belongs to no (live) case.
    public static func ownCareWithoutCase(_ data: AppData, person: String) -> [OwnCare] {
        let live = Set(data.conditions.filter { !$0.isRemoved }.map(\.id))
        return data.of(data.ownCare, person).filter { $0.conditionIDs.allSatisfy { !live.contains($0) } }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    /// The case's papers: its own, then its visits' papers and receipts; each once, only papers that exist.
    public static func paperIDs(of conditionID: String, in data: AppData) -> [String] {
        var seen = Set<String>(), out: [String] = []
        let own = condition(conditionID, in: data)?.paperIDs ?? []
        for id in own + visits(of: conditionID, in: data).flatMap({ $0.paperIDs + $0.receiptIDs }) where data.paper(id) != nil && seen.insert(id).inserted { out.append(id) }
        return out
    }
    /// "Besök med kostnad: 3 · Summa 1 450 kr".
    public static func costs(of visits: [TimelineEntry]) -> (count: Int, total: Double) {
        let priced = visits.compactMap(\.cost)
        return (priced.count, priced.reduce(0, +))
    }
    public static func costText(of visits: [TimelineEntry]) -> String {
        let c = costs(of: visits)
        return "Besök med kostnad: \(c.count) · Summa \(Sv.kronor(c.total))"
    }

    // MARK: The diary

    /// The diary lines that carry a level, newest first.
    public static func levelled(_ diary: [CaseNote]) -> [CaseNote] { diary.filter { $0.level != nil } }
    /// "Senast 3 av 10 (2026-11-28), förra gången 5 av 10." — only with at least three levelled lines; no judgement.
    public static func diarySummary(_ diary: [CaseNote]) -> String? {
        let l = levelled(diary)
        guard l.count >= 3, let now = l[0].level, let before = l[1].level else { return nil }
        return "Senast \(now) av 10 (\(Day.shown(l[0].day))), förra gången \(before) av 10."
    }

    // MARK: Visits before and after

    static func isFuture(_ e: TimelineEntry) -> Bool { e.status == "bokad" || e.status == "planerad" }
    /// A visit that is booked or planned (it has not happened yet).
    public static func isFutureVisit(_ e: TimelineEntry) -> Bool { isFuture(e) }

    /// Booked or planned visits linked to a case, from today to two days ahead.
    public static func prepVisits(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        guard let end = Day.adding(today, days: 2) else { return [] }
        let live = Set(data.conditions.filter { !$0.isRemoved }.map(\.id))
        return data.of(data.timeline, person).filter { e in
            isFuture(e) && Day.isExact(e.day) && e.day >= today && e.day <= end && e.conditionIDs.contains { live.contains($0) }
        }.sorted { ($0.day, $0.id) < ($1.day, $1.id) }
    }
    /// A visit of today or the two days before that has no after-note yet and was not put away.
    public static func afterVisits(_ data: AppData, person: String, today: String = Day.today) -> [TimelineEntry] {
        guard let from = Day.adding(today, days: -2) else { return [] }
        return data.of(data.timeline, person).filter { e in
            !isFuture(e) && !afterNoteExcludedKinds.contains(e.kind) && Day.isExact(e.day) && e.day >= from && e.day <= today
                && e.afterAskedAt == nil && e.said.trimmingCharacters(in: .whitespaces).isEmpty && e.next.trimmingCharacters(in: .whitespaces).isEmpty
        }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }
    /// Open steps whose day has come (day ≤ today), on live cases.
    public static func dueSteps(_ data: AppData, person: String, today: String = Day.today) -> [CaseNote] {
        let live = Set(data.conditions.filter { !$0.isRemoved }.map(\.id))
        return data.of(data.caseNotes, person).filter {
            $0.kind == "steg" && $0.doneAt == nil && live.contains($0.conditionID) && Day.isExact($0.dueDay) && $0.dueDay <= today
        }.sorted { ($0.dueDay, $0.id) < ($1.dueDay, $1.id) }
    }

    static func title(_ e: TimelineEntry) -> String { e.title.isEmpty ? VisitKind.of(e.kind).word : e.title }

    // MARK: Hooks the lead wires

    /// The figure beside "Hälsoärenden" on its band: "3 pågående" or "3 pågående · 2 frågor".
    public static func figure(_ data: AppData, person: String) -> String {
        let n = ongoing(data, person: person).count
        let q = openQuestionCount(data, person: person)
        return q == 0 ? "\(n) pågående" : "\(n) pågående · \(q) \(q == 1 ? "fråga" : "frågor")"
    }

    public static func todayItems(_ data: AppData, person: String, today: String = Day.today) -> [TodayItem] {
        var out: [TodayItem] = []
        for e in prepVisits(data, person: person, today: today) {
            out.append(TodayItem(id: "prep-" + e.id, kind: .visitPrep, module: "arenden", personID: e.meta.personID, text: "Inför besöket: \(title(e))", day: e.day, recordID: e.id))
        }
        for e in afterVisits(data, person: person, today: today) {
            out.append(TodayItem(id: "after-" + e.id, kind: .afterVisit, module: "arenden", personID: e.meta.personID, text: "Vad sa läkaren? \(title(e))", day: e.day, recordID: e.id))
        }
        for n in dueSteps(data, person: person, today: today) {
            out.append(TodayItem(id: "step-" + n.id, kind: .nextStep, module: "arenden", personID: n.meta.personID, text: "Nästa steg: \(n.text)", day: n.dueDay, overdue: n.dueDay < today, recordID: n.id))
        }
        return out
    }

    // MARK: After the visit (sheet D)

    /// Applies the 30-second note: what the doctor said, what happens next, and (when asked and the visit has a case) a next step.
    /// Returns the changed visit and the new step, if any. `now` stamps `afterAskedAt`.
    public static func applyAfterNote(to visit: TimelineEntry, said: String, next: String, makeStep: Bool, now: Date = Date(), data: AppData) -> (visit: TimelineEntry, step: CaseNote?) {
        var v = visit
        v.said = said.trimmingCharacters(in: .whitespacesAndNewlines)
        v.next = next.trimmingCharacters(in: .whitespacesAndNewlines)
        v.afterAskedAt = now
        var step: CaseNote?
        if makeStep, !v.next.isEmpty, let cid = v.conditionIDs.first(where: { condition($0, in: data) != nil }) {
            step = CaseNote(meta: Meta(personID: v.meta.personID, provenance: .typed), conditionID: cid, kind: "steg", day: v.day, text: RichNote.plain(v.next), visitID: v.id)
        }
        return (v, step)
    }

    // MARK: Changed since the last visit (page C)

    /// For one booked visit: what is new in its cases since the last finished visit of the same cases (or since the cases began).
    public static func changedSinceLastVisit(for visit: TimelineEntry, in data: AppData, today: String = Day.today) -> ArendenChange {
        let cases = visit.conditionIDs.compactMap { condition($0, in: data) }
        let ids = Set(cases.map(\.id))
        let previous = data.timeline.filter { e in
            !e.isRemoved && e.id != visit.id && !isFuture(e) && e.day < visit.day && e.day <= today && !Set(e.conditionIDs).isDisjoint(with: ids)
        }.map(\.day).max()
        let since: String
        let sinceVisit: Bool
        if let previous { since = previous; sinceVisit = true } else { since = cases.map(\.startDay).filter { !$0.isEmpty }.min() ?? ""; sinceVisit = false }
        func after(_ day: String) -> Bool { Day.isExact(day) && (since.isEmpty || day > since) && day <= today }
        let person = visit.meta.personID
        var lines: [ArendenChangeLine] = []

        let diary = data.caseNotes.filter { !$0.isRemoved && $0.kind == "dagbok" && ids.contains($0.conditionID) && after($0.day) }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
        if !diary.isEmpty {
            var f = "\(diary.count) \(diary.count == 1 ? "ny rad" : "nya rader")"
            if let level = diary.first(where: { $0.level != nil })?.level { f += " · senast \(level) av 10" }
            lines.append(ArendenChangeLine(id: "diary", name: "Dagbok", figure: f))
        }
        let meds = data.of(data.medicines, person)
        let started = meds.filter { after($0.startDay) }.map(\.name)
        let stopped = meds.filter { after($0.endDay) }.map(\.name)
        if !started.isEmpty { lines.append(ArendenChangeLine(id: "medStart", name: "Läkemedel startade", figure: started.joined(separator: ", "))) }
        if !stopped.isEmpty { lines.append(ArendenChangeLine(id: "medStop", name: "Läkemedel slutade", figure: stopped.joined(separator: ", "))) }
        let blood = data.of(data.labs, person).filter { after($0.sampleDay) }.count
        if blood > 0 { lines.append(ArendenChangeLine(id: "blood", name: "Blodvärden", figure: "\(blood) \(blood == 1 ? "värde" : "värden")")) }
        let papers = data.of(data.papers, person).filter { after($0.day) }.count
        if papers > 0 { lines.append(ArendenChangeLine(id: "papers", name: "Dokument", figure: "\(papers) nya")) }
        let steps = data.caseNotes.filter { !$0.isRemoved && $0.kind == "steg" && ids.contains($0.conditionID) }
        let done = steps.filter { n in n.doneAt.map { after(Day.text($0)) } ?? false }.count
        if done > 0 { lines.append(ArendenChangeLine(id: "stepsDone", name: "Steg klara", figure: "\(done)")) }
        let open = steps.filter { $0.doneAt == nil }.count
        if open > 0 { lines.append(ArendenChangeLine(id: "stepsOpen", name: "Steg kvar", figure: "\(open)")) }
        return ArendenChange(sinceDay: since, sinceVisit: sinceVisit, lines: lines)
    }

    // MARK: PARAGON

    /// The address that hands a step's text to the PARAGON task app on this device. Never opened by tests or by the helper.
    public static func paragonURL(text: String) -> URL? {
        var allowed = CharacterSet.alphanumerics; allowed.insert(charactersIn: "-._~")
        guard let t = text.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters: allowed), !t.isEmpty else { return nil }
        return URL(string: "amspara://capture?text=\(t)&target=inbox")
    }
}

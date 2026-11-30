import SwiftUI
import HealthCore

// Test-only: the screens and sheets of Hälsoärenden that sit one tap deeper, reachable with -show:<key>
// (see Docs/PICTURE-ARGS.md). They use the invented sample people only.

@MainActor
enum ArendenPictureTarget {
    static func kneeID(_ store: Store) -> String? {
        if let c = store.data.conditions.first(where: { $0.id == "cond_knae" && !$0.isRemoved }) { return c.id }
        return store.data.conditions.first { !$0.isRemoved && $0.endDay.isEmpty }?.id ?? store.data.conditions.first { !$0.isRemoved }?.id
    }
    static func bookedVisitID(_ store: Store) -> String? {
        store.data.timeline.first { !$0.isRemoved && $0.status == "bokad" }?.id
    }
    @ViewBuilder static func caseFolder(_ store: Store) -> some View {
        if let id = kneeID(store) { ArendenCaseView(conditionID: id) } else { Text("Inget ärende i exemplet.") }
    }
    @ViewBuilder static func prep(_ store: Store) -> some View {
        if let id = bookedVisitID(store) { ArendenPrepView(visitID: id) } else { Text("Inget bokat besök i exemplet.") }
    }
}

struct ArendenPictureSheet: View {
    let key: String
    @EnvironmentObject private var store: Store

    var body: some View {
        let id = ArendenPictureTarget.kneeID(store) ?? ""
        let c = ArendenRules.condition(id, in: store.data)
        switch key {
        case "arendeForm": if let c { ArendeForm(condition: c) }
        case "arendeStep": if let c { ArendeStepForm(condition: c) }
        case "arendeQuestion": if let c { ArendeQuestionForm(conditions: [c]) }
        case "arendeAnswer":
            if let c, let n = ArendenRules.openQuestions(of: c.id, in: store.data).first {
                ArendeAnswerForm(note: n, visits: ArendenRules.visits(of: c.id, in: store.data).filter { !ArendenRules.isFutureVisit($0) })
            }
        case "arendeDiary": if let c { ArendeDiaryForm(condition: c) }
        case "arendeAfter":
            // The finished visit of yesterday that still has no after-note.
            if let v = ArendenRules.afterVisits(store.data, person: store.personFilter).first ?? store.data.timeline.first(where: { !$0.isRemoved && $0.status == "klar" }) { ArendeAfterForm(visit: v) }
        case "arendeLink": if let c { ArendeLinkForm(condition: c) }
        case "arendeVisitNew":
            if let c { TidslinjeEditView(entry: TimelineEntry(meta: Meta(personID: c.meta.personID, provenance: .typed), day: Day.today, kind: "annat", status: "klar"), module: Modules.module("tidslinje"), preLinked: c.id).visaSheetFrame() }
        default: Text("Okänd bild: \(key)")
        }
    }
}

import SwiftUI
import HealthCore

/// A case folder, pushed on the page's navigation stack.
struct ArendeRoute: Hashable { let id: String }
/// "Inför besöket" for one booked visit.
struct ArendePrepRoute: Hashable { let visitID: String }

/// "N frågor · M steg" for a case.
func arendeCountsText(_ id: String, _ data: AppData) -> String {
    let q = ArendenRules.openQuestions(of: id, in: data).count, s = ArendenRules.openSteps(of: id, in: data).count
    return "\(q) \(q == 1 ? "fråga" : "frågor") · \(s) steg"
}

/// A small outlined "button" look for a link that pushes a page.
struct ArendeSmallLinkLabel: View {
    let word: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Label(word, systemImage: "list.clipboard").font(.footnote.weight(.semibold)).foregroundStyle(Modules.module("arenden").ink(scheme))
            .padding(.horizontal, 10).padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Modules.module("arenden").ink(scheme)))
            .contentShape(Rectangle())
    }
}

/// An outlined button in the part's colour that fills the width it is given (for twin buttons of equal width and height).
struct ArendeOutlineButton: View {
    let word: String
    var symbol: String? = nil
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let ink = Modules.module("arenden").ink(scheme)
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).font(.footnote.weight(.semibold)) }
                Text(word).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 10).padding(.vertical, 3).frame(maxWidth: .infinity, minHeight: 34)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ink))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).frame(minHeight: 44)
    }
}

/// The three tiles side by side; one under the other at the largest text sizes (a figure with its name must not be cut off).
struct ArendeTileRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: () -> Content
    var body: some View {
        if typeSize.isAccessibilitySize { VStack(spacing: 8, content: content) } else { HStack(spacing: 8, content: content) }
    }
}

/// Two buttons side by side with the same width and height; stacked at the largest text sizes.
struct ArendeTwinButtons<A: View, B: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var a: () -> A
    @ViewBuilder var b: () -> B
    var body: some View {
        if typeSize.isAccessibilitySize { VStack(spacing: 8) { a().frame(maxWidth: .infinity); b().frame(maxWidth: .infinity) } }
        else { HStack(spacing: 8) { a().frame(maxWidth: .infinity); b().frame(maxWidth: .infinity) } }
    }
}

/// Hälsoärenden: ongoing cases, finished cases, and own care without a case. Each case opens its own folder.
struct ArendenScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    private let module = Modules.module("arenden")
    @State private var width: CGFloat = 700
    @State private var creating: Condition?
    @State private var afterVisit: TimelineEntry?
    @State private var showAllClosed = false
    @State private var showAllCare = false
    /// The item open beside the list on the wide Mac (0.7.2).
    @State private var macPicked: AnyHashable?
    private static let shownAtFirst = 15

    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var today: String { Day.today }

    var body: some View {
        let person = store.personFilter
        let ongoing = ArendenRules.ongoing(store.data, person: person)
        let closed = ArendenRules.closed(store.data, person: person)
        let care = ArendenRules.ownCareWithoutCase(store.data, person: person)
        let prep = ArendenRules.prepVisits(store.data, person: person, today: today)
        let after = ArendenRules.afterVisits(store.data, person: person, today: today)
        let steps = ArendenRules.dueSteps(store.data, person: person, today: today)
        MacSplit(picked: $macPicked, hint: "Klicka på ett hälsoärende till vänster. Här visas då besök, frågor, dagbok och papper.",
                 available: (ongoing + closed).map { AnyHashable(ArendeRoute(id: $0.id)) }) {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(ongoing: ongoing.count, person: person)
                if ongoing.isEmpty && closed.isEmpty && care.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lägg till ditt första ärende").font(.headline).accessibilityIdentifier("arenden-empty")
                        Text("En skada, en sjukdom eller något du vill följa. Frågor, steg, besök och dagbok samlas i ärendets mapp.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                }
                if !prep.isEmpty || !after.isEmpty || !steps.isEmpty { todoCard(prep: prep, after: after, steps: steps) }
                if !ongoing.isEmpty {
                    VaccinCard(module: module, symbol: "stethoscope", title: "Pågående · \(ongoing.count)", titleID: "arenden-card-ongoing") {
                        VStack(spacing: 0) { ForEach(ongoing) { caseRow($0, closed: false) } }
                    }
                }
                if !closed.isEmpty {
                    VaccinCard(module: module, symbol: "checkmark.circle", title: "Avslutade · \(closed.count)", titleID: "arenden-card-closed") {
                        VStack(spacing: 0) {
                            ForEach(showAllClosed ? closed : Array(closed.prefix(Self.shownAtFirst))) { caseRow($0, closed: true) }
                            if closed.count > Self.shownAtFirst {
                                MoreButton(word: showAllClosed ? "Visa färre" : "Visa alla \(closed.count)", open: showAllClosed) { showAllClosed.toggle() }
                                    .accessibilityIdentifier("arenden-closed-more")
                            }
                        }
                    }
                }
                if !care.isEmpty {
                    VaccinCard(module: module, symbol: "heart", title: "Egenvård utan ärende · \(care.count)", titleID: "arenden-card-care") {
                        VStack(spacing: 0) {
                            ForEach(showAllCare ? care : Array(care.prefix(Self.shownAtFirst))) { careRow($0) }
                            if care.count > Self.shownAtFirst {
                                MoreButton(word: showAllCare ? "Visa färre" : "Visa alla \(care.count)", open: showAllCare) { showAllCare.toggle() }
                                    .accessibilityIdentifier("arenden-care-more")
                            }
                        }
                    }
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        } detail: { picked in
            if let r = picked.base as? ArendeRoute { ArendenCaseView(conditionID: r.id).partColoured("arenden") }
        }
        .navigationTitle("Hälsoärenden")
        .navigationDestination(for: ArendeRoute.self) { ArendenCaseView(conditionID: $0.id).partColoured("arenden") }
        .sheet(item: $creating) { c in ArendeForm(condition: c) }
        .sheet(item: $afterVisit) { v in ArendeAfterForm(visit: v) }
        .accessibilityIdentifier("arenden-screen")
    }

    // MARK: Top

    @ViewBuilder private func topRow(ongoing: Int, person: String) -> some View {
        let q = ArendenRules.openQuestionCount(store.data, person: person)
        let s = ArendenRules.openStepCount(store.data, person: person)
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(ongoing)", word: "pågående", id: "arenden-tile-ongoing")
            VaccinTile(value: "\(q)", word: "frågor till nästa besök", id: "arenden-tile-questions")
            VaccinTile(value: "\(s)", word: "nästa steg", id: "arenden-tile-steps")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { creating = Condition(meta: Meta(personID: store.personForNew, provenance: .typed), startDay: today) } label: { Label("Nytt ärende", systemImage: "plus").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: module))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("arenden-add")
        if wide { HStack(spacing: 8) { tiles; add.frame(width: 190) } } else { VStack(spacing: 8) { tiles; add } }
    }

    // MARK: Att göra nu

    private func todoCard(prep: [TimelineEntry], after: [TimelineEntry], steps: [CaseNote]) -> some View {
        VaccinCard(module: module, symbol: "checklist", title: "Att göra nu", titleID: "arenden-card-todo") {
            VStack(spacing: 0) {
                ForEach(prep) { e in
                    CardLine {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: visitTitle(e)).font(.subheadline)
                                Text(verbatim: personPrefix(e.meta.personID) + Day.shown(e.day)).font(.footnote).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            NavigationLink(value: ArendePrepRoute(visitID: e.id)) { ArendeSmallLinkLabel(word: "Inför besöket") }
                                .buttonStyle(.plain).frame(minHeight: 44).accessibilityIdentifier("arenden-prep-\(e.id)")
                        }
                    }
                }
                ForEach(after) { e in
                    CardLine {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: visitTitle(e)).font(.subheadline)
                                Text(verbatim: personPrefix(e.meta.personID) + Day.shown(e.day)).font(.footnote).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            SmallButton(word: "Vad sa läkaren?", module: module, symbol: "text.bubble") { afterVisit = e }.frame(minHeight: 44).accessibilityIdentifier("arenden-after-\(e.id)")
                        }
                    }
                }
                ForEach(steps) { n in
                    CardLine {
                        HStack(alignment: .center, spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: n.text).font(.subheadline)
                                HStack(spacing: 6) {
                                    Text(verbatim: personPrefix(n.meta.personID) + (ArendenRules.condition(n.conditionID, in: store.data)?.name ?? "") + " · " + Day.shown(n.dueDay))
                                        .font(.footnote).foregroundStyle(.secondary)
                                    if n.dueDay < today { MarkLabel(mark: .overdue) }
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            ArendeTick(note: n)
                        }
                    }
                }
            }
        }
    }

    private func visitTitle(_ e: TimelineEntry) -> String { e.title.isEmpty ? VisitKind.of(e.kind).word : e.title }
    private func personPrefix(_ id: String) -> String { store.showsBoth ? "\(store.name(of: id)) · " : "" }

    // MARK: Rows

    @ViewBuilder private func caseRow(_ c: Condition, closed: Bool) -> some View {
        let provenance = c.statedByDoctor ? "Angivet av läkare" : "Egen anteckning"
        let who = store.showsBoth ? "\(store.name(of: c.meta.personID)) · " : ""
        let caption = c.types.joined(separator: ", ")
        VStack(spacing: 0) {
            PickLink(value: ArendeRoute(id: c.id)) {
                Group {
                    if closed {
                        DoseLine(wide: wide, day: "", dateText: Visa.period(c.startDay, c.endDay).isEmpty ? "Utan datum" : Visa.period(c.startDay, c.endDay),
                                 main: Text(who + c.name), caption: caption, dw: 190, tw: 200, lw: 0,
                                 third: { Text(c.status.isEmpty ? (wide ? "—" : "") : c.status).font(.footnote).foregroundStyle(.secondary) },
                                 last: { EmptyView() })
                    } else {
                        DoseLine(wide: wide, day: c.startDay, dateText: c.startDay.isEmpty ? "Utan datum" : Day.shown(c.startDay),
                                 main: Text(who + c.name), caption: caption, tw: 140, lw: 130,
                                 third: { Text(provenance).font(.footnote).foregroundStyle(.secondary) },
                                 last: { Text(arendeCountsText(c.id, store.data)).font(.footnote).foregroundStyle(.secondary) })
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("arenden-row-\(c.id)")
            Divider()
        }
    }

    private func careRow(_ c: OwnCare) -> some View {
        let extra = (c.types + c.dosage).joined(separator: ", ")
        return CardLine {
            DoseLine(wide: wide, day: c.day, main: Text(c.title), dw: 92, tw: 220, lw: 0,
                     third: { Text(extra.isEmpty ? (wide ? "—" : "") : extra).font(.footnote).foregroundStyle(.secondary) },
                     last: { EmptyView() })
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier("arenden-care-\(c.id)")
    }
}

/// The tick that marks a next step done: a ring (Mark.due) and the words "Markera klar".
struct ArendeTick: View {
    let note: CaseNote
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button {
            var n = note; n.doneAt = Date(); store.put(n, in: \.caseNotes)
        } label: {
            Label("Markera klar", systemImage: Mark.due.symbol).font(.footnote.weight(.semibold)).labelStyle(.titleAndIcon).lineLimit(1)
                .foregroundStyle(Modules.module("arenden").ink(scheme))
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Markera som klart: \(note.text)")
        .accessibilityIdentifier("arenden-step-tick-\(note.id)")
    }
}

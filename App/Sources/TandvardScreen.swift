import SwiftUI
import HealthCore

/// Tandvård: tiles, the one main button, then cards — the tooth chart, coming and past visits, the whole mouth,
/// everything done, costs, the state support (approximate) and where the figures come from.
/// 🚨 The app informs: it only adds up what the person wrote off the receipts and never works out what is paid back.
struct TandvardScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: TandvardPageSheet?
    @State private var width: CGFloat = 700
    @State private var showAllVisits = false
    @State private var showAllMouth = false
    @State private var showAllWorks = false
    private let m = Modules.module("tandvard")
    private let shownAtFirst = (visits: 6, mouth: 6, works: 10)
    // Column widths follow the text size, so nothing breaks in two where the text is bigger (iPad-wide layout).
    @ScaledMetric(relativeTo: .subheadline) private var costWidth: CGFloat = 130
    @ScaledMetric(relativeTo: .subheadline) private var paperWidth: CGFloat = 50
    @ScaledMetric(relativeTo: .subheadline) private var workWidth: CGFloat = 132
    @ScaledMetric(relativeTo: .subheadline) private var teethWidth: CGFloat = 120

    private var filter: String { store.personFilter }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    /// Mac, wide window (0.7.2): the smaller cards stand in a side column (same width rule as `MacColumns`).
    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private var who: (String) -> String { { store.showsBoth ? store.name(of: $0) : "" } }

    var body: some View {
        let visits = TandvardRules.visits(store.data, person: filter)
        let works = TandvardRules.works(store.data, person: filter)
        let hasTeeth = store.data.teeth.contains { !$0.isRemoved && (filter.isEmpty || $0.meta.personID == filter) }
        let empty = visits.isEmpty && works.isEmpty && !hasTeeth
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(visits: visits.count, works: works.count)
                // Mac (0.7.2): tooth chart, visits and work on the left; coming, whole mouth, costs and support beside them.
                MacColumns {
                ForEach(shownPeople) { p in
                    TandvardPageChartCard(person: p, title: store.showsBoth ? "Tandkarta · " + store.name(of: p.id) : "Tandkarta", open: { sheet = $0 })
                }
                if empty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lägg till din första åtgärd").font(.headline)
                        Text("En lagning, en krona, en rengöring eller en röntgen. Tryck på en tand för att se allt som gjorts med den.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                    .accessibilityIdentifier("tandvard-empty")
                } else {
                    if !macWide {
                    let coming = TandvardRules.coming(store.data, person: filter)
                    if !coming.isEmpty { comingCard(coming) }
                    }
                    visitsCard(TandvardRules.past(store.data, person: filter))
                    if !macWide {
                    let mouth = TandvardRules.wholeMouth(store.data, person: filter)
                    if !mouth.isEmpty { mouthCard(mouth) }
                    }
                    if !works.isEmpty { worksCard(works) }
                    if !macWide {
                    let costs = TandvardRules.costsByYear(store.data, person: filter)
                    if !costs.isEmpty { costsCard(costs) }
                    TandvardPageSupportCard(people: shownPeople, showsBoth: store.showsBoth, open: { sheet = $0 })
                    }
                }
                } side: {
                    if macWide {
                    if !empty {
                        let coming = TandvardRules.coming(store.data, person: filter)
                        if !coming.isEmpty { comingCard(coming) }
                        let mouth = TandvardRules.wholeMouth(store.data, person: filter)
                        if !mouth.isEmpty { mouthCard(mouth) }
                        let costs = TandvardRules.costsByYear(store.data, person: filter)
                        if !costs.isEmpty { costsCard(costs) }
                        TandvardPageSupportCard(people: shownPeople, showsBoth: store.showsBoth, open: { sheet = $0 })
                    }
                    }
                    TandvardPageSourcesCard(people: shownPeople)
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Tandvård")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("tandvard-screen")
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: TandvardPageSheet) -> some View {
        let visitModule = Modules.module("tidslinje")
        switch s {
        case .work(let existing, let person, let teeth, let visit): TandvardWorkForm(existing: existing, personID: person, presetTeeth: teeth, presetVisitID: visit)
        case .tooth(let person, let fdi): TandvardToothSheet(personID: person, fdi: fdi)
        case .support(let person): TandvardSupportSheet(personID: person)
        case .visit(let id):
            TidslinjeDetailView(entryID: id, module: visitModule) { e in
                sheet = nil
                Task { try? await Task.sleep(nanoseconds: 400_000_000); sheet = .editVisit(e) }
            }
        case .editVisit(let e): TidslinjeEditView(entry: e, module: visitModule).visaSheetFrame()
        case .newVisit(let e): TidslinjeEditView(entry: e, module: visitModule).visaSheetFrame()
        }
    }

    // MARK: Tiles and the main button

    @ViewBuilder private func topRow(visits: Int, works: Int) -> some View {
        // Neutral colour: nothing here is missing and nothing is overdue.
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(visits)", word: "besök", id: "tandvard-tile-visits")
            VaccinTile(value: "\(works)", word: "åtgärder", id: "tandvard-tile-works")
            VaccinTile(value: Sv.text(TandvardRules.paidLastYear(store.data, person: filter)), word: "kr senaste 12 månaderna", id: "tandvard-tile-paid")
        }
        .fixedSize(horizontal: false, vertical: true)
        // Two things are added on this page — something done, and a visit. Both are full-colour buttons of the same
        // width and height (0.6.1: "Lägg till besök" was a small outlined button inside the card).
        let addWork = Button { sheet = .work(existing: nil, person: "", teeth: [], visit: "") } label: { topLabel("Lägg till åtgärd") }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("tandvard-add")
        let addVisit = Button {
            sheet = .newVisit(TimelineEntry(meta: Meta(personID: store.personForNew, provenance: .typed), day: Day.today, kind: "tandlakare", status: "klar"))
        } label: { topLabel("Lägg till besök") }
            .buttonStyle(MainButtonStyle(module: m))
            .accessibilityIdentifier("tandvard-add-visit")
        VStack(spacing: 8) {
            tiles
            HStack(spacing: 8) { addWork; addVisit }.fixedSize(horizontal: false, vertical: true)
        }
    }

    private func topLabel(_ word: String) -> some View {
        Label(word, systemImage: "plus").lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Visits

    private func comingCard(_ list: [TimelineEntry]) -> some View {
        VaccinCard(module: m, symbol: "calendar", title: "Kommande besök · \(list.count)", titleID: "tandvard-coming") {
            VStack(spacing: 0) {
                ForEach(list) { v in
                    CardLine {
                        Button { sheet = .visit(v.id) } label: {
                            DoseLine(wide: wide, day: v.day, main: Text(verbatim: v.title.isEmpty ? "Tandläkarbesök" : v.title),
                                     caption: [who(v.meta.personID), v.contact].filter { !$0.isEmpty }.joined(separator: " · "),
                                     dw: 92, tw: 0, lw: 120,
                                     third: { EmptyView() },
                                     last: { MarkLabel(mark: .planned, word: v.status == "bokad" ? "Bokad" : "Planerad") })
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("tandvard-coming-\(v.id)")
                    }
                }
            }
        }
    }

    private func visitsCard(_ list: [TimelineEntry]) -> some View {
        VaccinCard(module: m, symbol: "stethoscope", title: "Besök · \(list.count)", titleID: "tandvard-visits") {
            VStack(spacing: 0) {
                if list.isEmpty {
                    CardLine { Text("Inga besök ännu.").font(.subheadline).foregroundStyle(.secondary) }
                } else {
                    if wide {
                        HStack(spacing: 10) {
                            DayText(day: "0000-00-00").hidden().overlay(alignment: .leading) { Text("Datum") }   // as wide as a date is
                            Text("Besök").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Kostnad").frame(width: costWidth, alignment: .leading)
                            Text("Papper").frame(width: paperWidth, alignment: .leading)
                            Text("Åtgärder").frame(width: workWidth, alignment: .leading)
                        }
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                        Divider()
                    }
                    ForEach(showAllVisits ? list : Array(list.prefix(shownAtFirst.visits))) { visitRow($0) }
                    if list.count > shownAtFirst.visits {
                        MoreButton(word: showAllVisits ? "Visa färre" : "Visa alla \(list.count)", open: showAllVisits) { showAllVisits.toggle() }
                            .accessibilityIdentifier("tandvard-visits-more")
                    }
                }
                Text("Besöken är samma som i Tidslinje.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6)
            }
        }
    }

    private func visitRow(_ v: TimelineEntry) -> some View {
        let n = TandvardRules.works(atVisit: v.id, store.data).count
        let cost = v.cost.map { "Kostnad " + Sv.kronor($0) } ?? "—"
        let count = n == 0 ? "" : n == 1 ? "1 åtgärd" : "\(n) åtgärder"
        let papers = v.paperIDs + v.receiptIDs
        let title = Text(verbatim: v.title.isEmpty ? "Tandläkarbesök" : v.title).font(.subheadline).multilineTextAlignment(.leading)
        let caption = [who(v.meta.personID), v.contact].filter { !$0.isEmpty }.joined(separator: " · ")
        // Adding work at a visit is a button in sight on every row (0.6.1: it was only behind a long press).
        let addHere = SmallButton(word: "Lägg till åtgärd", module: m, symbol: "plus.circle") { sheet = .work(existing: nil, person: v.meta.personID, teeth: [], visit: v.id) }
            .accessibilityIdentifier("tandvard-visit-add-\(v.id)")
        return CardLine {
            Group {
                if wide {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Button { sheet = .visit(v.id) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                DayText(day: v.day)
                                VStack(alignment: .leading, spacing: 1) {
                                    title
                                    if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Text(verbatim: cost).font(.subheadline).frame(width: costWidth, alignment: .leading)
                                Group { if papers.isEmpty { Text("—").font(.subheadline) } else { Label("\(papers.count)", systemImage: Mark.original.symbol).font(.footnote).labelStyle(.titleAndIcon) } }
                                    .frame(width: paperWidth, alignment: .leading)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("tandvard-visit-\(v.id)")
                        VStack(alignment: .leading, spacing: 3) {
                            if !count.isEmpty { Text(verbatim: count).font(.subheadline) }
                            addHere
                        }
                        .frame(width: workWidth, alignment: .leading)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Button { sheet = .visit(v.id) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    DayText(day: v.day)
                                    Spacer(minLength: 4)
                                    if !papers.isEmpty { Label("\(papers.count)", systemImage: Mark.original.symbol).font(.footnote).labelStyle(.titleAndIcon) }
                                }
                                title
                                if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                                let line = [cost == "—" ? "" : cost, count].filter { !$0.isEmpty }.joined(separator: " · ")
                                if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("tandvard-visit-\(v.id)")
                        addHere
                    }
                }
            }
            .contextMenu {
                Button("Lägg till åtgärd vid besöket") { sheet = .work(existing: nil, person: v.meta.personID, teeth: [], visit: v.id) }
            }
        }
    }

    // MARK: Whole mouth and all work

    private func mouthCard(_ list: [DentalWork]) -> some View {
        VaccinCard(module: m, symbol: "mouth", title: "Hela munnen · \(list.count)", titleID: "tandvard-mouth") {
            VStack(spacing: 0) {
                ForEach(showAllMouth ? list : Array(list.prefix(shownAtFirst.mouth))) { w in
                    CardLine {
                        Button { sheet = .work(existing: w, person: w.meta.personID, teeth: [], visit: "") } label: {
                            DoseLine(wide: wide, day: w.day,
                                     lead: AnyView(Image(systemName: DentalKind.of(w.kind).symbol).foregroundStyle(m.ink(scheme)).accessibilityHidden(true)),
                                     main: Text(verbatim: TandvardRules.titleText(w)).fontWeight(.semibold),
                                     caption: [who(w.meta.personID), TandvardRules.detailText(w), RichNote.plain(w.note)].filter { !$0.isEmpty }.joined(separator: " · "),
                                     dw: 92, tw: 0, lw: 0, third: { EmptyView() }, last: { EmptyView() })
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("tandvard-mouth-\(w.id)")
                    }
                }
                if list.count > shownAtFirst.mouth {
                    MoreButton(word: showAllMouth ? "Visa färre" : "Visa alla \(list.count)", open: showAllMouth) { showAllMouth.toggle() }
                        .accessibilityIdentifier("tandvard-mouth-more")
                }
            }
        }
    }

    private func worksCard(_ list: [DentalWork]) -> some View {
        VaccinCard(module: m, symbol: "list.bullet", title: "Alla åtgärder · \(list.count)", titleID: "tandvard-works") {
            VStack(spacing: 0) {
                ForEach(showAllWorks ? list : Array(list.prefix(shownAtFirst.works))) { workRow($0) }
                if list.count > shownAtFirst.works {
                    MoreButton(word: showAllWorks ? "Visa färre" : "Visa alla \(list.count)", open: showAllWorks) { showAllWorks.toggle() }
                        .accessibilityIdentifier("tandvard-works-more")
                }
            }
        }
    }

    private func workRow(_ w: DentalWork) -> some View {
        let prov = w.meta.provenance == .typed ? "" : w.meta.provenance.mark.word
        let detail = [who(w.meta.personID), TandvardRules.detailText(w)].filter { !$0.isEmpty }.joined(separator: " · ")
        return CardLine {
            Button { sheet = .work(existing: w, person: w.meta.personID, teeth: [], visit: "") } label: {
                Group {
                    if wide {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            DayText(day: w.day)
                            Text(verbatim: TandvardRules.teethText(w.teeth)).font(.subheadline).frame(width: teethWidth, alignment: .leading)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: TandvardRules.titleText(w)).font(.subheadline).multilineTextAlignment(.leading)
                                if !detail.isEmpty { Text(verbatim: detail).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: prov.isEmpty ? " " : prov).font(.footnote).frame(width: 150, alignment: .leading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                DayText(day: w.day)
                                Text(verbatim: TandvardRules.teethText(w.teeth)).font(.subheadline)
                                Spacer(minLength: 4)
                            }
                            Text(verbatim: TandvardRules.titleText(w)).font(.subheadline).multilineTextAlignment(.leading)
                            if !detail.isEmpty { Text(verbatim: detail).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                            if !prov.isEmpty { Text(verbatim: prov).font(.footnote) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tandvard-work-\(w.id)")
            .contextMenu {
                Button("Ändra") { sheet = .work(existing: w, person: w.meta.personID, teeth: [], visit: "") }
                Button("Ta bort", role: .destructive) { store.remove(w.id, in: \.dentalWorks, undoWord: "Åtgärden") }
            }
        }
    }

    // MARK: Kostnader

    private func costsCard(_ list: [(year: String, visits: Int, sum: Double)]) -> some View {
        VaccinCard(module: m, symbol: "banknote", title: "Kostnader", titleID: "tandvard-costs") {
            VStack(spacing: 0) {
                ForEach(list, id: \.year) { c in
                    CardLine { Text(verbatim: "\(c.year) · " + (c.visits == 1 ? "1 besök" : "\(c.visits) besök") + " · " + Sv.kronor(c.sum)).font(.subheadline) }
                }
            }
        }
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum TandvardPageSheet: Identifiable {
    case work(existing: DentalWork?, person: String, teeth: [Int], visit: String)
    case tooth(person: String, fdi: Int)
    case support(person: String)
    case visit(String)
    case editVisit(TimelineEntry)
    case newVisit(TimelineEntry)
    var id: String {
        switch self {
        case .work(let e, let p, let t, let v): return "work-\(e?.id ?? "new")-\(p)-\(t)-\(v)"
        case .tooth(let p, let f): return "tooth-\(p)-\(f)"
        case .support(let p): return "support-\(p)"
        case .visit(let i): return "visit-\(i)"
        case .editVisit(let e): return "edit-\(e.id)"
        case .newVisit(let e): return "new-\(e.id)"
        }
    }
}

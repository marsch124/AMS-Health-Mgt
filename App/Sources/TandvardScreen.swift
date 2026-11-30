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

    private var filter: String { store.personFilter }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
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
                    let coming = TandvardRules.coming(store.data, person: filter)
                    if !coming.isEmpty { comingCard(coming) }
                    visitsCard(TandvardRules.past(store.data, person: filter))
                    let mouth = TandvardRules.wholeMouth(store.data, person: filter)
                    if !mouth.isEmpty { mouthCard(mouth) }
                    if !works.isEmpty { worksCard(works) }
                    let costs = TandvardRules.costsByYear(store.data, person: filter)
                    if !costs.isEmpty { costsCard(costs) }
                    TandvardPageSupportCard(people: shownPeople, showsBoth: store.showsBoth, open: { sheet = $0 })
                }
                TandvardPageSourcesCard(people: shownPeople)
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
        let add = Button { sheet = .work(existing: nil, person: "", teeth: [], visit: "") } label: { Label("Lägg till åtgärd", systemImage: "plus").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("tandvard-add")
        if wide { HStack(spacing: 8) { tiles; add.frame(width: 220) } } else { VStack(spacing: 8) { tiles; add } }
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
                HStack {
                    SmallButton(word: "Lägg till besök", module: m) {
                        sheet = .newVisit(TimelineEntry(meta: Meta(personID: store.personForNew, provenance: .typed), day: Day.today, kind: "tandlakare", status: "klar"))
                    }
                    .accessibilityIdentifier("tandvard-add-visit")
                    Spacer()
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                Divider()
                if list.isEmpty {
                    CardLine { Text("Inga besök ännu.").font(.subheadline).foregroundStyle(.secondary) }
                } else {
                    if wide {
                        HStack(spacing: 10) {
                            Text("Datum").frame(width: 92, alignment: .leading)
                            Text("Besök").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Kostnad").frame(width: 130, alignment: .leading)
                            Text("Åtgärder").frame(width: 90, alignment: .leading)
                            Text("Papper").frame(width: 56, alignment: .leading)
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
        let count = n == 0 ? "—" : n == 1 ? "1 åtgärd" : "\(n) åtgärder"
        let papers = v.paperIDs + v.receiptIDs
        let title = Text(verbatim: v.title.isEmpty ? "Tandläkarbesök" : v.title).font(.subheadline).multilineTextAlignment(.leading)
        let caption = [who(v.meta.personID), v.contact].filter { !$0.isEmpty }.joined(separator: " · ")
        return CardLine {
            Button { sheet = .visit(v.id) } label: {
                Group {
                    if wide {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: Day.shown(v.day)).font(.subheadline.weight(.semibold)).monospacedDigit().frame(width: 92, alignment: .leading)
                            VStack(alignment: .leading, spacing: 1) {
                                title
                                if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: cost).font(.subheadline).frame(width: 130, alignment: .leading)
                            Text(verbatim: count).font(.subheadline).frame(width: 90, alignment: .leading)
                            Group { if papers.isEmpty { Text("—").font(.subheadline) } else { Label("\(papers.count)", systemImage: Mark.original.symbol).font(.footnote).labelStyle(.titleAndIcon) } }
                                .frame(width: 56, alignment: .leading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: Day.shown(v.day)).font(.subheadline.weight(.semibold)).monospacedDigit()
                                Spacer(minLength: 4)
                                if !papers.isEmpty { Label("\(papers.count)", systemImage: Mark.original.symbol).font(.footnote).labelStyle(.titleAndIcon) }
                            }
                            title
                            if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                            Text(verbatim: [cost, count].filter { $0 != "—" }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tandvard-visit-\(v.id)")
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
                                     caption: [who(w.meta.personID), TandvardRules.detailText(w), w.note].filter { !$0.isEmpty }.joined(separator: " · "),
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
                            Text(verbatim: Day.shown(w.day)).font(.subheadline.weight(.semibold)).monospacedDigit().frame(width: 92, alignment: .leading)
                            Text(verbatim: TandvardRules.teethText(w.teeth)).font(.subheadline).frame(width: 120, alignment: .leading)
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
                                Text(verbatim: Day.shown(w.day)).font(.subheadline.weight(.semibold)).monospacedDigit()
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

import SwiftUI
import HealthCore

/// The timeline, read at a glance: three tiles, what is coming, one card per year with the visits in columns — and
/// under the visits three cards (conditions, medicines, own care) so nothing brought over from the old notes is hidden.
struct TidslinjeScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    private let module = Modules.module("tidslinje")
    @State private var kinds: Set<String> = []
    @State private var query = ""
    @State private var shown: TimelineEntry?
    @State private var editing: TimelineEntry?
    @State private var width: CGFloat = 700
    @State private var openYears: Set<String> = []

    private var today: String { Day.today }
    private var all: [TimelineEntry] { store.data.of(store.data.timeline, store.personFilter) }
    private var filtered: [TimelineEntry] { Visa.filter(all, kinds: kinds, query: query) }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var filtering: Bool { !kinds.isEmpty || !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let upcoming = Visa.upcoming(filtered, today: today)
        let years = Visa.years(filtered, today: today)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(upcoming: Visa.upcoming(all, today: today).count)
                searchAndChips
                if all.isEmpty {
                    ContentUnavailableView("Lägg till ditt första besök", systemImage: module.symbol, description: Text("Kiropraktor, tandläkare, vaccination — det du vill hitta igen."))
                }
                if !upcoming.isEmpty {
                    VaccinCard(module: module, symbol: "", title: "Kommande", titleID: "tidslinje-upcoming") {
                        VStack(spacing: 0) { ForEach(upcoming) { row($0) } }
                    }
                }
                ForEach(years, id: \.year) { y in
                    let open = filtering || openYears.contains(y.year)
                    VaccinCard(module: module, symbol: "", title: y.heading, titleID: "tidslinje-year-\(y.year)") {
                        VStack(spacing: 0) {
                            if wide { columnHeads }
                            ForEach(open ? y.visits : Array(y.visits.prefix(6))) { row($0) }
                            if !filtering && y.visits.count > 6 {
                                MoreButton(word: open ? "Visa färre" : "Visa alla \(y.visits.count)", open: open) {
                                    if open { openYears.remove(y.year) } else { openYears.insert(y.year) }
                                }
                            }
                        }
                    }
                }
                if !all.isEmpty && upcoming.isEmpty && years.isEmpty {
                    Text("Inga besök passar sökningen.").font(.subheadline).foregroundStyle(.secondary)
                }
                TidslinjeExtraLists(module: module, wide: wide)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Tidslinje")
        .sheet(item: $shown) { e in TidslinjeDetailView(entryID: e.id, module: module) { e in shown = nil; Task { try? await Task.sleep(nanoseconds: 400_000_000); editing = e } } }
        .sheet(item: $editing) { e in TidslinjeEditView(entry: e, module: module).visaSheetFrame() }
    }

    private func newVisit() -> TimelineEntry {
        TimelineEntry(meta: Meta(personID: store.personForNew, provenance: .typed), day: today, kind: "annat", status: "klar")
    }

    @ViewBuilder private func topRow(upcoming: Int) -> some View {
        let total = all.compactMap(\.cost).reduce(0, +)
        let tiles = HStack(spacing: 8) {
            VaccinTile(value: "\(all.count)", word: "besök", id: "tidslinje-tile-visits")
            VaccinTile(value: "\(upcoming)", word: "kommande", id: "tidslinje-tile-upcoming")
            VaccinTile(value: Sv.kronor(total), word: "totalt", id: "tidslinje-tile-cost")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { editing = newVisit() } label: { Label("Lägg till besök", systemImage: "plus").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: module))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("tidslinje-add")
        if wide { HStack(spacing: 8) { tiles; add.frame(width: 200) } } else { VStack(spacing: 8) { tiles; add } }
    }

    private var columnHeads: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Datum").frame(width: 92, alignment: .leading)
                Text("Besök").frame(maxWidth: .infinity, alignment: .leading)
                Text("Kostnad").frame(width: 110, alignment: .leading)
                Text("Papper").frame(width: 60, alignment: .leading)
            }
            .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
            Divider()
        }
    }

    private var searchAndChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Sök i besök", text: $query).multilineTextAlignment(.leading).textFieldStyle(.plain).accessibilityIdentifier("tidslinje-search").autocorrectionDisabled()
                if !query.isEmpty { Button { query = "" } label: { Label("Rensa sökning", systemImage: "xmark.circle.fill").labelStyle(.iconOnly) }.buttonStyle(.plain) }
            }
            .padding(8).background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
            let existing = Visa.existingKinds(all)
            if existing.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(existing) { k in
                            let on = kinds.contains(k.key)
                            Button { if on { kinds.remove(k.key) } else { kinds.insert(k.key) } } label: {
                                Label(k.word, systemImage: k.symbol).font(.footnote)
                                    .padding(.horizontal, 10).frame(minHeight: 32)
                                    .foregroundStyle(on ? Color.white : module.ink(scheme))
                                    .background(on ? module.fill : module.ink(scheme).opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                            .accessibilityIdentifier("tidslinje-chip-\(k.key)")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ e: TimelineEntry) -> some View {
        let kind = VisitKind.of(e.kind)
        let papers = e.paperIDs.count + e.receiptIDs.count
        let planned = Visa.isPlanned(e, today: today)
        let who = store.showsBoth ? "\(store.name(of: e.meta.personID).components(separatedBy: " ").first ?? "") · " : ""
        let caption = [e.contact, e.meta.provenance == .typed ? "" : e.meta.provenance.label].filter { !$0.isEmpty }.joined(separator: " · ")
        VStack(spacing: 0) {
            Button { shown = e } label: {
                DoseLine(wide: wide, day: e.day,
                         lead: AnyView(Image(systemName: kind.symbol).font(.footnote).foregroundStyle(module.ink(scheme)).frame(width: 20).accessibilityHidden(true)),
                         main: Text(who + (e.title.isEmpty ? kind.word : e.title)),
                         caption: caption, tw: 110, lw: 60,
                         third: {
                             if planned { MarkLabel(mark: .planned, word: VisaStatus.word(e.status == "klar" ? "planerad" : e.status)) }
                             else if let c = e.cost { Text(Sv.kronor(c)).font(.subheadline).monospacedDigit() }
                             else if wide { Text("—").font(.footnote).foregroundStyle(.secondary) }
                         },
                         last: {
                             if papers > 0 { Label("\(papers)", systemImage: Mark.original.symbol).font(.footnote).foregroundStyle(.secondary).labelStyle(.titleAndIcon).accessibilityLabel("\(papers) original") }
                             else if wide { Text("—").font(.footnote).foregroundStyle(.secondary) }
                         })
                    .padding(.horizontal, 12).padding(.vertical, 6).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tidslinje-row-\(e.id)")
            .contextMenu {
                Button { editing = e } label: { Label("Ändra", systemImage: "pencil") }
                Button(role: .destructive) { store.remove(e.id, in: \.timeline, undoWord: "Besöket") } label: { Label("Ta bort", systemImage: "trash") }
            }
            Divider()
        }
    }
}

// MARK: - Where the three old lists went

/// Until 0.5 the conditions, medicines and own care brought over from the old notes stood here as three lists.
/// They live in their own parts now; one quiet line says where, so nobody thinks they are gone.
struct TidslinjeExtraLists: View {
    @EnvironmentObject private var store: Store
    let module: Module
    var wide: Bool

    var body: some View {
        let d = store.data, p = store.personFilter
        if !d.of(d.conditions, p).isEmpty || !d.of(d.medicines, p).isEmpty || !d.of(d.ownCare, p).isEmpty {
            Label("Hälsoärenden och egenvård finns nu under Hälsoärenden, läkemedel under Läkemedel.", systemImage: "arrow.turn.down.right")
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityIdentifier("tidslinje-moved")
        }
    }
}

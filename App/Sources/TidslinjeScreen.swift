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
                TextField("Sök i besök", text: $query).textFieldStyle(.plain).accessibilityIdentifier("tidslinje-search").autocorrectionDisabled()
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

// MARK: - The three cards under the visits

/// Conditions, medicines and own care, exactly as brought over — until their own parts are built.
struct TidslinjeExtraLists: View {
    @EnvironmentObject private var store: Store
    let module: Module
    var wide: Bool
    @State private var open: Set<String> = []

    private func shownRows<T>(_ list: [T], _ key: String) -> [T] { open.contains(key) ? list : Array(list.prefix(5)) }
    @ViewBuilder private func more(_ count: Int, _ key: String) -> some View {
        if count > 5 {
            MoreButton(word: open.contains(key) ? "Visa färre" : "Visa alla \(count)", open: open.contains(key)) {
                if open.contains(key) { open.remove(key) } else { open.insert(key) }
            }
        }
    }
    private func line<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        VStack(spacing: 0) { content().padding(.horizontal, 12).padding(.vertical, 6); Divider() }
    }

    var body: some View {
        let conditions = store.data.of(store.data.conditions, store.personFilter).sorted { $0.startDay > $1.startDay }
        let medicines = store.data.of(store.data.medicines, store.personFilter).sorted { ($0.inUse ? 1 : 0, $0.startDay) > ($1.inUse ? 1 : 0, $1.startDay) }
        let care = store.data.of(store.data.ownCare, store.personFilter).sorted { $0.day > $1.day }
        if !conditions.isEmpty {
            VaccinCard(module: module, symbol: "stethoscope", title: "Hälsoärenden · \(conditions.count)") {
                VStack(spacing: 0) {
                    ForEach(shownRows(conditions, "c")) { c in
                        let period = Visa.period(c.startDay, c.endDay)
                        line {
                            DoseLine(wide: wide, day: "", dateText: period.isEmpty ? "Utan datum" : period,
                                     main: Text(c.name), caption: c.status.isEmpty ? "" : "Status: \(c.status)", dw: 190, tw: 150, lw: 0,
                                     third: { Text(c.statedByDoctor ? "Angivet av läkare" : "Egen anteckning").font(.footnote).foregroundStyle(.secondary) },
                                     last: { EmptyView() })
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("tidslinje-condition-\(c.id)")
                    }
                    more(conditions.count, "c")
                }
            }
        }
        if !medicines.isEmpty {
            VaccinCard(module: module, symbol: "pills", title: "Läkemedel och behandlingar · \(medicines.count)") {
                VStack(spacing: 0) {
                    ForEach(shownRows(medicines, "m")) { m in
                        let period = Visa.period(m.startDay, m.endDay)
                        line {
                            DoseLine(wide: wide, day: "", dateText: m.inUse ? "Används nu" : (period.isEmpty ? "Används inte nu" : period),
                                     main: Text(m.name), caption: m.substance.isEmpty ? "" : "Substans: \(m.substance)", dw: 190, tw: 150, lw: 0,
                                     third: { Text(m.dosage.isEmpty ? (wide ? "—" : "") : "Dos: \(m.dosage)").font(.footnote).foregroundStyle(.secondary) },
                                     last: { EmptyView() })
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("tidslinje-medicine-\(m.id)")
                    }
                    more(medicines.count, "m")
                }
            }
        }
        if !care.isEmpty {
            VaccinCard(module: module, symbol: "heart", title: "Egenvård · \(care.count)") {
                VStack(spacing: 0) {
                    ForEach(shownRows(care, "o")) { c in
                        let extra = (c.types + c.dosage).joined(separator: ", ")
                        line {
                            DoseLine(wide: wide, day: c.day, main: Text(c.title), dw: 92, tw: 190, lw: 0,
                                     third: { Text(extra.isEmpty ? (wide ? "—" : "") : extra).font(.footnote).foregroundStyle(.secondary) },
                                     last: { EmptyView() })
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("tidslinje-care-\(c.id)")
                    }
                    more(care.count, "o")
                }
            }
        }
    }
}

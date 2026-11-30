import SwiftUI
import HealthCore

/// The timeline: every visit of the person on screen (or both), newest first, in year sections — and under the
/// visits three plain lists (conditions, medicines, own care) so nothing brought over from the old notes is hidden.
struct TidslinjeScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("tidslinje")
    @State private var kinds: Set<String> = []
    @State private var query = ""
    @State private var shown: TimelineEntry?
    @State private var editing: TimelineEntry?

    private var today: String { Day.today }
    private var all: [TimelineEntry] { store.data.of(store.data.timeline, store.personFilter) }
    private var filtered: [TimelineEntry] { Visa.filter(all, kinds: kinds, query: query) }

    var body: some View {
        let upcoming = Visa.upcoming(filtered, today: today)
        let years = Visa.years(filtered, today: today)
        List {
            Section {
                searchAndChips
            }
            .listRowSeparator(.hidden)
            if all.isEmpty {
                Section { ContentUnavailableView("Lägg till ditt första besök", systemImage: module.symbol, description: Text("Kiropraktor, tandläkare, vaccination — det du vill hitta igen.")) }
            }
            if !upcoming.isEmpty {
                Section {
                    ForEach(upcoming) { row($0) }
                } header: {
                    Text(verbatim: "Kommande").font(.headline).foregroundStyle(module.ink(scheme)).accessibilityIdentifier("tidslinje-upcoming")
                }
            }
            ForEach(years, id: \.year) { y in
                Section {
                    ForEach(y.visits) { row($0) }
                } header: {
                    Text(verbatim: y.heading).font(.headline).foregroundStyle(module.ink(scheme)).accessibilityIdentifier("tidslinje-year-\(y.year)")
                }
            }
            if !all.isEmpty && upcoming.isEmpty && years.isEmpty {
                Section { Text("Inga besök passar sökningen.").font(.subheadline).foregroundStyle(.secondary) }
            }
            TidslinjeExtraLists(module: module)
        }
        .listStyle(.plain)
        .pictureScroll()
        .navigationTitle("Tidslinje")
        .safeAreaInset(edge: .bottom) {
            Button { editing = newVisit() } label: { Label("Lägg till besök", systemImage: "plus") }
                .buttonStyle(MainButtonStyle(module: module))
                .keyboardShortcut("n", modifiers: .command)
                .padding(.horizontal, Look.side).padding(.vertical, 8)
                .background(.bar)
                .accessibilityIdentifier("tidslinje-add")
        }
        .sheet(item: $shown) { e in TidslinjeDetailView(entryID: e.id, module: module) { e in shown = nil; Task { try? await Task.sleep(nanoseconds: 400_000_000); editing = e } } }
        .sheet(item: $editing) { e in TidslinjeEditView(entry: e, module: module).visaSheetFrame() }
    }

    private func newVisit() -> TimelineEntry {
        TimelineEntry(meta: Meta(personID: store.personForNew, provenance: .typed), day: today, kind: "annat", status: "klar")
    }

    private var searchAndChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Sök i besök", text: $query).accessibilityIdentifier("tidslinje-search").autocorrectionDisabled()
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
                                    .padding(.horizontal, 10).frame(minHeight: 44)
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
        Button { shown = e } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: kind.symbol).foregroundStyle(module.ink(scheme)).frame(minWidth: 24).padding(.top, 2).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    AdaptiveRow(spacing: 6) {
                        Text(verbatim: Day.shown(e.day.isEmpty ? "Utan datum" : e.day)).font(.footnote).foregroundStyle(.secondary)
                        if store.showsBoth { Text(store.name(of: e.meta.personID)).font(.footnote).foregroundStyle(.secondary) }
                        if Visa.isPlanned(e, today: today) { MarkLabel(mark: .planned, word: VisaStatus.word(e.status == "klar" ? "planerad" : e.status)) }
                    }
                    Text(e.title.isEmpty ? kind.word : e.title).font(.body).foregroundStyle(.primary)
                    if !e.contact.isEmpty { Text(e.contact).font(.subheadline).foregroundStyle(.secondary) }
                    if let c = e.cost { Text("Kostnad \(Sv.kronor(c))").font(.footnote) }
                    AdaptiveRow(spacing: 10) {
                        VisaProvenance(meta: e.meta)
                        if papers > 0 { MarkLabel(mark: .original, word: "\(papers) original") }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tidslinje-row-\(e.id)")
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { store.remove(e.id, in: \.timeline, undoWord: "Besöket") } label: { Label("Ta bort", systemImage: "trash") }
            Button { editing = e } label: { Label("Ändra", systemImage: "pencil") }.tint(module.fill)
        }
        .contextMenu {
            Button { editing = e } label: { Label("Ändra", systemImage: "pencil") }
            Button(role: .destructive) { store.remove(e.id, in: \.timeline, undoWord: "Besöket") } label: { Label("Ta bort", systemImage: "trash") }
        }
    }
}

// MARK: - The three plain lists under the visits

/// Conditions, medicines and own care, exactly as brought over — until their own parts are built.
struct TidslinjeExtraLists: View {
    @EnvironmentObject private var store: Store
    let module: Module

    var body: some View {
        let conditions = store.data.of(store.data.conditions, store.personFilter).sorted { $0.startDay > $1.startDay }
        let medicines = store.data.of(store.data.medicines, store.personFilter).sorted { ($0.inUse ? 1 : 0, $0.startDay) > ($1.inUse ? 1 : 0, $1.startDay) }
        let care = store.data.of(store.data.ownCare, store.personFilter).sorted { $0.day > $1.day }
        if !conditions.isEmpty {
            Section {
                ForEach(conditions) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.name).font(.body)
                        let period = Visa.period(c.startDay, c.endDay)
                        if !period.isEmpty { Text(period).font(.footnote).foregroundStyle(.secondary) }
                        if !c.status.isEmpty { Text("Status: \(c.status)").font(.subheadline).foregroundStyle(.secondary) }
                        Text(c.statedByDoctor ? "Angivet av läkare" : "Egen anteckning").font(.footnote)
                        VisaProvenance(meta: c.meta)
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("tidslinje-condition-\(c.id)")
                }
            } header: { VisaListHeading(text: "Hälsoärenden", count: conditions.count, module: module) }
        }
        if !medicines.isEmpty {
            Section {
                ForEach(medicines) { m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.name).font(.body)
                        if !m.substance.isEmpty { Text("Substans: \(m.substance)").font(.subheadline).foregroundStyle(.secondary) }
                        if !m.dosage.isEmpty { Text("Dos: \(m.dosage)").font(.subheadline).foregroundStyle(.secondary) }
                        Text(m.inUse ? "Används nu" : (Visa.period(m.startDay, m.endDay).isEmpty ? "Används inte nu" : Visa.period(m.startDay, m.endDay))).font(.footnote)
                        VisaProvenance(meta: m.meta)
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("tidslinje-medicine-\(m.id)")
                }
            } header: { VisaListHeading(text: "Läkemedel och behandlingar", count: medicines.count, module: module) }
        }
        if !care.isEmpty {
            Section {
                ForEach(care) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        if !c.day.isEmpty { Text(verbatim: Day.shown(c.day)).font(.footnote).foregroundStyle(.secondary) }
                        Text(c.title).font(.body)
                        if !c.types.isEmpty { Text(c.types.joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary) }
                        if !c.dosage.isEmpty { Text(c.dosage.joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary) }
                        VisaProvenance(meta: c.meta)
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("tidslinje-care-\(c.id)")
                }
            } header: { VisaListHeading(text: "Egenvård", count: care.count, module: module) }
        }
    }
}

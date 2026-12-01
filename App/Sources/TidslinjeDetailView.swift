import SwiftUI
import HealthCore

/// Everything on one visit: its text, the conditions and medicines it points to, its papers and receipts.
struct TidslinjeDetailView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let entryID: String
    let module: Module
    let edit: (TimelineEntry) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if let e = store.data.timeline.first(where: { $0.id == entryID && !$0.isRemoved }) { content(e) }
                else { ContentUnavailableView("Besöket finns inte längre", systemImage: module.symbol) }
            }
            .navigationTitle("Besök")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tidslinje-detail-done") }
            }
        }
        .visaSheetFrame()
    }

    private func content(_ e: TimelineEntry) -> some View {
        let kind = VisitKind.of(e.kind)
        let conditions = e.conditionIDs.compactMap { id in store.data.conditions.first { $0.id == id && !$0.isRemoved } }
        let medicines = store.data.medicines.filter { m in !m.isRemoved && (m.visitIDs.contains(e.id) || !Set(m.conditionIDs).isDisjoint(with: e.conditionIDs)) }
        return List {
            Section {
                Label(kind.word, systemImage: kind.symbol).font(.subheadline).foregroundStyle(module.ink(scheme))
                Text(e.title.isEmpty ? kind.word : e.title).font(.headline)
                line("Dag", e.endDay.isEmpty || e.endDay == e.day ? Day.shown(e.day) : Day.shown(e.day) + " – " + Day.shown(e.endDay))
                line("Status", VisaStatus.word(e.status))
                if !e.contact.isEmpty { line("Vem", e.contact) }
                if let c = e.cost { line("Kostnad", Sv.kronor(c)) }
                if store.showsBoth { line("Person", store.name(of: e.meta.personID)) }
                VisaProvenance(meta: e.meta)
            }
            if !e.text.isEmpty { Section("Anteckning") { RichNoteView(text: e.text, module: module, context: "Besök · " + (e.title.isEmpty ? kind.word : e.title) + " · " + e.day) { new in var x = e; x.text = new; store.put(x, in: \.timeline) } } }
            if !conditions.isEmpty {
                Section("Hälsoärenden") { ForEach(conditions) { c in Text(c.name).font(.body) } }
            }
            if !medicines.isEmpty {
                Section("Läkemedel och behandlingar") { ForEach(medicines) { m in Text(m.name + (m.dosage.isEmpty ? "" : " · " + m.dosage)).font(.body) } }
            }
            if !e.paperIDs.isEmpty {
                Section("Papper") { ForEach(e.paperIDs, id: \.self) { id in paperRow(id) } }
            }
            if !e.receiptIDs.isEmpty {
                Section("Kvitton") { ForEach(e.receiptIDs, id: \.self) { id in paperRow(id) } }
            }
            Section {
                Button { dismiss(); edit(e) } label: { Label("Ändra besök", systemImage: "pencil") }.accessibilityIdentifier("tidslinje-detail-edit")
                Button(role: .destructive) { store.remove(e.id, in: \.timeline, undoWord: "Besöket"); dismiss() } label: { Label("Ta bort besök", systemImage: "trash") }
                    .accessibilityIdentifier("tidslinje-detail-remove")
            }
        }
        .accessibilityIdentifier("tidslinje-detail")
    }

    private func line(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) { Text(name).font(.subheadline).foregroundStyle(.secondary); Text(value).font(.body) }
            .accessibilityElement(children: .combine)
    }

    private func paperRow(_ id: String) -> some View {
        HStack {
            Text(store.data.paper(id)?.title ?? "Dokument").font(.body)
            Spacer(minLength: 8)
            PaperLink(paperID: id)
        }
    }
}

import SwiftUI
import HealthCore

/// Add or change a visit: kind, day, title, who (with suggestions from the directory), cost, status, text.
struct TidslinjeEditView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let module: Module
    @State private var entry: TimelineEntry
    @State private var costText: String
    private var isNew: Bool { !store.data.timeline.contains { $0.id == entry.id } }

    init(entry: TimelineEntry, module: Module) {
        self.module = module
        _entry = State(initialValue: entry)
        _costText = State(initialValue: entry.cost.map { Sv.text($0) } ?? "")
    }

    private var dayOK: Bool { entry.day.isEmpty || Day.isValid(entry.day) }
    private var costOK: Bool { costText.trimmingCharacters(in: .whitespaces).isEmpty || Sv.number(costText).value != nil }
    private var canSave: Bool { dayOK && costOK && !(entry.title.trimmingCharacters(in: .whitespaces).isEmpty && entry.kind == "annat") }

    /// Contacts whose name matches what is typed (all of them when nothing is typed), best first.
    private var suggestions: [Contact] {
        let q = entry.contact.trimmingCharacters(in: .whitespaces).lowercased()
        let all = store.data.contacts.filter { !$0.isRemoved }.sorted { $0.name < $1.name }
        if q.isEmpty { return Array(all.prefix(6)) }
        return all.filter { $0.name.lowercased().contains(q) && $0.name.lowercased() != q }.prefix(5).map { $0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Sort", selection: $entry.kind) {
                        ForEach(VisitKind.all) { k in Label(k.word, systemImage: k.symbol).tag(k.key) }
                    }.accessibilityIdentifier("tidslinje-edit-kind")
                    TextField("Rubrik", text: $entry.title).accessibilityIdentifier("tidslinje-edit-title")
                    HStack {
                        TextField("Dag (ÅÅÅÅ-MM-DD)", text: $entry.day).accessibilityIdentifier("tidslinje-edit-day").autocorrectionDisabled()
                        Button("Idag") { entry.day = Day.today }.buttonStyle(.borderless)
                    }
                    if !dayOK { Text("Skriv dagen som 2026-11-30, eller bara månad eller år.").font(.footnote).foregroundStyle(.secondary) }
                    Picker("Status", selection: $entry.status) { ForEach(VisaStatus.all, id: \.key) { Text($0.word).tag($0.key) } }
                }
                Section("Vem") {
                    TextField("Läkare eller mottagning", text: Binding(get: { entry.contact }, set: { entry.contact = $0; entry.directoryID = "" }))
                        .accessibilityIdentifier("tidslinje-edit-contact")
                    ForEach(suggestions) { c in
                        Button { entry.contact = c.name; entry.directoryID = c.id } label: {
                            Label(c.name, systemImage: ContactKind.of(c.kind).symbol).font(.subheadline)
                        }
                        .frame(minHeight: 44)
                    }
                }
                Section("Kostnad") {
                    HStack { TextField("Belopp", text: $costText).accessibilityIdentifier("tidslinje-edit-cost").autocorrectionDisabled(); Text("kr").foregroundStyle(.secondary) }
                    if !costOK { Text("Skriv beloppet som 650 eller 1 150,50.").font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Anteckning") {
                    TextField("Vad hände?", text: $entry.text, axis: .vertical).lineLimit(3...10).accessibilityIdentifier("tidslinje-edit-text")
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt besök" : "Ändra besök")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { VisaEditToolbar(canSave: canSave, cancel: { dismiss() }, save: save) }
        }
    }

    private func save() {
        var e = entry
        e.title = e.title.trimmingCharacters(in: .whitespaces)
        e.contact = e.contact.trimmingCharacters(in: .whitespaces)
        e.day = e.day.trimmingCharacters(in: .whitespaces)
        e.cost = costText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : Sv.number(costText).value
        store.put(e, in: \.timeline)
        dismiss()
    }
}

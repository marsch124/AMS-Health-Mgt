import SwiftUI
import HealthCore

// The sheet of Kostnader (0.10): a pharmacy purchase or another cost without a visit. Data only through `Store`;
// what counts toward a high-cost protection comes from `KostnaderRules` — ungefär, the region counts what applies.

struct PaymentForm: View {
    var existing: Payment? = nil
    var personID: String = ""
    /// For a new one: "apotek" (Nytt apoteksköp) or "annat" (Ny kostnad).
    var newKind: String = "apotek"

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kostnader")

    @State private var loaded = false
    @State private var who = ""
    @State private var date = Date()
    @State private var kind = "apotek"
    @State private var amount = ""
    @State private var what = ""
    @State private var place = ""
    @State private var medicineID = ""
    @State private var counts = ""
    @State private var note = ""
    @State private var paperIDs: [String] = []

    private var isNew: Bool { existing == nil }
    private var amountValue: Double? { TandvardKronor.value(amount) }
    private var draft: Payment { Payment(day: Day.text(date), kind: kind, amount: amountValue, counts: counts) }
    private var canSave: Bool { KostnaderRules.canSave(draft) }
    private var medicines: [Medicine] {
        store.data.medicines.filter { !$0.isRemoved && ($0.meta.personID == who || who.isEmpty) }.sorted { $0.name < $1.name }
    }
    private var title: String {
        kind == "apotek" ? (isNew ? "Nytt apoteksköp" : "Ändra apoteksköp") : (isNew ? "Ny kostnad" : "Ändra kostnad")
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("payment-form-person")
                }
                Section {
                    AllergiCalendarDay(label: "Dag", date: $date, fieldID: "payment-form-day", module: m)
                    Picker("Typ", selection: $kind) {
                        Label("Apotek", systemImage: "pills").tag("apotek")
                        Label("Annat", systemImage: "ellipsis.circle").tag("annat")
                    }.pickerStyle(.segmented).accessibilityIdentifier("payment-form-kind")
                    VStack(alignment: .leading, spacing: 2) {
                        TypingRow("Belopp") {
                            HStack(spacing: 6) {
                                TextField("", text: $amount, prompt: Text(verbatim: "t.ex. 189,50")).multilineTextAlignment(.leading).autocorrectionDisabled()
                                    .accessibilityIdentifier("payment-form-amount")
                                    #if os(iOS)
                                    .keyboardType(.decimalPad)
                                    #endif
                                Text("kr").foregroundStyle(.secondary)
                            }
                        }
                        if !amount.trimmingCharacters(in: .whitespaces).isEmpty && amountValue == nil {
                            Text("Skriv ett belopp, t.ex. 1 150 eller 189,50.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    TypingRow("Vad") { TextField("", text: $what, prompt: Text(verbatim: kind == "apotek" ? "t.ex. Omeprazol 20 mg, 56 st" : "t.ex. Ortopedisk sula")).multilineTextAlignment(.leading).accessibilityIdentifier("payment-form-what") }
                    TypingRow(kind == "apotek" ? "Apotek" : "Butik eller plats") { TextField("", text: $place).multilineTextAlignment(.leading).accessibilityIdentifier("payment-form-place") }
                    if kind == "apotek" && !medicines.isEmpty {
                        Picker("Läkemedel", selection: $medicineID) {
                            Text("Inget").tag("")
                            ForEach(medicines) { Text($0.name).tag($0.id) }
                        }.accessibilityIdentifier("payment-form-medicine")
                    }
                } footer: {
                    if !canSave { Text("Dagen och ett belopp över noll behövs för att spara.") }
                }
                Section {
                    Picker("Räknas mot högkostnadsskyddet", selection: $counts) {
                        Text("Enligt typ").tag("")
                        Text("Ja").tag("ja")
                        Text("Nej").tag("nej")
                    }.accessibilityIdentifier("payment-form-counts")
                } footer: {
                    Text(countsFooter)
                }
                Section {
                    RichNoteRow("Anteckning", text: $note, module: m, minLines: 2, id: "payment-form-note")
                }
                AllergiPapers(paperIDs: $paperIDs, personID: who, idPrefix: "payment-form", footer: "Ett foto eller en PDF av kvittot. Det stannar i Dokument och läses inte av någon.")
                if let e = existing {
                    Section {
                        Button(role: .destructive) {
                            store.remove(e.id, in: \.payments, undoWord: e.kind == "apotek" ? "Köpet" : "Kostnaden")
                            dismiss()
                        } label: { Label(e.kind == "apotek" ? "Ta bort köpet" : "Ta bort kostnaden", systemImage: "trash") }
                            .accessibilityIdentifier("payment-form-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("payment-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("payment-form-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 640)
        .accessibilityIdentifier("payment-form")
    }

    /// What "Enligt typ" means for the chosen type, and the one sentence that the region has the last word.
    private var countsFooter: String {
        let byType = counts.isEmpty ? (kind == "apotek" ? "Enligt typ räknas ett apoteksköp mot högkostnadsskyddet för läkemedel." : "Enligt typ räknas en annan kostnad inte.") : ""
        return [byType, "Appen räknar ungefär. " + KostnaderRules.regionCounts].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func load() {
        guard !loaded else { return }
        if let e = existing {
            who = e.meta.personID; kind = e.kind; amount = e.amount.map { Sv.text($0) } ?? ""; what = e.what; place = e.place
            medicineID = e.medicineIDs.first ?? ""; counts = e.counts; note = e.note; paperIDs = e.paperIDs
            date = Day.date(e.day) ?? Day.date(Day.today) ?? Date()
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            kind = newKind
            date = Day.date(Day.today) ?? Date()
        }
        loaded = true
    }

    private func save() {
        var x = existing ?? Payment(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = Day.text(date); x.kind = kind; x.amount = amountValue; x.what = afTrim(what); x.place = afTrim(place)
        x.medicineIDs = (kind == "apotek" && !medicineID.isEmpty) ? [medicineID] : []
        x.counts = counts; x.note = afTrim(note); x.paperIDs = paperIDs
        if isNew { x.meta.personID = who }
        guard KostnaderRules.canSave(x) else { return }
        store.put(x, in: \.payments)
        dismiss()
    }
}

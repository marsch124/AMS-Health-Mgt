import SwiftUI
import HealthCore

/// Add or change a visit: kind, day, title, who (with suggestions from the directory), cost, status, text.
struct TidslinjeEditView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let module: Module
    @State private var entry: TimelineEntry
    @State private var costText: String
    /// 0.11: the receipt of the fee. `receiptCost` is the text the "Från kvittot" mark belongs to; `offer` a different figure the receipt shows.
    @StateObject private var fill = ReceiptFill()
    @State private var receiptCost: String?
    @State private var offer: String?
    @Environment(\.colorScheme) private var scheme
    /// The person's cases (and any case the visit already points to), to pick from.
    private var ownCases: [Condition] {
        store.data.conditions.filter { !$0.isRemoved && ($0.meta.personID == entry.meta.personID || entry.meta.personID.isEmpty || entry.conditionIDs.contains($0.id)) }
            .sorted { ($0.endDay.isEmpty ? 0 : 1, $0.name) < ($1.endDay.isEmpty ? 0 : 1, $1.name) }
    }
    private var isNew: Bool { !store.data.timeline.contains { $0.id == entry.id } }

    /// `preLinked`: a case (Hälsoärende) the visit belongs to from the start — used by the case folder's "Lägg till besök".
    init(entry: TimelineEntry, module: Module, preLinked: String = "") {
        self.module = module
        var entry = entry
        if !preLinked.isEmpty, !entry.conditionIDs.contains(preLinked) { entry.conditionIDs.append(preLinked) }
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
                    TextField("Rubrik", text: $entry.title).multilineTextAlignment(.leading).accessibilityIdentifier("tidslinje-edit-title").macTypingRow("Rubrik")
                    HStack {
                        TextField("Dag (ÅÅÅÅ-MM-DD)", text: $entry.day).multilineTextAlignment(.leading).accessibilityIdentifier("tidslinje-edit-day").autocorrectionDisabled().macTypingRow("Dag (ÅÅÅÅ-MM-DD)")
                        Button("Idag") { entry.day = Day.today }.buttonStyle(.borderless)
                    }
                    if !dayOK { Text("Skriv dagen som 2026-11-30, eller bara månad eller år.").font(.footnote).foregroundStyle(.secondary) }
                    Picker("Status", selection: $entry.status) { ForEach(VisaStatus.all, id: \.key) { Text($0.word).tag($0.key) } }
                    if entry.day > Day.today, Day.isExact(entry.day), entry.status == "klar" {
                        Text("Dagen ligger framåt. Välj Bokad eller Planerad.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if !ownCases.isEmpty {
                    Section("Hör till ärende") {
                        ForEach(ownCases) { c in
                            Button {
                                if entry.conditionIDs.contains(c.id) { entry.conditionIDs.removeAll { $0 == c.id } } else { entry.conditionIDs.append(c.id) }
                            } label: {
                                HStack {
                                    Image(systemName: entry.conditionIDs.contains(c.id) ? Mark.selected.symbol : "square").foregroundStyle(module.ink(scheme))
                                    Text(c.name).foregroundStyle(.primary)
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(entry.conditionIDs.contains(c.id) ? .isSelected : [])
                            .accessibilityIdentifier("tidslinje-edit-case-\(c.id)")
                        }
                    }
                }
                Section("Vem") {
                    TextField("Läkare eller mottagning", text: Binding(get: { entry.contact }, set: { entry.contact = $0; entry.directoryID = "" })).multilineTextAlignment(.leading).macTypingRow("Läkare eller mottagning")
                        .accessibilityIdentifier("tidslinje-edit-contact")
                    ForEach(suggestions) { c in
                        Button { entry.contact = c.name; entry.directoryID = c.id } label: {
                            Label(c.name, systemImage: ContactKind.of(c.kind).symbol).font(.subheadline)
                        }
                        .frame(minHeight: 44)
                    }
                }
                Section("Kostnad") {
                    HStack { TextField("Belopp", text: $costText).multilineTextAlignment(.leading).accessibilityIdentifier("tidslinje-edit-cost").autocorrectionDisabled().macTypingRow("Belopp"); Text("kr").foregroundStyle(.secondary) }
                    if !costOK { Text("Skriv beloppet som 650 eller 1 150,50.").font(.footnote).foregroundStyle(.secondary) }
                    if let rc = receiptCost, rc == costText { MarkLabel(mark: .fromReceipt).accessibilityIdentifier("tidslinje-edit-cost-mark") }
                    if let o = offer, o != costText {
                        ReceiptOffer(word: "Kvittot visar \(o) kr.") { costText = o; receiptCost = o; offer = nil }.accessibilityIdentifier("tidslinje-edit-cost-offer")
                    }
                    KvittoPickButton(module: module, id: "tidslinje-edit-read-receipt") { fill.pick($0) }
                    ReceiptFillStatus(fill: fill)
                    if (Sv.number(costText).value ?? 0) > 0 {
                        Picker("Räknas mot högkostnadsskyddet", selection: $entry.ceiling) {
                            Text("Enligt typ").tag("")
                            Text("Ja").tag("ja")
                            Text("Nej").tag("nej")
                        }.accessibilityIdentifier("tidslinje-edit-ceiling")
                    }
                }
                Section("Anteckning") {
                    RichNoteRow("Vad hände?", text: $entry.text, module: Modules.module("tidslinje"), minLines: 4, id: "tidslinje-edit-text")
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt besök" : "Ändra besök")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { VisaEditToolbar(canSave: canSave, cancel: { dismiss() }, save: save) }
            .onAppear {
                fill.onRead = { r in
                    guard let t = r.total, t > 0 else { return }
                    let text = Sv.text(t)
                    if costText.trimmingCharacters(in: .whitespaces).isEmpty { costText = text; receiptCost = text; offer = nil } else { offer = text }
                }
            }
        }
    }

    private func save() {
        var e = entry
        e.title = e.title.trimmingCharacters(in: .whitespaces)
        e.contact = e.contact.trimmingCharacters(in: .whitespaces)
        e.day = e.day.trimmingCharacters(in: .whitespaces)
        e.cost = costText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : Sv.number(costText).value
        if (e.cost ?? 0) <= 0 { e.ceiling = "" }
        if let id = fill.file(person: e.meta.personID, store: store), !e.receiptIDs.contains(id) { e.receiptIDs.append(id) }
        store.put(e, in: \.timeline)
        dismiss()
    }
}

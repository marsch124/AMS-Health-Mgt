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
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var secondOpen = false
    @State private var counts = ""
    @State private var note = ""
    @State private var paperIDs: [String] = []
    // 0.11 Kvitto: what a read receipt adds (the rows, the pharmacy's own total, where each value stood, the photo not yet filed).
    @State private var lines: [PaymentLine] = []
    @State private var originalLines: [PaymentLine] = []
    @State private var pharmacyTotal: Double?
    @State private var readBy = ""
    @State private var spots: [String: ReadSpot] = [:]
    @State private var readOriginal: ReceiptReading?
    @State private var photo: KvittoFile?
    @State private var photoImage: CGImage?
    @State private var readNote: String?
    @State private var reading = false
    @State private var highlight: String?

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
                    HStack {
                        KvittoPickButton(module: m, id: "payment-form-read") { files in
                            guard let first = files.first else { return }
                            readReceipt(first)
                            if files.count > 1 { store.showToast("Bara det första kvittot lästes här. Läs flera på en gång med Läs kvitto på sidan Kostnader.") }
                        }
                        if reading { ProgressView().controlSize(.small); Text("Läser kvittot …").font(.footnote).foregroundStyle(.secondary) }
                        Spacer()
                    }.frame(minHeight: 44)
                    if let note = readNote { Label(note, systemImage: Mark.fromReceipt.symbol).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("payment-form-read-note") }
                    if photoImage != nil { KvittoPhoto(image: photoImage, spot: highlight.flatMap { spots[$0] }, module: m).frame(maxHeight: 320) }
                    HStack {
                        AllergiCalendarDay(label: "Dag", date: $date, fieldID: "payment-form-day", module: m)
                        KvittoMark(key: "day", spots: spots, isRead: readOriginal.map { $0.day == Day.text(date) } ?? true, highlight: $highlight)
                    }
                    Picker("Typ", selection: $kind) {
                        Label("Apotek", systemImage: "pills").tag("apotek")
                        Label("Annat", systemImage: "ellipsis.circle").tag("annat")
                    }.pickerStyle(.segmented).accessibilityIdentifier("payment-form-kind")
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) { TypingRow("Belopp") {
                            HStack(spacing: 6) {
                                TextField("", text: $amount, prompt: Text(verbatim: "t.ex. 189,50")).multilineTextAlignment(.leading).autocorrectionDisabled()
                                    .accessibilityIdentifier("payment-form-amount")
                                    #if os(iOS)
                                    .keyboardType(.decimalPad)
                                    #endif
                                Text("kr").foregroundStyle(.secondary)
                            }
                        }
                            KvittoMark(key: "amount", spots: spots, isRead: readOriginal.map { $0.total == amountValue } ?? true, highlight: $highlight)
                        }
                        if !amount.trimmingCharacters(in: .whitespaces).isEmpty && amountValue == nil {
                            Text("Skriv ett belopp, t.ex. 1 150 eller 189,50.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    TypingRow("Vad") { TextField("", text: $what, prompt: Text(verbatim: kind == "apotek" ? "t.ex. Omeprazol 20 mg, 56 st" : "t.ex. Ortopedisk sula")).multilineTextAlignment(.leading).accessibilityIdentifier("payment-form-what") }
                    HStack(alignment: .firstTextBaseline) {
                        TypingRow(kind == "apotek" ? "Apotek" : "Butik eller plats") { TextField("", text: $place).multilineTextAlignment(.leading).accessibilityIdentifier("payment-form-place") }
                        KvittoMark(key: "place", spots: spots, isRead: readOriginal.map { $0.place == place } ?? true, highlight: $highlight)
                    }
                    if kind == "apotek" && lines.isEmpty && !medicines.isEmpty {
                        SearchPickButton(title: "Läkemedel", items: PickLists.keeping(medicineID, [PickLists.none("Inget")] + PickLists.medicines(medicines), word: "Läkemedlet finns inte i listan längre"), chosen: [medicineID], tint: m.ink(scheme), words: .swedish,
                                         key: "payment-form-medicine", isOpen: $listOpen) { medicineID = $0 }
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
                if kind == "apotek" && (!lines.isEmpty || readOriginal != nil) {
                    Section {
                        KvittoLinesEditor(lines: $lines, original: originalLines, spots: spots, highlight: $highlight, medicines: medicines, idPrefix: "payment-form", module: m, listOpen: $secondOpen)
                        HStack(alignment: .firstTextBaseline) {
                            KvittoAmountField(label: "Apotekets summa hittills", value: $pharmacyTotal, id: "payment-form-pharmacy-total")
                            KvittoMark(key: "pharmacyTotal", spots: spots, isRead: readOriginal.map { $0.pharmacyTotal == pharmacyTotal } ?? true, highlight: $highlight)
                        }
                        KvittoPharmacyLine(printed: pharmacyTotal, appFigure: KvittoSave.appFigure(for: currentPayment, store: store))
                    } header: { PartHeading(text: "Rader på kvittot", module: m) } footer: {
                        Text("Bara receptrader räknas mot högkostnadsskyddet för läkemedel, ungefär. Receptfritt räknas inte.")
                    }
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
            .groupedFormLook().navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen || secondOpen).accessibilityIdentifier("payment-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen || secondOpen).accessibilityIdentifier("payment-form-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 640)
        .accessibilityIdentifier("payment-form")
    }

    /// What "Enligt typ" means for the chosen type, and the one sentence that the region has the last word.
    private var countsFooter: String { KvittoRules.countsFooter(kind: kind, counts: counts) }

    private func load() {
        guard !loaded else { return }
        if let e = existing {
            who = e.meta.personID; kind = e.kind; amount = e.amount.map { Sv.text($0) } ?? ""; what = e.what; place = e.place
            medicineID = e.medicineIDs.first ?? ""; counts = e.counts; note = e.note; paperIDs = e.paperIDs
            lines = e.lines; originalLines = e.lines; pharmacyTotal = e.pharmacyTotal; readBy = e.readBy; spots = e.spots
            loadPhotoForSpots()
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
        x.lines = kind == "apotek" ? lines : []; x.pharmacyTotal = kind == "apotek" ? pharmacyTotal : nil
        if let r = readOriginal { x.readBy = r.readBy; x.spots = spots } else { x.readBy = readBy; x.spots = spots }
        if isNew { x.meta.personID = who }
        guard KostnaderRules.canSave(x) else { return }
        // The photo is filed only now (nothing read is kept before Spara); a prescription row takes one "uttag kvar" off.
        KvittoSave.save(x, photo: photo, store: store)
        dismiss()
    }

    /// The purchase as the form stands now (for the pharmacy check; never saved).
    private var currentPayment: Payment {
        var x = existing ?? Payment(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.meta.personID = who; x.day = Day.text(date); x.kind = kind; x.amount = amountValue; x.lines = lines; x.pharmacyTotal = pharmacyTotal; x.counts = counts
        return x
    }

    /// "Läs kvitto" inside the form: the first receipt fills the form; nothing is saved until Spara.
    private func readReceipt(_ file: (bytes: Data, ext: String)) {
        reading = true
        photo = KvittoFile(bytes: file.bytes, ext: file.ext)
        ImportEngine.shared.attach(store)
        Task {
            let o = await KvittoReader.read(file.bytes)
            let r = o.reading
            kind = r.kind
            if Day.isExact(r.day), let d = Day.date(r.day) { date = d }
            if let t = r.total { amount = Sv.text(t) }
            if !r.place.isEmpty { place = r.place }
            let draft = KvittoRules.draft(from: r, person: who, medicines: store.data.medicines)
            lines = draft.lines; originalLines = draft.lines; pharmacyTotal = r.pharmacyTotal
            if !draft.what.isEmpty { what = draft.what }
            readBy = r.readBy
            spots = draft.spots
            if let t = spots.removeValue(forKey: "total") { spots["amount"] = t }
            readOriginal = r
            photoImage = o.image
            readNote = o.note
            highlight = nil
            reading = false
        }
    }

    /// A purchase read earlier: its photo is shown again so the marks can point at their spots.
    private func loadPhotoForSpots() {
        guard let e = existing, !e.spots.isEmpty else { return }
        let files: [Data] = e.paperIDs.compactMap { id in store.data.paper(id).flatMap { $0.kind == "kvitto" ? store.papers.read($0) : nil } }
        Task {
            photoImage = await Task.detached { () -> CGImage? in
                for b in files { if let page = ImportPages.render(b, pages: 1...1).first { return page } }
                return nil
            }.value
        }
    }
}

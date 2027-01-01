import SwiftUI
import HealthCore

// The three sheets of Tandvård (0.6, "tandform" lane). The page opens them with `.sheet { … }`.
// Data only through `Store`; every rule comes from `TandvardRules` / `DentalKind` / `ToothState` / `ToothSurface`.

private func tvTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

/// A day field with its "Idag" button and the wrong-day line under it.
private struct TandvardDayField: View {
    let label: String
    @Binding var text: String
    let fieldID: String, todayID: String
    /// true = an empty field is fine.
    var emptyOK = false
    /// true = only a whole day (ÅÅÅÅ-MM-DD) counts; false = the app's own day rule (`Day.isValid`).
    var exact = false

    private var ok: Bool {
        let t = tvTrim(text)
        if emptyOK && t.isEmpty { return true }
        return exact ? Day.isExact(t) : Day.isValid(t)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // The name stays in sight when the field is filled in (a placeholder alone disappears).
            LabeledContent(label) {
                HStack(spacing: 10) {
                    TextField("", text: $text, prompt: Text("ÅÅÅÅ-MM-DD")).labelsHidden().multilineTextAlignment(.leading).accessibilityIdentifier(fieldID).autocorrectionDisabled().macTypingRow("")
                        #if os(iOS)
                        .keyboardType(.numbersAndPunctuation)
                        #endif
                    Button("Idag") { text = Day.today }.buttonStyle(.borderless).accessibilityIdentifier(todayID)
                }
            }
            if !ok { Text("Skriv ÅÅÅÅ-MM-DD.").font(.footnote).foregroundStyle(.secondary) }
        }
    }
}

/// One kronor field: empty = not said; the Swedish decimal comma is accepted.
private struct TandvardKronorField: View {
    let label: String
    @Binding var text: String
    let fieldID: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(label) {
                HStack(spacing: 6) {
                    TextField("", text: $text).multilineTextAlignment(.leading).accessibilityIdentifier(fieldID).autocorrectionDisabled().macTypingRow("")
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    Text("kr").foregroundStyle(.secondary)
                }
            }
            if !TandvardKronor.ok(text) { Text("Skriv ett belopp, t.ex. 1 150 eller 1150,50.").font(.footnote).foregroundStyle(.secondary) }
        }
    }
}

enum TandvardKronor {
    static func ok(_ text: String) -> Bool { tvTrim(text).isEmpty || value(text) != nil }
    /// nil for empty or unreadable.
    static func value(_ text: String) -> Double? {
        let t = tvTrim(text).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
        guard !t.isEmpty else { return nil }
        let r = Sv.number(t)
        guard r.comparator.isEmpty, let v = r.value, v >= 0 else { return nil }
        return v
    }
}

// MARK: - Ny åtgärd / Ändra åtgärd

/// "Ny åtgärd" / "Ändra åtgärd": one thing done at the dentist's. `existing` nil = a new one for `store.personForNew`
/// (or `personID` when given), with these teeth and this visit filled in from the start.
/// 0.6.1: built the way Apple's own forms work — a date picker instead of a typed day, teeth picked by tapping a
/// small chart instead of typing numbers, the visit right under the day (choosing one sets the day).
struct TandvardWorkForm: View {
    var existing: DentalWork? = nil
    var personID: String = ""
    var presetTeeth: [Int] = []
    var presetVisitID: String = ""

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("tandvard")

    @State private var loaded = false
    @State private var who = ""
    @State private var kind = "undersokning"
    @State private var dayDate = Date()
    @State private var showCalendar = false
    /// An old record whose day is only a month or a year keeps its day as text (a date picker would invent a day).
    @State private var partialDay = ""
    @State private var teeth: Set<Int> = []
    @State private var surfaces: Set<String> = []
    @State private var material = ""
    @State private var code = ""
    @State private var conditionCode = ""
    @State private var price = ""
    @State private var reference = ""
    @State private var support = ""
    @State private var pockets = ""
    @State private var bleeding = ""
    @State private var visitID = ""
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var note = ""
    /// 0.11: a receipt read into Pris / Referenspris / Ersättning; `receiptFilled` holds the text each mark belongs to.
    @StateObject private var fill = ReceiptFill()
    @State private var receiptFilled: [String: String] = [:]
    @State private var receiptOffers: [String: String] = [:]

    private var isNew: Bool { existing == nil }
    private var kindInfo: DentalKind { DentalKind.of(kind) }
    private var orderedTeeth: [Int] { teeth.sorted() }
    private var visits: [TimelineEntry] { TandvardRules.visits(store.data, person: who) }
    private var amountsOK: Bool { TandvardKronor.ok(price) && TandvardKronor.ok(reference) && TandvardKronor.ok(support) }
    private var canSave: Bool { (partialDay.isEmpty || Day.isValid(tvTrim(partialDay))) && amountsOK }
    /// Days are Swedish calendar days everywhere in the app; the picker must count the same way.
    private static let stockholm = TimeZone(identifier: "Europe/Stockholm") ?? .current
    private static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = stockholm; c.locale = Locale(identifier: "sv_SE"); return c }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("tandvard-form-person")
                }
                Section {
                    Picker("Vad gjordes?", selection: $kind) {
                        ForEach(DentalKind.all) { k in Label(k.word, systemImage: k.symbol).tag(k.key) }
                    }.accessibilityIdentifier("tandvard-form-kind")
                    if partialDay.isEmpty {
                        // The day reads as everywhere in the app (2026-12-01, the day always with two figures); a tap opens
                        // Apple's calendar right under the row, as in Apple's own Calendar and Reminders.
                        LabeledContent("Dag") {
                            Button { withAnimation { showCalendar.toggle() } } label: {
                                Text(verbatim: Day.text(dayDate)).monospacedDigit()
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain).foregroundStyle(showCalendar ? m.ink(scheme) : Color.primary)
                            .accessibilityIdentifier("tandvard-form-day")
                        }
                        if showCalendar {
                            DatePicker("Dag", selection: $dayDate, displayedComponents: .date)
                                .datePickerStyle(.graphical).labelsHidden()
                                .environment(\.locale, Locale(identifier: "sv_SE")).environment(\.timeZone, Self.stockholm).environment(\.calendar, Self.calendar)
                                .accessibilityIdentifier("tandvard-form-calendar")
                        }
                    } else {
                        TandvardDayField(label: "Dag", text: $partialDay, fieldID: "tandvard-form-day", todayID: "tandvard-form-today")
                    }
                    // A visit that is no longer in the list (removed) must not be dropped silently on save.
                    SearchPickButton(title: "Vid besök", items: PickLists.keeping(visitID, [PickLists.none("Inget besök")] + PickLists.visits(visits, untitled: "Tandläkarbesök"), word: "Besöket finns inte längre"),
                                     chosen: [visitID], tint: m.ink(scheme), words: .swedish, key: "tandvard-form-visit", isOpen: $listOpen) { visitID = $0 }
                }
                Section {
                    TandkartaView(teeth: TandvardRules.chart(store.data, person: who), selected: .constant(nil), picked: $teeth, compact: true)
                    HStack {
                        Text(verbatim: "Gäller: " + TandvardRules.teethText(orderedTeeth)).font(.subheadline.weight(.semibold)).accessibilityIdentifier("tandvard-form-teeth-read")
                        Spacer()
                        if !teeth.isEmpty { Button("Rensa") { teeth = [] }.buttonStyle(.borderless).accessibilityIdentifier("tandvard-form-teeth-clear") }
                    }
                } header: {
                    Text("Tänder")
                } footer: {
                    Text("Tryck på de tänder åtgärden gäller; tryck igen för att ta bort en. Ingen vald = hela munnen.")
                }
                if kindInfo.perTooth {
                    // One row per surface: five switches in one row's stack sat on top of each other on iPhone.
                    Section("Ytor på tanden") {
                        ForEach(ToothSurface.all) { s in
                            Toggle(s.word, isOn: Binding(get: { surfaces.contains(s.key) }, set: { on in if on { surfaces.insert(s.key) } else { surfaces.remove(s.key) } }))
                                .accessibilityIdentifier("tandvard-form-surface-\(s.key)")
                        }
                    }
                }
                Section {
                    TypingRow("Material") { TextField("", text: $material).multilineTextAlignment(.leading).accessibilityIdentifier("tandvard-form-material") }
                }
                Section {
                    TypingRow("Åtgärdskod") { TextField("", text: $code).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("tandvard-form-code") }
                    TypingRow("Tillståndskod") { TextField("", text: $conditionCode).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("tandvard-form-condition") }
                    KvittoPickButton(module: m, id: "tandvard-form-read-receipt") { fill.pick($0) }
                    ReceiptFillStatus(fill: fill)
                    TandvardKronorField(label: "Pris", text: $price, fieldID: "tandvard-form-price")
                    receiptHints("price", current: price) { price = $0 }
                    TandvardKronorField(label: "Referenspris", text: $reference, fieldID: "tandvard-form-reference")
                    receiptHints("reference", current: reference) { reference = $0 }
                    TandvardKronorField(label: "Ersättning", text: $support, fieldID: "tandvard-form-support")
                    receiptHints("support", current: support) { support = $0 }
                } header: {
                    Text("Från kvittot")
                } footer: {
                    Text("Skriv bara av det som står på kvittot. Ersättning är det Försäkringskassan betalat.")
                }
                if kind == "tandkott" {
                    Section {
                        TypingRow("Fickor på 4 mm eller mer (antal, som det står)") { TextField("", text: $pockets).multilineTextAlignment(.leading).accessibilityIdentifier("tandvard-form-pockets") }
                        TypingRow("Blödning (som det står, t.ex. 8 %)") { TextField("", text: $bleeding).multilineTextAlignment(.leading).accessibilityIdentifier("tandvard-form-bleeding") }
                    } footer: {
                        Text("Bara det som står på papperet från tandhygienisten.")
                    }
                }
                Section {
                    RichNoteRow("Anteckning", text: $note, module: m, minLines: 2, id: "tandvard-form-note")
                }
                if let e = existing {
                    Section {
                        Button("Ta bort åtgärden", role: .destructive) {
                            store.remove(e.id, in: \.dentalWorks, undoWord: "Åtgärden")
                            dismiss()
                        }.accessibilityIdentifier("tandvard-form-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny åtgärd" : "Ändra åtgärd")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)   // the number keypad has no "done" key
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("tandvard-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("tandvard-form-save") }
            }
            .onAppear { load(); fill.onRead = { receiptRead($0) } }
            .onChange(of: who) { _, _ in if isNew, !visits.contains(where: { $0.id == visitID }) { visitID = "" } }
            // The work was done at the visit: choosing one moves the day to the visit's day.
            .onChange(of: visitID) { _, id in if loaded, partialDay.isEmpty { takeDay(fromVisit: id) } }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 500, minHeight: 720)
    }

    /// The mark "Från kvittot" while the field still holds what the receipt gave, or the receipt's other figure to take.
    @ViewBuilder private func receiptHints(_ key: String, current: String, use: @escaping (String) -> Void) -> some View {
        if let t = receiptFilled[key], t == current { MarkLabel(mark: .fromReceipt).accessibilityIdentifier("tandvard-form-\(key)-mark") }
        if let o = receiptOffers[key], o != current {
            ReceiptOffer(word: "Kvittot visar \(o) kr.") { use(o); receiptFilled[key] = o; receiptOffers[key] = nil }.accessibilityIdentifier("tandvard-form-\(key)-offer")
        }
    }

    /// Empty fields take the reading (and carry the mark); a field that already holds something else is only offered the figure.
    private func receiptRead(_ r: ReceiptReading) {
        func take(_ key: String, _ v: Double?, _ current: String, _ set: (String) -> Void) {
            guard let v, v >= 0 else { return }
            let text = Sv.text(v)
            if tvTrim(current).isEmpty { set(text); receiptFilled[key] = text; receiptOffers[key] = nil } else { receiptOffers[key] = text }
        }
        take("price", r.price ?? r.total, price) { price = $0 }
        take("reference", r.referencePrice, reference) { reference = $0 }
        take("support", r.support, support) { support = $0 }
    }

    private func takeDay(fromVisit id: String) {
        guard let v = visits.first(where: { $0.id == id }), Day.isExact(v.day), let d = Day.date(v.day) else { return }
        dayDate = d
    }

    private func load() {
        guard !loaded else { return }
        if let e = existing {
            who = e.meta.personID; kind = e.kind; teeth = Set(e.teeth.filter(TandvardRules.isTooth))
            if Day.isExact(e.day), let d = Day.date(e.day) { dayDate = d } else if !e.day.isEmpty { partialDay = e.day }
            surfaces = Set(e.surfaces); material = e.material; code = e.code; conditionCode = e.conditionCode
            price = e.price.map { Sv.text($0) } ?? ""; reference = e.referencePrice.map { Sv.text($0) } ?? ""; support = e.support.map { Sv.text($0) } ?? ""
            pockets = e.pockets; bleeding = e.bleeding; visitID = e.visitID; note = e.note
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            // With no tooth given, the commonest thing done to the whole mouth; with a tooth, the commonest for one tooth.
            kind = presetTeeth.isEmpty ? "undersokning" : "fyllning"
            dayDate = Day.date(Day.today) ?? Date()
            teeth = Set(presetTeeth.filter(TandvardRules.isTooth))
            visitID = presetVisitID
            takeDay(fromVisit: presetVisitID)
        }
        loaded = true
    }

    private func save() {
        var x = existing ?? DentalWork(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = kind; x.day = partialDay.isEmpty ? Day.text(dayDate) : tvTrim(partialDay); x.teeth = orderedTeeth
        // Surfaces only mean something for a kind done on a tooth; kept in the dentist's order M D O B L.
        x.surfaces = kindInfo.perTooth ? ToothSurface.all.map(\.key).filter { surfaces.contains($0) } : []
        x.material = tvTrim(material); x.code = tvTrim(code); x.conditionCode = tvTrim(conditionCode)
        x.price = TandvardKronor.value(price); x.referencePrice = TandvardKronor.value(reference); x.support = TandvardKronor.value(support)
        x.pockets = kind == "tandkott" ? tvTrim(pockets) : ""; x.bleeding = kind == "tandkott" ? tvTrim(bleeding) : ""
        x.visitID = visitID; x.note = tvTrim(note)
        if isNew { x.meta.personID = who }
        if let id = fill.file(person: x.meta.personID, store: store), !x.paperIDs.contains(id) { x.paperIDs.append(id) }
        store.put(x, in: \.dentalWorks)
        dismiss()
    }
}

// MARK: - Tand 36

/// "Tand 36": what is known about one tooth of one person (its state and a note).
struct TandvardToothSheet: View {
    let personID: String
    let fdi: Int

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("tandvard")

    @State private var loaded = false
    @State private var state = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(verbatim: TandvardRules.place(fdi) + " · " + TandvardRules.sort(fdi)).font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("tandvard-tooth-place")
                    Picker("Läge", selection: $state) { ForEach(ToothState.all) { Text($0.word).tag($0.key) } }.accessibilityIdentifier("tandvard-tooth-state")
                    RichNoteRow("Anteckning", text: $note, module: m, minLines: 2, id: "tandvard-tooth-note")
                } footer: {
                    Text("Utan val räknas tanden som ”Finns”. En tandutdragning eller ett implantat du lagt in som åtgärd visas av sig själv.")
                }
            }
            .groupedFormLook().navigationTitle(Text(verbatim: "Tand \(fdi)"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tandvard-tooth-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().accessibilityIdentifier("tandvard-tooth-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 440, minHeight: 320)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let t = TandvardRules.toothRecord(fdi, store.data, person: personID) { state = t.state; note = t.note }
    }

    private func save() {
        var t = TandvardRules.toothRecord(fdi, store.data, person: personID)
            ?? Tooth(id: Tooth.id(person: personID, fdi: fdi), meta: Meta(personID: personID, provenance: .typed, now: Date(), by: store.operatorName), fdi: fdi)
        t.state = state; t.note = tvTrim(note)
        store.put(t, in: \.teeth)
        dismiss()
    }
}

// MARK: - Mitt tandvårdsstöd

/// "Mitt tandvårdsstöd": the first day of the person's period and whether they have dental care at a fixed price.
struct TandvardSupportSheet: View {
    let personID: String

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("tandvard")

    @State private var loaded = false
    @State private var start = ""
    @State private var subscription = false

    private var person: Person? { store.data.person(personID) }
    // The sums count twelve months from the first day, so only a whole day is saved (or none).
    private var startOK: Bool { tvTrim(start).isEmpty || Day.isExact(tvTrim(start)) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TandvardDayField(label: "Perioden började", text: $start,
                                     fieldID: "tandvard-support-start", todayID: "tandvard-support-today", emptyOK: true, exact: true)
                    Toggle("Jag har tandvård till fast pris (Frisktandvård)", isOn: $subscription).accessibilityIdentifier("tandvard-support-subscription")
                } footer: {
                    Text("Perioden är tolv månader. Skriv startdagen om du vet den — fältet kan lämnas tomt.")
                }
            }
            .groupedFormLook().navigationTitle("Mitt tandvårdsstöd")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tandvard-support-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!startOK || person == nil).accessibilityIdentifier("tandvard-support-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 440, minHeight: 300)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let p = person { start = p.dentalPeriodStart; subscription = p.dentalSubscription }
    }

    private func save() {
        guard var p = person else { return }
        p.dentalPeriodStart = tvTrim(start); p.dentalSubscription = subscription
        store.put(p, in: \.people)
        dismiss()
    }
}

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
                    TextField("", text: $text, prompt: Text("ÅÅÅÅ-MM-DD")).labelsHidden().multilineTextAlignment(.trailing).accessibilityIdentifier(fieldID).autocorrectionDisabled()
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
                    TextField("", text: $text).multilineTextAlignment(.trailing).accessibilityIdentifier(fieldID).autocorrectionDisabled()
                        #if os(iOS)
                        .keyboardType(.numbersAndPunctuation)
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
    @State private var kind = "fyllning"
    @State private var day = ""
    @State private var teethText = ""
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
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var kindInfo: DentalKind { DentalKind.of(kind) }
    private var parsed: [Int] { TandvardRules.parseTeeth(teethText) }
    /// Numbers in the text that are not a tooth ("19").
    private var notTeeth: [String] {
        var out: [String] = []
        for piece in teethText.split(whereSeparator: { !$0.isNumber }) {
            let s = String(piece)
            if let n = Int(s), TandvardRules.isTooth(n) { continue }
            if !out.contains(s) { out.append(s) }
        }
        return out
    }
    private var visits: [TimelineEntry] { TandvardRules.visits(store.data, person: who) }
    private var amountsOK: Bool { TandvardKronor.ok(price) && TandvardKronor.ok(reference) && TandvardKronor.ok(support) }
    private var canSave: Bool { Day.isValid(tvTrim(day)) && amountsOK }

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
                    TandvardDayField(label: "Dag", text: $day, fieldID: "tandvard-form-day", todayID: "tandvard-form-today")
                    VStack(alignment: .leading, spacing: 2) {
                        LabeledContent("Tänder") {
                            TextField("", text: $teethText, prompt: Text("t.ex. 36, 37")).labelsHidden().multilineTextAlignment(.trailing)
                                .accessibilityIdentifier("tandvard-form-teeth").autocorrectionDisabled()
                                #if os(iOS)
                                .keyboardType(.numbersAndPunctuation)
                                #endif
                        }
                        Text("Tandens nummer, flera med komma. Tomt = hela munnen.").font(.footnote).foregroundStyle(.secondary)
                        ForEach(notTeeth, id: \.self) { Text("\($0) är inget tandnummer.").font(.footnote).foregroundStyle(.secondary) }
                        Text(verbatim: "Gäller: " + TandvardRules.teethText(parsed)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("tandvard-form-teeth-read")
                    }
                    LabeledContent("Material") { TextField("", text: $material).multilineTextAlignment(.trailing).accessibilityIdentifier("tandvard-form-material") }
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
                    LabeledContent("Åtgärdskod") { TextField("", text: $code).multilineTextAlignment(.trailing).autocorrectionDisabled().accessibilityIdentifier("tandvard-form-code") }
                    LabeledContent("Tillståndskod") { TextField("", text: $conditionCode).multilineTextAlignment(.trailing).autocorrectionDisabled().accessibilityIdentifier("tandvard-form-condition") }
                    TandvardKronorField(label: "Pris", text: $price, fieldID: "tandvard-form-price")
                    TandvardKronorField(label: "Referenspris", text: $reference, fieldID: "tandvard-form-reference")
                    TandvardKronorField(label: "Ersättning", text: $support, fieldID: "tandvard-form-support")
                } header: {
                    Text("Från kvittot")
                } footer: {
                    Text("Skriv bara av det som står på kvittot. Ersättning är det Försäkringskassan betalat.")
                }
                if kind == "tandkott" {
                    Section {
                        LabeledContent("Fickor på 4 mm eller mer (antal, som det står)") { TextField("", text: $pockets).multilineTextAlignment(.trailing).accessibilityIdentifier("tandvard-form-pockets") }
                        LabeledContent("Blödning (som det står, t.ex. 8 %)") { TextField("", text: $bleeding).multilineTextAlignment(.trailing).accessibilityIdentifier("tandvard-form-bleeding") }
                    } footer: {
                        Text("Bara det som står på papperet från tandhygienisten.")
                    }
                }
                Section {
                    Picker("Vid besök", selection: $visitID) {
                        Text("Inget besök").tag("")
                        ForEach(visits) { v in Text(verbatim: v.day + " · " + v.title).tag(v.id) }
                        // A visit that is no longer in the list (removed) must not be dropped silently on save.
                        if !visitID.isEmpty, !visits.contains(where: { $0.id == visitID }) { Text("Besöket finns inte längre").tag(visitID) }
                    }.accessibilityIdentifier("tandvard-form-visit")
                    LabeledContent("Anteckning") { TextField("", text: $note, axis: .vertical).lineLimit(2...6).multilineTextAlignment(.trailing).accessibilityIdentifier("tandvard-form-note") }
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
            .formStyle(.grouped).navigationTitle(isNew ? "Ny åtgärd" : "Ändra åtgärd")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tandvard-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).disabled(!canSave).accessibilityIdentifier("tandvard-form-save") }
            }
            .onAppear(perform: load)
            .onChange(of: who) { _, _ in if isNew, !visits.contains(where: { $0.id == visitID }) { visitID = "" } }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: 640)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = e.kind; day = e.day; teethText = e.teeth.map(String.init).joined(separator: ", ")
            surfaces = Set(e.surfaces); material = e.material; code = e.code; conditionCode = e.conditionCode
            price = e.price.map { Sv.text($0) } ?? ""; reference = e.referencePrice.map { Sv.text($0) } ?? ""; support = e.support.map { Sv.text($0) } ?? ""
            pockets = e.pockets; bleeding = e.bleeding; visitID = e.visitID; note = e.note
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            // With no tooth given, the commonest thing done to the whole mouth; with a tooth, the commonest for one tooth.
            kind = presetTeeth.isEmpty ? "undersokning" : "fyllning"
            day = Day.today
            teethText = presetTeeth.map(String.init).joined(separator: ", ")
            visitID = presetVisitID
        }
    }

    private func save() {
        var x = existing ?? DentalWork(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = kind; x.day = tvTrim(day); x.teeth = parsed
        // Surfaces only mean something for a kind done on a tooth; kept in the dentist's order M D O B L.
        x.surfaces = kindInfo.perTooth ? ToothSurface.all.map(\.key).filter { surfaces.contains($0) } : []
        x.material = tvTrim(material); x.code = tvTrim(code); x.conditionCode = tvTrim(conditionCode)
        x.price = TandvardKronor.value(price); x.referencePrice = TandvardKronor.value(reference); x.support = TandvardKronor.value(support)
        x.pockets = kind == "tandkott" ? tvTrim(pockets) : ""; x.bleeding = kind == "tandkott" ? tvTrim(bleeding) : ""
        x.visitID = visitID; x.note = tvTrim(note)
        if isNew { x.meta.personID = who }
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
                    LabeledContent("Anteckning") { TextField("", text: $note, axis: .vertical).lineLimit(2...6).multilineTextAlignment(.trailing).accessibilityIdentifier("tandvard-tooth-note") }
                } footer: {
                    Text("Utan val räknas tanden som ”Finns”. En tandutdragning eller ett implantat du lagt in som åtgärd visas av sig själv.")
                }
            }
            .formStyle(.grouped).navigationTitle(Text(verbatim: "Tand \(fdi)"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tandvard-tooth-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).accessibilityIdentifier("tandvard-tooth-save") }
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
            .formStyle(.grouped).navigationTitle("Mitt tandvårdsstöd")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tandvard-support-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).disabled(!startOK || person == nil).accessibilityIdentifier("tandvard-support-save") }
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

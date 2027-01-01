import SwiftUI
import HealthCore

// The sheets of Sömn (1.3, lane "sida"): a problem, a thing tried, a snoring note, an aid and the goal. Each is a grouped Form with
// Avbryt / Spara (Escape = Avbryt on the Mac), days as 2026-12-01 with Apple's calendar, Swedish words. Data only through `Store`.
// Tone: nothing is coloured by how a night went; the choices are plain chips in the part's colour.

private let somnModule = Modules.module("somn")
private func somnTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

/// A round-cornered choice: part colour full when chosen, outlined when not. Never red or amber.
struct SomnChip: View {
    let word: String
    var symbol: String? = nil
    let on: Bool
    let id: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            Group { if let symbol { Label(word, systemImage: symbol) } else { Text(word) } }
                .font(.subheadline).lineLimit(1).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 7)
                .foregroundStyle(on ? Color.white : somnModule.ink(scheme))
                .background(on ? somnModule.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(somnModule.ink(scheme), lineWidth: on ? 0 : 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

private struct SomnPersonRow: View {
    @Binding var who: String
    let id: String
    @EnvironmentObject private var store: Store
    var body: some View {
        if store.data.livePeople.count > 1 {
            Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier(id)
        }
    }
}

/// "Hjälpte / Hjälpte lite / Hjälpte inte / Inte sagt".
private struct SomnHelpedChips: View {
    @Binding var helped: String
    let prefix: String
    var body: some View {
        ChipFlow(spacing: 6) {
            ForEach(SleepHelped.all, id: \.key) { h in
                SomnChip(word: h.word, on: helped == h.key, id: "\(prefix)-helped-\(h.key.isEmpty ? "none" : h.key)") { helped = h.key }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("\(prefix)-helped")
    }
}

// MARK: - Nytt problem / Ändra problem

struct SleepProblemForm: View {
    var existing: SleepProblem? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var kind = "somna"
    @State private var fromDate = Date()
    @State private var fromPartial = ""
    @State private var going = true
    @State private var toDate = Date()
    @State private var toPartial = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var fromText: String { fromPartial.isEmpty ? Day.text(fromDate) : somnTrim(fromPartial) }
    private var toText: String { going ? "" : (toPartial.isEmpty ? Day.text(toDate) : somnTrim(toPartial)) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: fromPartial) && KroppsvardDayRow.isOK(partial: toPartial) }

    var body: some View {
        NavigationStack {
            Form {
                SomnPersonRow(who: $who, id: "somn-problemform-person").disabled(!isNew)
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(SleepProblemKind.all, id: \.key) { k in SomnChip(word: k.word, on: kind == k.key, id: "somn-problemform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("somn-problemform-kind")
                } header: { Text("Vad det gäller") }
                Section {
                    KroppsvardDayRow(label: "Sedan", date: $fromDate, partial: $fromPartial, fieldID: "somn-problemform-from", m: somnModule)
                    Toggle("Finns kvar", isOn: $going.animation()).accessibilityIdentifier("somn-problemform-going")
                    if !going { KroppsvardDayRow(label: "Till", date: $toDate, partial: $toPartial, fieldID: "somn-problemform-to", m: somnModule) }
                }
                Section { RichNoteRow("Anteckning", text: $note, module: somnModule, minLines: 2, id: "somn-problemform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort problemet", role: .destructive) {
                            store.remove(e.id, in: \.sleepProblems, undoWord: "Problemet")
                            dismiss()
                        }.accessibilityIdentifier("somn-problemform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt problem" : "Ändra problem")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("somn-problemform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("somn-problemform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(somnModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("somn-problemform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = e.kind; note = e.note
            KroppsvardDayRow.load(e.fromDay, date: &fromDate, partial: &fromPartial)
            going = e.toDay.isEmpty
            if !going { KroppsvardDayRow.load(e.toDay, date: &toDate, partial: &toPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            fromDate = Day.date(Day.today) ?? Date(); toDate = fromDate
        }
    }

    private func save() {
        var x = existing ?? SleepProblem(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = kind; x.fromDay = fromText; x.toDay = toText; x.note = somnTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.sleepProblems)
        dismiss()
    }
}

// MARK: - Det jag provat (one thing tried against a problem)

struct SleepAttemptForm: View {
    let problemID: String
    /// nil = a new one; else the place in `tried`.
    var index: Int? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var what = ""
    @State private var medicineID = ""
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var helped = ""

    private var problem: SleepProblem? { store.data.sleepProblems.first { $0.id == problemID && !$0.isRemoved } }
    private var isNew: Bool { index == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : somnTrim(partialDay) }
    private var medicines: [Medicine] { problem.map { SleepRules.sleepMedicines(store.data, person: $0.meta.personID) } ?? [] }
    private var canSave: Bool { problem != nil && !somnTrim(what).isEmpty && KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Vad") {
                        TextField("", text: $what, prompt: Text("t.ex. Ingen skärm efter 21")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("somn-attemptform-what").macTypingRow("")
                    }
                    if !medicines.isEmpty || !medicineID.isEmpty {
                        SearchPickButton(title: "Eller ett läkemedel du har", items: PickLists.keeping(medicineID, [PickLists.none("Inget")] + PickLists.medicines(medicines), word: "Läkemedlet finns inte i listan längre"), chosen: [medicineID], tint: somnModule.ink(scheme), words: .swedish,
                                         key: "somn-attemptform-medicine", isOpen: $listOpen) { medicineID = $0 }
                        .onChange(of: medicineID) { _, id in
                            if let med = medicines.first(where: { $0.id == id }) { what = med.name }
                        }
                    }
                } header: { Text("Det jag provat") } footer: {
                    Text("Skriv med egna ord, eller välj ett läkemedel som redan finns under Läkemedel.")
                }
                Section {
                    KroppsvardDayRow(label: "Sedan", date: $dayDate, partial: $partialDay, fieldID: "somn-attemptform-day", m: somnModule)
                }
                Section {
                    SomnHelpedChips(helped: $helped, prefix: "somn-attemptform")
                } header: { Text("Hjälpte det?") }
                if isNew == false {
                    Section {
                        Button("Ta bort det här", role: .destructive) { removeThis() }.accessibilityIdentifier("somn-attemptform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Det jag provat" : "Ändra det jag provat")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("somn-attemptform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("somn-attemptform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(somnModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 480)
        .accessibilityIdentifier("somn-attemptform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let i = index, let a = problem?.tried[safe: i] {
            what = a.what; medicineID = a.medicineID; helped = a.helped
            KroppsvardDayRow.load(a.day, date: &dayDate, partial: &partialDay)
        } else {
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        guard var p = problem else { return }
        // The link to a medicine stays while the words are its name; one that left the list stays as long as neither was changed.
        let before = index.flatMap { p.tried[safe: $0] }
        let gone = !medicines.contains { $0.id == medicineID } && before?.medicineID == medicineID && before?.what == somnTrim(what)
        let linked = gone || medicines.contains { $0.id == medicineID && $0.name == somnTrim(what) }
        let a = SleepAttempt(what: somnTrim(what), medicineID: linked ? medicineID : "", day: dayText, helped: helped)
        if let i = index, p.tried.indices.contains(i) { p.tried[i] = a } else { p.tried.append(a) }
        store.put(p, in: \.sleepProblems)
        dismiss()
    }

    private func removeThis() {
        guard var p = problem, let i = index, p.tried.indices.contains(i) else { return }
        p.tried.remove(at: i)
        store.put(p, in: \.sleepProblems)
        dismiss()
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Ny anteckning om snarkning

struct SnoreForm: View {
    var existing: SnoreNote? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var kind = "snarkning"
    @State private var by = "jag"
    @State private var loud = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : somnTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                SomnPersonRow(who: $who, id: "somn-snoreform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Natten", date: $dayDate, partial: $partialDay, fieldID: "somn-snoreform-day", m: somnModule)
                    ChipFlow(spacing: 6) {
                        ForEach(SnoreKind.all, id: \.key) { k in SomnChip(word: k.word, on: kind == k.key, id: "somn-snoreform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("somn-snoreform-kind")
                } header: { Text("Vad märktes") }
                Section {
                    ChipFlow(spacing: 6) {
                        SomnChip(word: "Jag märkte det", on: by == "jag", id: "somn-snoreform-by-jag") { by = "jag" }
                        SomnChip(word: "Någon annan märkte det", on: by == "annan", id: "somn-snoreform-by-annan") { by = "annan" }
                    }
                } header: { Text("Vem märkte det") }
                Section {
                    ChipFlow(spacing: 6) {
                        SomnChip(word: "Inte sagt", on: loud.isEmpty, id: "somn-snoreform-loud-none") { loud = "" }
                        SomnChip(word: "Svagt", on: loud == "lite", id: "somn-snoreform-loud-lite") { loud = "lite" }
                        SomnChip(word: "Högt", on: loud == "mycket", id: "somn-snoreform-loud-mycket") { loud = "mycket" }
                    }
                } header: { Text("Hur hördes det") }
                Section { RichNoteRow("Anteckning", text: $note, module: somnModule, minLines: 2, id: "somn-snoreform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort anteckningen", role: .destructive) {
                            store.remove(e.id, in: \.snoreNotes, undoWord: "Anteckningen")
                            dismiss()
                        }.accessibilityIdentifier("somn-snoreform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny anteckning om snarkning" : "Ändra anteckning")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("somn-snoreform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("somn-snoreform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(somnModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 600)
        .accessibilityIdentifier("somn-snoreform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = e.kind; by = e.who; loud = e.loud; note = e.note
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? SnoreNote(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.kind = kind; x.who = by; x.loud = loud; x.note = somnTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.snoreNotes)
        dismiss()
    }
}

// MARK: - Nytt hjälpmedel

struct SleepAidForm: View {
    var existing: SleepAid? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var kind = "cpap"
    @State private var name = ""
    @State private var fromDate = Date()
    @State private var fromPartial = ""
    @State private var going = true
    @State private var toDate = Date()
    @State private var toPartial = ""
    @State private var helped = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var fromText: String { fromPartial.isEmpty ? Day.text(fromDate) : somnTrim(fromPartial) }
    private var toText: String { going ? "" : (toPartial.isEmpty ? Day.text(toDate) : somnTrim(toPartial)) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: fromPartial) && KroppsvardDayRow.isOK(partial: toPartial) }

    var body: some View {
        NavigationStack {
            Form {
                SomnPersonRow(who: $who, id: "somn-aidform-person").disabled(!isNew)
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(SleepAidKind.all, id: \.key) { k in SomnChip(word: k.word, symbol: k.symbol, on: kind == k.key, id: "somn-aidform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("somn-aidform-kind")
                    LabeledContent("Namn eller modell") {
                        TextField("", text: $name, prompt: Text("t.ex. Sömnregistrering hemma")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("somn-aidform-name").macTypingRow("")
                    }
                } header: { Text("Vilket hjälpmedel") }
                Section {
                    KroppsvardDayRow(label: "Från", date: $fromDate, partial: $fromPartial, fieldID: "somn-aidform-from", m: somnModule)
                    Toggle("Används fortfarande", isOn: $going.animation()).accessibilityIdentifier("somn-aidform-going")
                    if !going { KroppsvardDayRow(label: "Till", date: $toDate, partial: $toPartial, fieldID: "somn-aidform-to", m: somnModule) }
                }
                Section {
                    SomnHelpedChips(helped: $helped, prefix: "somn-aidform")
                } header: { Text("Hjälpte det?") }
                Section { RichNoteRow("Anteckning", text: $note, module: somnModule, minLines: 2, id: "somn-aidform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort hjälpmedlet", role: .destructive) {
                            store.remove(e.id, in: \.sleepAids, undoWord: "Hjälpmedlet")
                            dismiss()
                        }.accessibilityIdentifier("somn-aidform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt hjälpmedel" : "Ändra hjälpmedel")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("somn-aidform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("somn-aidform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(somnModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 640)
        .accessibilityIdentifier("somn-aidform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = e.kind; name = e.name; helped = e.helped; note = e.note
            KroppsvardDayRow.load(e.fromDay, date: &fromDate, partial: &fromPartial)
            going = e.toDay.isEmpty
            if !going { KroppsvardDayRow.load(e.toDay, date: &toDate, partial: &toPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            fromDate = Day.date(Day.today) ?? Date(); toDate = fromDate
        }
    }

    private func save() {
        var x = existing ?? SleepAid(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = kind; x.name = somnTrim(name); x.fromDay = fromText; x.toDay = toText; x.helped = helped; x.note = somnTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.sleepAids)
        dismiss()
    }
}

// MARK: - Mitt mål (hours of sleep, in 15-minute steps)

struct SleepGoalForm: View {
    let personID: String

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var minutes = SleepRules.defaultGoalMinutes

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $minutes, in: 180...720, step: 15) {
                        Text(verbatim: SleepRules.duration(minutes)).font(.title3.weight(.semibold)).monospacedDigit().accessibilityIdentifier("somn-goalform-value")
                    }
                    .accessibilityIdentifier("somn-goalform-stepper")
                } header: { Text("Mitt mål för sömn") } footer: {
                    Text("Målet är ditt eget. Det syns som ett streck mot nattens timmar och ger varken betyg eller färg. Steg om 15 minuter.")
                }
            }
            .groupedFormLook().navigationTitle("Mitt mål")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("somn-goalform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().accessibilityIdentifier("somn-goalform-save") }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                minutes = SleepRules.goalMinutes(store.data, person: personID)
            }
        }
        .tint(somnModule.ink(scheme))
        .macSheetFrame(minWidth: 460, minHeight: 280)
        .accessibilityIdentifier("somn-goalform")
    }

    private func save() {
        guard var p = store.data.person(personID) else { dismiss(); return }
        p.sleepGoalMinutes = minutes
        store.put(p, in: \.people)
        dismiss()
    }
}

import SwiftUI
import HealthCore

// The sheets of Kost (1.2, lane "sida"): a meal, the food plan and a diet. Each is a grouped Form with Avbryt / Spara
// (Escape = Avbryt on the Mac), a day shown as 2026-12-01 with Apple's calendar, Swedish words. Data only through `Store`.
// Tone: nothing here is coloured by what was eaten; the plan words are plain chips in the part's colour.

private let kostModule = Modules.module("kost")
private func kostTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

/// A round-cornered choice: part colour full when chosen, outlined when not. Never red or amber.
struct KostChip: View {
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
                .foregroundStyle(on ? Color.white : kostModule.ink(scheme))
                .background(on ? kostModule.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(kostModule.ink(scheme), lineWidth: on ? 0 : 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

private struct KostPersonRow: View {
    @Binding var who: String
    let id: String
    @EnvironmentObject private var store: Store
    var body: some View {
        if store.data.livePeople.count > 1 {
            Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier(id)
        }
    }
}

/// A many-line box (one rule per line). Plain text; Enter = new line.
private struct KostLinesBox: View {
    @Binding var text: String
    let id: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        TextEditor(text: $text)
            .font(.body).frame(minHeight: 120).scrollContentBackground(.hidden)
            .padding(6).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.15)))
            .accessibilityIdentifier(id)
    }
}

private func clockOK(_ t: String) -> Bool {
    let s = kostTrim(t)
    if s.isEmpty { return true }
    let p = s.split(separator: ":", omittingEmptySubsequences: false)
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), p[1].count == 2 else { return false }
    return (0...23).contains(h) && (0...59).contains(m)
}
private func clockNormal(_ t: String) -> String {
    let s = kostTrim(t)
    guard !s.isEmpty else { return "" }
    let p = s.split(separator: ":")
    return String(format: "%02d:%@", Int(p[0]) ?? 0, String(p[1]))
}

// MARK: - Ny måltid / Ändra måltid

struct MealForm: View {
    var existing: MealNote? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var time = ""
    @State private var kind = "frukost"
    @State private var text = ""
    @State private var plan = ""
    @State private var symptoms = Set<String>()
    @ObservedObject private var engine = ImportEngine.shared
    @State private var askRead = false
    @State private var reading = false
    @State private var readProblem: String?
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : kostTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) && clockOK(time) }
    /// The live meal when editing (a photo read changes it while the sheet is open).
    private var live: MealNote? { existing.flatMap { e in store.data.meals.first { $0.id == e.id && !$0.isRemoved } } ?? existing }

    var body: some View {
        NavigationStack {
            Form {
                KostPersonRow(who: $who, id: "kost-mealform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "kost-mealform-day", m: kostModule)
                    VStack(alignment: .leading, spacing: 2) {
                        TypingRow("Klockan") {
                            TextField("", text: $time, prompt: Text("t.ex. 12:30")).multilineTextAlignment(.leading).autocorrectionDisabled()
                                .accessibilityIdentifier("kost-mealform-time")
                        }
                        if !clockOK(time) { Text("Skriv klockan så här: 12:30.").font(.footnote).foregroundStyle(.secondary) }
                    }
                    ChipFlow(spacing: 6) {
                        ForEach(MealKind.all, id: \.key) { k in KostChip(word: k.word, symbol: k.symbol, on: kind == k.key, id: "kost-mealform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("kost-mealform-kind")
                    LabeledContent("Vad") {
                        TextField("", text: $text, prompt: Text("t.ex. Fisk, potatis och sallad")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("kost-mealform-text").macTypingRow("")
                    }
                } header: { Text("Måltiden") }
                Section {
                    ChipFlow(spacing: 6) {
                        KostChip(word: "Enligt min plan", on: plan == "ja", id: "kost-mealform-plan-ja") { plan = "ja" }
                        KostChip(word: "Utanför min plan", on: plan == "nej", id: "kost-mealform-plan-nej") { plan = "nej" }
                        KostChip(word: "Inte sagt", on: plan.isEmpty, id: "kost-mealform-plan-none") { plan = "" }
                    }
                } header: { Text("Min plan") } footer: {
                    Text("Du väljer själv, eller låter bli. Det har ingen färg och ingen räkning.")
                }
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(FoodSymptom.all, id: \.key) { s in
                            KostChip(word: s.word, on: symptoms.contains(s.key), id: "kost-mealform-sym-\(s.key)") {
                                if symptoms.contains(s.key) { symptoms.remove(s.key) } else { symptoms.insert(s.key) }
                            }
                        }
                    }
                } header: { Text("Det jag skrivit efter maten") } footer: {
                    Text("Det är det du själv känt. Appen säger aldrig att maten orsakade något.")
                }
                Section { RichNoteRow("Anteckning", text: $note, module: kostModule, minLines: 2, id: "kost-mealform-note") }
                if let e = existing {
                    Section {
                        if let m = live, !m.file.isEmpty || !m.foods.isEmpty { PlateResultCard(meal: m) }
                        KostPhotoButton(person: e.meta.personID, mealID: e.id) { saved in
                            var m = live ?? e; m.file = saved.file; m.sha256 = saved.sha256
                            store.put(m, in: \.meals)
                        }
                        if let m = live, !m.file.isEmpty, KostPhotos.canRead(engine) {
                            Button {
                                askRead = true
                            } label: { Label(reading ? "Claude läser …" : "Läs fotot med Claude", systemImage: "text.viewfinder") }
                                .disabled(reading).accessibilityIdentifier("kost-mealform-read")
                                .confirmationDialog("Läs fotot med Claude?", isPresented: $askRead, titleVisibility: .visible) {
                                    Button("Läs fotot") {
                                        reading = true; readProblem = nil
                                        Task {
                                            let r = await KostPhotos.read(m, store: store)
                                            reading = false
                                            if case .failure(let p) = r { readProblem = p.text }
                                        }
                                    }
                                    Button("Avbryt", role: .cancel) {}
                                } message: { Text(KostPhotos.costLine + " Fotot och dina matplansrader skickas till Claude.") }
                            if let readProblem { Text(readProblem).font(.footnote).foregroundStyle(.secondary) }
                        }
                    } header: { Text("Foto") } footer: {
                        Text("Fotot stannar i appen. Claude kan lista vad som syns och jämföra med din plan, om du ber om det; du ser kostnaden först.")
                    }
                    Section {
                        Button("Ta bort måltiden", role: .destructive) {
                            store.remove(e.id, in: \.meals, undoWord: "Måltiden")
                            dismiss()
                        }.accessibilityIdentifier("kost-mealform-remove")
                    }
                } else {
                    Section { Text("Ett foto kan läggas till när måltiden är sparad.").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny måltid" : "Ändra måltid")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("kost-mealform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("kost-mealform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(kostModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 640)
        .accessibilityIdentifier("kost-mealform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; time = e.time; kind = e.kind; text = e.text; plan = e.plan; symptoms = Set(e.symptoms); note = e.note
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = live ?? MealNote(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.time = clockNormal(time); x.kind = kind; x.text = kostTrim(text); x.plan = plan
        x.symptoms = FoodSymptom.all.map(\.key).filter { symptoms.contains($0) }; x.note = kostTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.meals)
        dismiss()
    }
}

// MARK: - Min matplan (a new version, or a correction of one)

struct FoodPlanForm: View {
    var existing: FoodPlan? = nil
    var personID: String? = nil
    /// A new version starts from these lines (the plan in force), so only the changes are typed.
    var startFrom: [String] = []

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var lines = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : kostTrim(partialDay) }
    private var parsed: [String] { lines.split(whereSeparator: \.isNewline).map { kostTrim(String($0)) }.filter { !$0.isEmpty } }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) && !parsed.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                KostPersonRow(who: $who, id: "kost-planform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Gäller från", date: $dayDate, partial: $partialDay, fieldID: "kost-planform-day", m: kostModule)
                }
                Section {
                    KostLinesBox(text: $lines, id: "kost-planform-lines")
                } header: { Text("Min matplan") } footer: {
                    Text("En regel på varje rad, med dina egna ord. Det är din plan: appen ändrar den aldrig och bedömer den inte. En ny version sparas som ny; den gamla finns kvar under Tidigare planer.")
                }
                Section { RichNoteRow("Anteckning", text: $note, module: kostModule, minLines: 2, id: "kost-planform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort den här versionen", role: .destructive) {
                            store.remove(e.id, in: \.foodPlans, undoWord: "Planen")
                            dismiss()
                        }.accessibilityIdentifier("kost-planform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny version av planen" : "Ändra planen")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("kost-planform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("kost-planform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(kostModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 520)
        .accessibilityIdentifier("kost-planform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; lines = e.lines.joined(separator: "\n"); note = e.note
            KroppsvardDayRow.load(e.validFrom, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            lines = startFrom.joined(separator: "\n")
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? FoodPlan(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.validFrom = dayText; x.lines = parsed; x.note = kostTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.foodPlans)
        dismiss()
    }
}

// MARK: - Ny ordination / Ändra ordination

struct DietForm: View {
    var existing: DietPlan? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var name = ""
    @State private var statedBy = "dietist"
    @State private var fromDate = Date()
    @State private var fromPartial = ""
    @State private var going = true
    @State private var toDate = Date()
    @State private var toPartial = ""
    @State private var rules = ""
    @State private var caseID = ""
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var fromText: String { fromPartial.isEmpty ? Day.text(fromDate) : kostTrim(fromPartial) }
    private var toText: String { going ? "" : (toPartial.isEmpty ? Day.text(toDate) : kostTrim(toPartial)) }
    private var canSave: Bool { !kostTrim(name).isEmpty && KroppsvardDayRow.isOK(partial: fromPartial) && KroppsvardDayRow.isOK(partial: toPartial) }
    private var cases: [Condition] { store.data.of(store.data.conditions, who).sorted { $0.name < $1.name } }

    var body: some View {
        NavigationStack {
            Form {
                KostPersonRow(who: $who, id: "kost-dietform-person").disabled(!isNew)
                Section {
                    LabeledContent("Namn") {
                        TextField("", text: $name, prompt: Text("t.ex. Lågfodmap")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("kost-dietform-name").macTypingRow("")
                    }
                    ChipFlow(spacing: 6) {
                        ForEach(DietSource.all, id: \.key) { s in KostChip(word: s.word, on: statedBy == s.key, id: "kost-dietform-by-\(s.key)") { statedBy = s.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("kost-dietform-by")
                } header: { Text("Vem har sagt det") }
                Section {
                    KroppsvardDayRow(label: "Från", date: $fromDate, partial: $fromPartial, fieldID: "kost-dietform-from", m: kostModule)
                    Toggle("Pågår fortfarande", isOn: $going.animation()).accessibilityIdentifier("kost-dietform-going")
                    if !going { KroppsvardDayRow(label: "Till", date: $toDate, partial: $toPartial, fieldID: "kost-dietform-to", m: kostModule) }
                }
                Section {
                    RichNoteRow("Vad det betyder i praktiken", text: $rules, module: kostModule, minLines: 3, id: "kost-dietform-rules")
                } footer: { Text("Med läkarens eller dietistens ord, så som du fick det.") }
                if !cases.isEmpty {
                    Section {
                        SearchPickButton(title: "Hör till ärende", items: PickLists.keeping(caseID, [PickLists.none("Inget")] + PickLists.cases(cases), word: "Ärendet finns inte längre"), chosen: [caseID],
                                         tint: kostModule.ink(scheme), words: .swedish, key: "kost-dietform-case", isOpen: $listOpen) { caseID = $0 }
                    }
                }
                Section { RichNoteRow("Anteckning", text: $note, module: kostModule, minLines: 2, id: "kost-dietform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort ordinationen", role: .destructive) {
                            store.remove(e.id, in: \.diets, undoWord: "Ordinationen")
                            dismiss()
                        }.accessibilityIdentifier("kost-dietform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny ordination" : "Ändra ordination")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("kost-dietform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("kost-dietform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(kostModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 600)
        .accessibilityIdentifier("kost-dietform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; name = e.name; statedBy = e.statedBy; rules = e.rules; caseID = e.caseID; note = e.note
            KroppsvardDayRow.load(e.fromDay, date: &fromDate, partial: &fromPartial)
            going = e.toDay.isEmpty
            if !going { KroppsvardDayRow.load(e.toDay, date: &toDate, partial: &toPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            fromDate = Day.date(Day.today) ?? Date(); toDate = fromDate
        }
    }

    private func save() {
        var x = existing ?? DietPlan(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.name = kostTrim(name); x.statedBy = statedBy; x.fromDay = fromText; x.toDay = toText
        x.rules = kostTrim(rules); x.caseID = caseID; x.note = kostTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.diets)
        dismiss()
    }
}

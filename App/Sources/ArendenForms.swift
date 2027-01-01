import SwiftUI
import HealthCore
#if os(iOS)
import UIKit
#else
import AppKit
#endif

// The sheets of Hälsoärenden. Every one has Avbryt / Spara (Escape cancels on the Mac).

enum ArendenOpen {
    /// Hands a step's text to the PARAGON task app on this device. Only ever called from the "Lägg även i PARAGON" switch.
    static func paragon(_ text: String) {
        guard let url = ArendenRules.paragonURL(text: text) else { return }
        #if os(iOS)
        UIApplication.shared.open(url)
        #else
        NSWorkspace.shared.open(url)
        #endif
    }
}

/// A day field: "ÅÅÅÅ-MM-DD" with an "Idag" button; empty is allowed when `optional`.
/// A field with its label always visible (a filled field never loses its name).
struct ArendeLabeled<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.footnote).foregroundStyle(.secondary)
            content()
        }
    }
}

struct ArendeDayField: View {
    let title: String
    @Binding var day: String
    var optional = false
    var id: String
    static func ok(_ day: String, optional: Bool) -> Bool { day.isEmpty ? optional : Day.isExact(day) }
    var body: some View {
        HStack(spacing: 12) {
            LabeledContent(title.components(separatedBy: [",", "("]).first?.trimmingCharacters(in: .whitespaces) ?? title) {
                TextField("ÅÅÅÅ-MM-DD", text: $day).autocorrectionDisabled().multilineTextAlignment(.leading).accessibilityIdentifier(id).macTypingRow("ÅÅÅÅ-MM-DD")
            }
            Button("Idag") { day = Day.today }.buttonStyle(.borderless).frame(minHeight: 44)
        }
        if !Self.ok(day.trimmingCharacters(in: .whitespaces), optional: optional) {
            Text("Skriv dagen som 2026-11-30.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

private struct SheetShell<Content: View>: View {
    let title: String
    let canSave: Bool
    var waiting = false
    let cancel: () -> Void
    let save: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        NavigationStack {
            Form { content() }
                .tint(Modules.module("arenden").ink(scheme))
                .groupedFormLook().navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { VisaEditToolbar(canSave: canSave, waiting: waiting, cancel: cancel, save: save) }
        }
        .macSheetFrame(minWidth: 460, minHeight: 380)
    }
}

// MARK: - The case itself

struct ArendeForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var c: Condition
    @State private var typesText: String
    let onRemoved: () -> Void
    init(condition: Condition, onRemoved: @escaping () -> Void = {}) {
        _c = State(initialValue: condition); _typesText = State(initialValue: condition.types.joined(separator: ", ")); self.onRemoved = onRemoved
    }
    private var isNew: Bool { !store.data.conditions.contains { $0.id == c.id } }
    private var canSave: Bool {
        !c.name.trimmingCharacters(in: .whitespaces).isEmpty
            && ArendeDayField.ok(c.startDay.trimmingCharacters(in: .whitespaces), optional: true) && ArendeDayField.ok(c.endDay.trimmingCharacters(in: .whitespaces), optional: true)
    }
    var body: some View {
        SheetShell(title: isNew ? "Nytt ärende" : "Ändra ärendet", canSave: canSave, cancel: { dismiss() }, save: save) {
            Section {
                TypingRow("Namn") { TextField("", text: $c.name).multilineTextAlignment(.leading).accessibilityIdentifier("arenden-form-name") }
                TypingRow("Typ") { TextField("flera med komma", text: $typesText).multilineTextAlignment(.leading).accessibilityIdentifier("arenden-form-types") }
                ArendeDayField(title: "Startdag (ÅÅÅÅ-MM-DD)", day: $c.startDay, optional: true, id: "arenden-form-start")
                ArendeDayField(title: "Slutdag, tom = pågår", day: $c.endDay, optional: true, id: "arenden-form-end")
                TypingRow("Status") { TextField("som du skriver den", text: $c.status).multilineTextAlignment(.leading).accessibilityIdentifier("arenden-form-status") }
            }
            Section("Beskrivning") {
                RichNoteRow("Beskrivning", text: $c.text, module: Modules.module("arenden"), minLines: 3, id: "arenden-form-text")
                RichNoteRow("Följder", text: $c.consequences, module: Modules.module("arenden"), minLines: 2, id: "arenden-form-consequences")
            }
            Section {
                Toggle("Angivet av läkare", isOn: $c.statedByDoctor).accessibilityIdentifier("arenden-form-doctor")
                TypingRow("ICD-10") { TextField("", text: $c.icd10).autocorrectionDisabled().multilineTextAlignment(.leading).accessibilityIdentifier("arenden-form-icd") }
            } footer: {
                Text("Skriv bara av en kod som står på ett papper.")
            }
            if !isNew {
                Section {
                    Button("Ta bort ärendet", role: .destructive) {
                        store.remove(c.id, in: \.conditions, undoWord: "Ärendet"); dismiss(); onRemoved()
                    }.accessibilityIdentifier("arenden-form-remove")
                }
            }
        }
    }
    private func save() {
        var x = c
        x.name = x.name.trimmingCharacters(in: .whitespaces)
        x.types = typesText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        x.startDay = x.startDay.trimmingCharacters(in: .whitespaces); x.endDay = x.endDay.trimmingCharacters(in: .whitespaces)
        x.icd10 = x.icd10.trimmingCharacters(in: .whitespaces)
        store.put(x, in: \.conditions)
        dismiss()
    }
}

// MARK: - A next step

struct ArendeStepForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let condition: Condition
    @State private var text = ""
    @State private var due = ""
    @State private var toParagon = false
    private var canSave: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && ArendeDayField.ok(due.trimmingCharacters(in: .whitespaces), optional: true) }
    var body: some View {
        SheetShell(title: "Nytt steg", canSave: canSave, cancel: { dismiss() }, save: save) {
            Section {
                TextField("Vad ska göras?", text: $text, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...5).accessibilityIdentifier("arenden-step-text").macTypingRow("Vad ska göras?")
                ArendeDayField(title: "Senast (ÅÅÅÅ-MM-DD), kan lämnas tom", day: $due, optional: true, id: "arenden-step-day")
            }
            Section {
                Toggle("Lägg även i PARAGON", isOn: $toParagon).accessibilityIdentifier("arenden-step-paragon")
            } footer: {
                Text("Texten du skrev skickas till din uppgiftsapp PARAGON på den här enheten.")
            }
        }
    }
    private func save() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        store.put(CaseNote(meta: Meta(personID: condition.meta.personID, provenance: .typed), conditionID: condition.id, kind: "steg", day: Day.today, text: t,
                           dueDay: due.trimmingCharacters(in: .whitespaces)), in: \.caseNotes)
        dismiss()
        if toParagon { ArendenOpen.paragon(t) }
    }
}

// MARK: - A question for the next visit

struct ArendeQuestionForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let conditions: [Condition]
    @State private var text = ""
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var pickedID = ""
    private var target: Condition? { conditions.first { $0.id == pickedID } ?? conditions.first }
    var body: some View {
        SheetShell(title: "Ny fråga", canSave: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && target != nil, waiting: listOpen, cancel: { dismiss() }, save: save) {
            Section {
                TextField("Fråga till nästa besök", text: $text, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...6).accessibilityIdentifier("arenden-question-text").macTypingRow("Fråga till nästa besök")
                if conditions.count > 1 {
                    SearchPickButton(title: "Ärende", items: PickLists.cases(conditions), chosen: [target?.id ?? ""], tint: Modules.module("arenden").ink(scheme), words: .swedish, key: "arenden-question-case", isOpen: $listOpen) { pickedID = $0 }
                }
            }
        }
    }
    private func save() {
        guard let c = target else { return }
        store.put(CaseNote(meta: Meta(personID: c.meta.personID, provenance: .typed), conditionID: c.id, kind: "fraga", day: Day.today,
                           text: text.trimmingCharacters(in: .whitespacesAndNewlines)), in: \.caseNotes)
        dismiss()
    }
}

/// "Ställd": what the doctor answered, and at which visit it was asked.
struct ArendeAnswerForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let note: CaseNote
    let visits: [TimelineEntry]
    @Environment(\.colorScheme) private var scheme
    @State private var answer = ""
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var visitID = ""
    var body: some View {
        SheetShell(title: "Vad svarade läkaren?", canSave: true, waiting: listOpen, cancel: { dismiss() }, save: save) {
            Section { Text(note.text).font(.body) }
            Section {
                RichNoteRow("Svar, kan lämnas tomt", text: $answer, module: Modules.module("arenden"), minLines: 3, id: "arenden-answer-text")
                if !visits.isEmpty {
                    SearchPickButton(title: "Ställd vid besök", items: [PickLists.none("Inget besök")] + PickLists.visits(visits), chosen: [visitID], tint: Modules.module("arenden").ink(scheme), words: .swedish,
                                     key: "arenden-answer-visit", isOpen: $listOpen) { visitID = $0 }
                }
            }
        }
    }
    private func save() {
        var n = note
        n.answer = answer.trimmingCharacters(in: .whitespacesAndNewlines); n.visitID = visitID; n.doneAt = Date()
        store.put(n, in: \.caseNotes)
        dismiss()
    }
}

// MARK: - The diary

struct ArendeDiaryForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let condition: Condition
    @State private var day = Day.today
    @State private var text = ""
    @State private var level: Int?
    private var canSave: Bool { Day.isExact(day) && (!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || level != nil) }
    var body: some View {
        SheetShell(title: "Skriv i dagboken", canSave: canSave, cancel: { dismiss() }, save: save) {
            Section {
                ArendeDayField(title: "Dag (ÅÅÅÅ-MM-DD)", day: $day, id: "arenden-diary-day")
                RichNoteRow("Hur har det varit?", text: $text, module: Modules.module("arenden"), minLines: 3, id: "arenden-diary-text")
            }
            Section {
                Picker("Hur kändes det?", selection: $level) {
                    Text("Säg inget").tag(Int?.none)
                    ForEach(0...10, id: \.self) { Text("\($0)").tag(Int?.some($0)) }
                }
                .accessibilityIdentifier("arenden-diary-level")
            } footer: {
                Text("0 = inget besvär, 10 = värsta tänkbara. Din egen siffra.")
            }
        }
    }
    private func save() {
        store.put(CaseNote(meta: Meta(personID: condition.meta.personID, provenance: .typed), conditionID: condition.id, kind: "dagbok", day: day,
                           text: text.trimmingCharacters(in: .whitespacesAndNewlines), level: level), in: \.caseNotes)
        dismiss()
    }
}

// MARK: - Link visits to the case

struct ArendeLinkForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let condition: Condition
    @State private var picked: Set<String> = []
    /// The list's own button stands beside the search and is the sheet's Avbryt (Escape too), so it saves nothing; Spara stands at the top.
    private var words: PickWords {
        var w = PickWords.swedish
        w.done = "Avbryt"; w.empty = "Alla besök hör redan till ärendet."
        return w
    }
    var body: some View {
        NavigationStack {
            SearchPickList(items: PickLists.visits(ArendenRules.unlinkedVisits(for: condition.id, in: store.data)), chosen: picked, several: true, tint: Modules.module("arenden").ink(scheme),
                           words: words, key: "arenden-link", pick: { picked.toggle($0) }, close: { dismiss() })
                .navigationTitle("Koppla ett besök")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).disabled(picked.isEmpty).saveKey().accessibilityIdentifier("visa-save") }
                }
        }
        .tint(Modules.module("arenden").ink(scheme))
        .macSheetFrame(minWidth: 340, minHeight: 400)
    }
    private func save() {
        for e in ArendenRules.unlinkedVisits(for: condition.id, in: store.data) where picked.contains(e.id) {
            var x = e; x.conditionIDs.append(condition.id); store.put(x, in: \.timeline)
        }
        dismiss()
    }
}

// MARK: - After the visit (30 seconds)

struct ArendeAfterForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let visit: TimelineEntry
    @State private var said = ""
    @State private var next = ""
    @State private var makeStep = false
    private var hasCase: Bool { visit.conditionIDs.contains { ArendenRules.condition($0, in: store.data) != nil } }
    var body: some View {
        SheetShell(title: "Efter besöket", canSave: true, cancel: { dismiss() }, save: save) {
            Section {
                Text(visit.title.isEmpty ? VisitKind.of(visit.kind).word : visit.title).font(.headline)
                Text(Day.shown(visit.day)).font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                RichNoteRow("Vad sa läkaren?", text: $said, module: Modules.module("arenden"), minLines: 3, id: "arenden-after-said")
                RichNoteRow("Vad händer sen?", text: $next, module: Modules.module("arenden"), minLines: 3, id: "arenden-after-next")
                if hasCase { Toggle("Gör ett nästa steg av det", isOn: $makeStep).accessibilityIdentifier("arenden-after-step") }
            }
            Section {
                Button("Inte nu") { notNow() }.frame(minHeight: 44).accessibilityIdentifier("arenden-after-notnow")
            } footer: {
                Text("Frågan försvinner från Idag. Du kan skriva svaret senare under besöket i ärendet.")
            }
        }
    }
    private func save() {
        let r = ArendenRules.applyAfterNote(to: visit, said: said, next: next, makeStep: makeStep, data: store.data)
        store.put(r.visit, in: \.timeline)
        if let step = r.step { store.put(step, in: \.caseNotes) }
        dismiss()
    }
    private func notNow() {
        var v = visit; v.afterAskedAt = Date()
        store.put(v, in: \.timeline)
        dismiss()
    }
}

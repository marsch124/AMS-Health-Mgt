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
    let cancel: () -> Void
    let save: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        NavigationStack {
            Form { content() }
                .tint(Modules.module("arenden").ink(scheme))
                .formStyle(.grouped).navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { VisaEditToolbar(canSave: canSave, cancel: cancel, save: save) }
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
                TextField("Beskrivning", text: $c.text, axis: .vertical).multilineTextAlignment(.leading).lineLimit(2...8).accessibilityIdentifier("arenden-form-text").macTypingRow("Beskrivning")
                ArendeLabeled(label: "Följder") { TextField("", text: $c.consequences, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...6).accessibilityIdentifier("arenden-form-consequences").macTypingRow("") }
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
    let conditions: [Condition]
    @State private var text = ""
    @State private var pickedID = ""
    private var target: Condition? { conditions.first { $0.id == pickedID } ?? conditions.first }
    var body: some View {
        SheetShell(title: "Ny fråga", canSave: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && target != nil, cancel: { dismiss() }, save: save) {
            Section {
                TextField("Fråga till nästa besök", text: $text, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...6).accessibilityIdentifier("arenden-question-text").macTypingRow("Fråga till nästa besök")
                if conditions.count > 1 {
                    Picker("Ärende", selection: Binding(get: { target?.id ?? "" }, set: { pickedID = $0 })) { ForEach(conditions) { Text($0.name).tag($0.id) } }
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
    @State private var answer = ""
    @State private var visitID = ""
    var body: some View {
        SheetShell(title: "Vad svarade läkaren?", canSave: true, cancel: { dismiss() }, save: save) {
            Section { Text(note.text).font(.body) }
            Section {
                ArendeLabeled(label: "Svar, kan lämnas tomt") { TextField("", text: $answer, axis: .vertical).multilineTextAlignment(.leading).lineLimit(2...8).accessibilityIdentifier("arenden-answer-text").macTypingRow("") }
                if !visits.isEmpty {
                    Picker("Ställd vid besök", selection: $visitID) {
                        Text("Inget besök").tag("")
                        ForEach(visits) { Text("\(Day.shown($0.day)) · \($0.title.isEmpty ? VisitKind.of($0.kind).word : $0.title)").tag($0.id) }
                    }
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
                TextField("Hur har det varit?", text: $text, axis: .vertical).multilineTextAlignment(.leading).lineLimit(2...8).accessibilityIdentifier("arenden-diary-text").macTypingRow("Hur har det varit?")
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
    var body: some View {
        let list = ArendenRules.unlinkedVisits(for: condition.id, in: store.data)
        SheetShell(title: "Koppla ett besök", canSave: !picked.isEmpty, cancel: { dismiss() }, save: save) {
            if list.isEmpty {
                Section { Text("Alla besök hör redan till ärendet.").foregroundStyle(.secondary) }
            } else {
                Section {
                    ForEach(list) { e in
                        Button { if picked.contains(e.id) { picked.remove(e.id) } else { picked.insert(e.id) } } label: {
                            HStack(spacing: 10) {
                                Image(systemName: picked.contains(e.id) ? Mark.selected.symbol : "square").foregroundStyle(Modules.module("arenden").ink(scheme))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(e.title.isEmpty ? VisitKind.of(e.kind).word : e.title).font(.body).foregroundStyle(.primary)
                                    Text(Day.shown(e.day) + (e.contact.isEmpty ? "" : " · " + e.contact)).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(picked.contains(e.id) ? .isSelected : [])
                        .accessibilityIdentifier("arenden-link-\(e.id)")
                    }
                } footer: { Text("Välj ett eller flera besök.") }
            }
        }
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
                ArendeLabeled(label: "Vad sa läkaren?") { TextField("", text: $said, axis: .vertical).multilineTextAlignment(.leading).lineLimit(2...8).accessibilityIdentifier("arenden-after-said").macTypingRow("") }
                ArendeLabeled(label: "Vad händer sen?") { TextField("", text: $next, axis: .vertical).multilineTextAlignment(.leading).lineLimit(2...8).accessibilityIdentifier("arenden-after-next").macTypingRow("") }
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

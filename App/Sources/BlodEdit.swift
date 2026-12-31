import SwiftUI
import HealthCore

/// "Lägg till värde" and "Ändra": the value exactly as the paper prints it. Nothing is converted, nothing judged.
struct BlodEditView: View {
    let existing: LabValue?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var analysis = ""
    @State private var printed = ""
    @State private var unit = ""
    @State private var range = ""
    @State private var day = Date()
    @State private var hasTime = false
    @State private var time = Date()
    @State private var lab = ""
    @State private var loaded = false
    @FocusState private var analysisFocus: Bool
    private let module = Modules.module("livslangd")

    private static let timeFormat: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.locale = Locale(identifier: "en_US_POSIX"); return f
    }()

    private var canSave: Bool { !analysis.trimmingCharacters(in: .whitespaces).isEmpty && !printed.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Names as labs print them, matching what is typed. Existing names of this person come first.
    private var suggestions: [String] {
        let t = LabNames.normalise(analysis)
        guard t.count >= 1 else { return [] }
        let mine = Set(store.data.labs(for: store.personFilter).map(\.analysis)).sorted()
        let known = LabNames.all.flatMap(\.variants).filter { $0.contains("-") }
        var out: [String] = []
        for n in mine + known where LabNames.normalise(n).contains(t) && LabNames.normalise(n) != t && !out.contains(n) { out.append(n); if out.count == 6 { break } }
        return out
    }
    private var labSuggestions: [String] {
        let names = Set(store.data.labs.map(\.lab).filter { !$0.isEmpty } + store.data.contacts.filter { $0.kind == "labb" && !$0.isRemoved }.map(\.name)).sorted()
        return names.filter { !lab.isEmpty ? $0.localizedCaseInsensitiveContains(lab) && $0 != lab : true }.prefix(4).map { $0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Test, som det står på svaret (P-LDL-kolesterol)", text: $analysis, prompt: Text(verbatim: "Test, som det står på svaret (P-LDL-kolesterol)")).multilineTextAlignment(.leading).macBoxed().focused($analysisFocus).frame(minHeight: 44)
                        .accessibilityIdentifier("blod-field-analysis")
                    ForEach(suggestions, id: \.self) { s in
                        Button { analysis = s } label: { Label(s, systemImage: "text.badge.plus") }.frame(minHeight: 44).accessibilityIdentifier("blod-suggest-\(s)")
                    }
                    if !analysis.isEmpty, LabNames.key(for: analysis, unit: unit).isEmpty {
                        Text("Namnet känns inte igen. Värdet sparas ändå och visas under Övrigt.").font(.footnote).foregroundStyle(.secondary)
                    }
                } header: { PartHeading(text: "Test", module: module) }
                Section {
                    TextField("Värde som det står (3,6 eller <5)", text: $printed).multilineTextAlignment(.leading).frame(minHeight: 44).accessibilityIdentifier("blod-field-value").macTypingRow("Värde som det står (3,6 eller <5)")
                    TextField("Enhet (mmol/L)", text: $unit).multilineTextAlignment(.leading).frame(minHeight: 44).accessibilityIdentifier("blod-field-unit").macTypingRow("Enhet (mmol/L)")
                    TextField("Labbets intervall som det står (2,0–5,3)", text: $range).multilineTextAlignment(.leading).frame(minHeight: 44).accessibilityIdentifier("blod-field-range").macTypingRow("Labbets intervall som det står (2,0–5,3)")
                } header: { PartHeading(text: "Värde", module: module) }
                Section {
                    DatePicker("Provtagningsdag", selection: $day, displayedComponents: .date).frame(minHeight: 44).accessibilityIdentifier("blod-field-day")
                    Toggle("Ange klockslag", isOn: $hasTime).frame(minHeight: 44)
                    if hasTime { DatePicker("Klockslag", selection: $time, displayedComponents: .hourAndMinute).frame(minHeight: 44) }
                    TextField("Labb", text: $lab).multilineTextAlignment(.leading).frame(minHeight: 44).accessibilityIdentifier("blod-field-lab").macTypingRow("Labb")
                    ForEach(labSuggestions, id: \.self) { s in Button { lab = s } label: { Label(s, systemImage: "text.badge.plus") }.frame(minHeight: 44) }
                } header: { PartHeading(text: "Provet", module: module) }
                if existing != nil {
                    Section {
                        Button("Ta bort värdet") {
                            if let e = existing { store.remove(e.id, in: \.labs, undoWord: "Värdet") }
                            dismiss()
                        }.frame(minHeight: 44).accessibilityIdentifier("blod-remove")
                    } footer: { Text("Du kan ångra direkt efteråt.") }
                }
            }
            .groupedFormLook().navigationTitle(existing == nil ? "Lägg till värde" : "Ändra värde")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("blod-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara") { save() }.disabled(!canSave).keyboardShortcut(.return, modifiers: .command).accessibilityIdentifier("blod-save") }
            }
        }
        .frame(minWidth: 380, minHeight: 520)
        .onAppear(perform: load)
        .accessibilityIdentifier("blod-edit")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let e = existing else { analysisFocus = true; return }
        analysis = e.analysis; printed = e.printed; unit = e.unit; range = e.rangePrinted; lab = e.lab
        if let d = Day.date(e.sampleDay) { day = d }
        if let t = Self.timeFormat.date(from: e.sampleTime) { hasTime = true; time = t }
    }

    private func save() {
        var v = existing ?? LabValue(meta: Meta(personID: store.personForNew, provenance: .typed, origin: "", by: store.operatorName))
        v.analysis = analysis.trimmingCharacters(in: .whitespaces); v.printed = printed.trimmingCharacters(in: .whitespaces)
        v.unit = unit.trimmingCharacters(in: .whitespaces); v.rangePrinted = range.trimmingCharacters(in: .whitespaces)
        v.sampleDay = Day.text(day); v.sampleTime = hasTime ? Self.timeFormat.string(from: time) : ""
        v.lab = lab.trimmingCharacters(in: .whitespaces)
        v.key = LabNames.key(for: v.analysis, unit: v.unit)   // re-matched, so a corrected name finds its series
        if v.drawID.isEmpty || existing == nil || v.drawID == "draw_" + (existing?.sampleDay ?? "") { v.drawID = "draw_" + v.sampleDay }
        v = LabAnalysis.filled(v)
        store.put(v, in: \.labs)
        dismiss()
    }
}

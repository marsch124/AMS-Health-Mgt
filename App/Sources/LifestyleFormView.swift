import SwiftUI
import HealthCore

/// The quarterly form: two minutes, once each quarter per person. It holds what no paper holds and the published
/// formulas ask for — smoking, the illnesses that rule SCORE2 out, medicines, activity, sleep — plus a short diet
/// self-rating that is shown on its own line and never scored. One form per person and quarter: filling it in again
/// in the same quarter changes that quarter's form.
struct LifestyleFormView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var personID = ""
    @State private var a: [String: String] = [:]
    @State private var moderate = ""
    @State private var vigorous = ""
    @State private var sleep = ""
    @State private var loaded = false
    /// What the watch filled in — a field still holding it is saved as "från klockan", an edited one as typed.
    @State private var watchActive: String?
    @State private var watchSleep: String?
    private let m = Modules.module("livslangd")

    private let yesNo: [(String, String)] = [("nej", "Nej"), ("ja", "Ja"), ("vetej", "Vet inte")]
    private let smoking: [(String, String)] = [("aldrig", "Har aldrig rökt"), ("slutat-5", "Slutade för 5 år sedan eller mer"),
                                               ("slutat-1-5", "Slutade för 1–5 år sedan"), ("slutat-under-1", "Slutade för mindre än ett år sedan"),
                                               ("e-cigarett", "Använder e-cigarett"), ("roker", "Röker")]

    var body: some View {
        NavigationStack {
            Form {
                if store.data.livePeople.count > 1 {
                    Picker("Vem fyller i", selection: $personID) { ForEach(store.data.livePeople) { p in Text(p.name).tag(p.id) } }
                        .accessibilityIdentifier("form-person")
                }
                Section("Rökning") {
                    choice("Röker du?", key: "smoking", options: smoking).accessibilityIdentifier("form-smoking")
                    choice("Röker någon inomhus i ditt hem?", key: "indoorSmoke", options: Array(yesNo.prefix(2)))
                }
                Section {
                    choice("Diabetes", key: "diabetes", options: yesNo).accessibilityIdentifier("form-diabetes")
                    choice("Tidigare hjärt-kärlsjukdom", key: "cvd", options: yesNo)
                    choice("Kronisk njursjukdom", key: "ckd", options: yesNo)
                    choice("Ärftligt högt kolesterol", key: "fh", options: yesNo)
                } header: { Text("Har en läkare sagt att du har …") } footer: { Text("SCORE2 gäller inte vid någon av dessa – då visas ingen siffra.") }
                Section("Medicin") {
                    choice("Blodtrycksmedicin", key: "bpTreated", options: Array(yesNo.prefix(2))).accessibilityIdentifier("form-bp-treated")
                    choice("Blodfettsmedicin", key: "lipidTreated", options: Array(yesNo.prefix(2)))
                }
                Section {
                    number("Måttlig aktivitet, minuter per vecka", text: $moderate, id: "form-moderate")
                    number("Hård aktivitet, minuter per vecka", text: $vigorous, id: "form-vigorous")
                    if let w = Poang.watchMean(store.data, person: personID, kind: .activeMinutes) {
                        Button("Hämta från klockan: \(Sv.text(w.rounded(), decimals: 0)) min/vecka") {
                            moderate = Sv.text(w.rounded(), decimals: 0); vigorous = "0"; watchActive = moderate
                        }
                    }
                } header: { Text("Rörelse") } footer: { Text("Hård aktivitet räknas dubbelt, som i Life's Essential 8.") }
                Section("Sömn") {
                    number("Timmar per natt i genomsnitt", text: $sleep, id: "form-sleep")
                    if let w = Poang.watchMean(store.data, person: personID, kind: .sleepHours) {
                        Button("Hämta från klockan: \(Sv.text(w, decimals: 1)) tim") { sleep = Sv.text(w, decimals: 1); watchSleep = sleep }
                    }
                }
                Section {
                    Picker("Hur ofta äter du som du själv vill?", selection: binding("dietSelf")) {
                        Text("Inte svarat").tag("")
                        ForEach(["1", "2", "3", "4", "5"], id: \.self) { Text(Poang.dietWords[$0] ?? $0).tag($0) }
                    }
                    .accessibilityIdentifier("form-diet")
                } header: { Text("Kost — egen skattning") } footer: {
                    Text("Din egen skattning, inte den publicerade kostskalan. Den räknas inte in i poängen.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Kvartalsformulär")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara") { save() }.saveKey().tint(m.fill).accessibilityIdentifier("form-save") }
            }
        }
        .macSheetFrame(minWidth: 460, minHeight: 600)
        .onAppear { if !loaded { personID = store.personForNew; load(); loaded = true } }
        .onChange(of: personID) { _, _ in if loaded { load() } }
        .accessibilityIdentifier("lifestyle-form")
    }

    private func binding(_ key: String) -> Binding<String> {
        Binding(get: { a[key] ?? "" }, set: { a[key] = $0.isEmpty ? nil : $0 })
    }
    private func choice(_ title: String, key: String, options: [(String, String)]) -> some View {
        Picker(title, selection: binding(key)) {
            Text("Inte svarat").tag("")
            ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
        }
    }
    private func number(_ title: String, text: Binding<String>, id: String) -> some View {
        LabeledContent(title) {
            TextField("", text: text).multilineTextAlignment(.leading).frame(maxWidth: 90).macTypingRow("")
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
                .accessibilityLabel(title).accessibilityIdentifier(id)
        }
    }

    /// Start from this quarter's form when there is one, else from the newest (answers rarely change).
    private func load() {
        let f = Poang.latestForm(store.data, person: personID)
        a = f?.answers ?? [:]
        moderate = a["moderateMinutes"] ?? a["activeMinutes"] ?? ""
        vigorous = a["vigorousMinutes"] ?? ""
        sleep = a["sleepHours"].map { $0.replacingOccurrences(of: ".", with: ",") } ?? ""
    }

    private func save() {
        let today = Day.today
        var answers = a
        let mod = Sv.number(moderate).value, vig = Sv.number(vigorous).value
        answers["moderateMinutes"] = mod.map { String($0) }; answers["vigorousMinutes"] = vig.map { String($0) }
        if mod != nil || vig != nil {
            answers["activeMinutes"] = String((mod ?? 0) + 2 * (vig ?? 0))
            answers["activeMinutesFrom"] = (watchActive == moderate && (vig ?? 0) == 0) ? "klocka" : "formulär"
        } else { answers["activeMinutes"] = nil; answers["activeMinutesFrom"] = nil }
        answers["sleepHours"] = Sv.number(sleep).value.map { String($0) }
        answers["sleepHoursFrom"] = answers["sleepHours"] == nil ? nil : (watchSleep == sleep ? "klocka" : "formulär")
        // One per person and quarter.
        let existing = store.data.of(store.data.forms, personID).first { $0.meta.personID == personID && Poang.quarter($0.day) == Poang.quarter(today) }
        var form = existing ?? LifestyleForm(meta: Meta(personID: personID, provenance: .typed))
        form.day = today
        form.answers = answers
        store.put(form, in: \.forms, action: existing == nil ? "ifyllt" : nil)
        store.showToast("Kvartalsformuläret sparat")
        dismiss()
    }
}

import SwiftUI
import HealthCore

// Ändringslogg: who changed what, newest first; tap for before and after; put a version back.

struct SettingsLogSection: View {
    var body: some View {
        Section {
            NavigationLink { ChangeLogView() } label: { Label("Visa ändringsloggen", systemImage: "list.bullet.rectangle") }.accessibilityIdentifier("settings-log")
            Text("Varje ändring sparas som en version: vem, när, och hur det var före och efter. Du kan lägga tillbaka en tidigare version.").font(.footnote).foregroundStyle(.secondary)
        } header: { SettingsHeader(text: "Ändringslogg", part: "kroppsvard") }
    }
}

struct ChangeLogView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var lines: [ChangeLine] = []
    @State private var loaded = false
    @State private var person = ""
    @State private var kind = ""
    @State private var shown = 100

    private var kinds: [String] { Array(Set(lines.map(\.kind))).filter { !$0.isEmpty }.sorted() }
    private var filtered: [ChangeLine] { lines.filter { (person.isEmpty || $0.personID == person) && (kind.isEmpty || $0.kind == kind) } }

    var body: some View {
        List {
            Section {
                Picker("Person", selection: $person) {
                    Text("Alla").tag("")
                    ForEach(store.data.livePeople) { Text($0.name).tag($0.id) }
                }.accessibilityIdentifier("log-person")
                SearchPickButton(title: "Sort", items: PickLists.keeping(kind, [PickLists.none("Alla")] + PickLists.names(kinds)), chosen: [kind], tint: Modules.module("kroppsvard").ink(scheme),
                                 words: .swedish, key: "log-kind") { kind = $0 }
            }
            if !loaded { Text("Läser loggen…").foregroundStyle(.secondary) }
            else if filtered.isEmpty { Text("Inga ändringar att visa än.").foregroundStyle(.secondary) }
            ForEach(filtered.prefix(shown)) { line in
                NavigationLink { ChangeDetailView(line: line) } label: { ChangeRow(line: line) }.accessibilityIdentifier("log-\(line.id)")
            }
            if filtered.count > shown { Button("Visa fler (\(filtered.count - shown) kvar)") { shown += 100 }.accessibilityIdentifier("log-more") }
        }
        .navigationTitle("Ändringslogg")
        .task {
            // Read off the main thread: the log can hold thousands of lines.
            lines = await Task.detached { [store] in store.readLog() }.value
            loaded = true
        }
    }
}

struct ChangeRow: View {
    @EnvironmentObject private var store: Store
    let line: ChangeLine
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(line.action.capitalized) · \(line.kind)").font(.headline)
            Text("\(line.personID.isEmpty ? "Vi två" : store.name(of: line.personID)) · \(line.by) på \(line.device) · \(Grund.when(line.at))").font(.footnote).foregroundStyle(.secondary)
            if !line.changes.isEmpty { Text(line.changes.map(ChangeWords.plain).joined(separator: "; ")).font(.footnote).lineLimit(3) }
        }
        .accessibilityElement(children: .combine)
    }
}

struct ChangeDetailView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let line: ChangeLine
    @State private var confirming = false

    var body: some View {
        Form {
            Section {
                Text("\(line.action.capitalized) · \(line.kind)").font(.headline)
                Text("\(line.by) på \(line.device), \(Grund.when(line.at))").font(.footnote)
            }
            Section("Före") { Text(line.before.map(pretty) ?? "Fanns inte").font(.footnote).textSelection(.enabled) }
            Section("Efter") { Text(line.after.map(pretty) ?? "Finns inte längre").font(.footnote).textSelection(.enabled) }
            if line.after != nil {
                Section {
                    Button { confirming = true } label: { Label("Lägg tillbaka den här versionen", systemImage: "arrow.uturn.backward") }
                        .accessibilityIdentifier("log-restore")
                    Text("Posten blir som den var efter den här ändringen. Det sparas som en ny ändring i loggen — inget går förlorat.").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .groupedFormLook()
        .navigationTitle("Version")
        .alert("Lägga tillbaka den här versionen?", isPresented: $confirming) {
            Button("Lägg tillbaka") { putBack() }
            Button("Avbryt", role: .cancel) {}
        } message: { Text("\(line.kind) från \(Grund.when(line.at)) ersätter det som finns nu.") }
    }

    private func pretty(_ json: String) -> String {
        guard let d = json.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d), let p = try? JSONSerialization.data(withJSONObject: o, options: [.prettyPrinted, .sortedKeys]) else { return json }
        return String(decoding: p, as: UTF8.self)
    }

    /// Every kind of record has its own list; the log line names the kind in Swedish.
    private func putBack() {
        func go<T: Record>(_ type: T.Type, _ path: WritableKeyPath<AppData, [T]>) -> Bool {
            guard T.kindName == line.kind, var r = ChangeLog.restore(T.self, from: line) else { return false }
            r.meta.deletedAt = nil
            store.put(r, in: path, action: "återställd")
            return true
        }
        let done = go(Person.self, \.people) || go(Paper.self, \.papers) || go(VaccineDose.self, \.doses) || go(LabValue.self, \.labs) || go(Measurement.self, \.measurements)
            || go(TimelineEntry.self, \.timeline) || go(Condition.self, \.conditions) || go(Medicine.self, \.medicines) || go(OwnCare.self, \.ownCare)
            || go(Contact.self, \.contacts) || go(CheckupLetter.self, \.letters) || go(LifestyleForm.self, \.forms)
            || go(Intake.self, \.intakes) || go(CaseNote.self, \.caseNotes) || go(Tooth.self, \.teeth) || go(DentalWork.self, \.dentalWorks) || go(PainNote.self, \.painNotes) || go(Exercise.self, \.exercises) || go(MindNote.self, \.mindNotes) || go(FormScore.self, \.formScores) || go(Allergy.self, \.allergies) || go(RescuePen.self, \.pens) || go(Payment.self, \.payments) || go(SkinMark.self, \.skinMarks) || go(SkinPhoto.self, \.skinPhotos) || go(SkinFlare.self, \.skinFlares) || go(Sunburn.self, \.sunburns) || go(Sunscreen.self, \.sunscreens) || go(MealNote.self, \.meals) || go(FoodPlan.self, \.foodPlans) || go(DietPlan.self, \.diets) || go(SleepProblem.self, \.sleepProblems) || go(SnoreNote.self, \.snoreNotes) || go(SleepAid.self, \.sleepAids) || go(HearingTest.self, \.hearingTests) || go(HearingAid.self, \.hearingAids) || go(EarProblem.self, \.earProblems) || go(NoiseNote.self, \.noiseNotes) || go(EyeTest.self, \.eyeTests) || go(Glasses.self, \.glasses) || go(EyeProblem.self, \.eyeProblems) || go(ScreenNote.self, \.screenNotes)
        store.showToast(done ? "Versionen är tillbaka." : "Den här sortens post kan inte läggas tillbaka.")
        if done { dismiss() }
    }
}

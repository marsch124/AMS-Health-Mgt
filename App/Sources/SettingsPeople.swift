import SwiftUI
import HealthCore

// Personer: edit a person, add a second, and "Radera en persons uppgifter" with its confirmation page.

struct SettingsPeopleSection: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        Section {
            ForEach(store.data.livePeople) { p in
                NavigationLink { PersonEditor(person: p, isNew: false) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.headline)
                        if !p.born.isEmpty { Text("född \(p.born)").font(.footnote).foregroundStyle(.secondary) }
                    }
                }.accessibilityIdentifier("person-\(p.id)")
            }
            if store.data.livePeople.count < 2 {
                NavigationLink { PersonEditor(person: Person(meta: Meta(personID: ""), order: (store.data.livePeople.map(\.order).max() ?? -1) + 1), isNew: true) } label: {
                    Label("Lägg till en person till", systemImage: "plus")
                }.accessibilityIdentifier("person-add")
            }
        } header: { SettingsHeader(text: "Personer", part: "kontakter") }
    }
}

struct PersonEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var person: Person
    let isNew: Bool
    @State private var erasing = false

    private var bornProblem: String? {
        person.born.isEmpty || Day.isExact(person.born) ? nil : "Skriv födelsedagen som ÅÅÅÅ-MM-DD, till exempel 1968-04-12."
    }
    private var canSave: Bool { !person.name.trimmingCharacters(in: .whitespaces).isEmpty && bornProblem == nil }

    var body: some View {
        Form {
            Section {
                TextField("Namn", text: $person.name).multilineTextAlignment(.leading).accessibilityIdentifier("person-name").macTypingRow("Namn")
                TextField("Född (ÅÅÅÅ-MM-DD)", text: $person.born).multilineTextAlignment(.leading).accessibilityIdentifier("person-born").macTypingRow("Född (ÅÅÅÅ-MM-DD)")
                if let bornProblem { Text(bornProblem).font(.footnote) }
                Picker("Kön, för formlerna", selection: $person.sex) {
                    Text("Anges inte").tag(""); Text("Man").tag("man"); Text("Kvinna").tag("kvinna")
                }.accessibilityIdentifier("person-sex")
                TextField("Personnummer", text: $person.personnummer).multilineTextAlignment(.leading).accessibilityIdentifier("person-pnr").macTypingRow("Personnummer")
                Text("Visas bara på den utskrivna sammanställningen. Skickas aldrig någonstans.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("Överkänslighet") {
                RichNoteRow("Överkänslighet", text: $person.hypersensitivity, module: Modules.module("kontakter"), minLines: 2, id: "person-hypersensitivity")
            }
            Section("Läkemedel just nu") {
                RichNoteRow("Läkemedel just nu", text: $person.medicinesNow, module: Modules.module("kontakter"), minLines: 2, id: "person-medicines")
            }
            if !isNew {
                Section {
                    Button { erasing = true } label: { Label("Radera en persons uppgifter", systemImage: "trash") }.accessibilityIdentifier("person-erase")
                    Text("Du får se exakt vad som tas bort innan något händer.").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .groupedFormLook()
        .navigationTitle(isNew ? "Ny person" : person.name)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("person-cancel") }
            ToolbarItem(placement: .confirmationAction) {
                Button("Spara") { store.put(person, in: \.people); dismiss() }.saveKey().disabled(!canSave).accessibilityIdentifier("person-save")
            }
        }
        .sheet(isPresented: $erasing) { EraseConfirmView(person: person) { dismiss() } }
    }
}

/// The confirmation page: what "överallt" covers, what it cannot reach, and the name typed to confirm.
struct EraseConfirmView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let person: Person
    let finished: () -> Void
    @State private var counts: Erase.Places?
    @State private var typed = ""
    @State private var working = false
    @State private var result: EraseResult?

    private var nameMatches: Bool {
        !typed.trimmingCharacters(in: .whitespaces).isEmpty && typed.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(person.name.trimmingCharacters(in: .whitespaces)) == .orderedSame
    }

    var body: some View {
        NavigationStack {
            Form {
                if let result {
                    Section("Klart") {
                        Text("\(person.name)s uppgifter är raderade.").font(.headline)
                        Text("\(result.logLines) rader i ändringsloggen och \(result.copiesCleaned) säkerhetskopior rensades, \(result.filesRemoved) originalfiler lades i ”Senast raderade” i iCloud Drive.").font(.footnote)
                        Text("\(result.seriesFiles) filer med mätserier och \(result.sentLines) rader i ”Vad har lämnat enheten” togs bort\(result.garminKey ? ", liksom Garmin-nyckeln på den här enheten" : "").").font(.footnote)
                        if result.copiesLeft > 0 { Text("\(result.copiesLeft) kopior gick inte att läsa (nyare format) och är orörda. Radera dem i mappen Säkerhetskopior om du vill.").font(.footnote) }
                    }
                } else {
                    Section("Det här tas bort överallt") {
                        let items = Erase.covers(store.data, personID: person.id, places: counts ?? Erase.Places())
                        ForEach(items) { item in
                            if counts == nil && item.label != items.first?.label { Text("Räknar…").foregroundStyle(.secondary) }
                            else { Text("\(item.count) \(item.label)") }
                        }.accessibilityIdentifier("erase-covers")
                    }
                    Section("Det här kan inte nås") {
                        ForEach(Erase.cannotReach, id: \.self) { Text($0) }
                        let still = Erase.contactMentions(store.data, personID: person.id)
                        if !still.isEmpty {
                            Text("\(person.name) står kvar som nödkontakt hos \(still.joined(separator: " och ")) — ändra det på nödkortet.").font(.footnote).accessibilityIdentifier("erase-contact-note")
                        }
                        Text("Raderingen kan inte ångras. En kopia med namnet ”Före radering” sparas inte — den skulle behålla uppgifterna.").font(.footnote)
                    }
                    Section("Skriv namnet för att bekräfta") {
                        TextField(person.name, text: $typed, prompt: Text(verbatim: person.name)).multilineTextAlignment(.leading).macBoxed().accessibilityIdentifier("erase-name")
                        Button { run() } label: { Text(working ? "Raderar…" : "Radera \(person.name)s uppgifter") }
                            .buttonStyle(MainButtonStyle(module: Modules.module("kontakter")))
                            .disabled(!nameMatches || working || counts == nil).accessibilityIdentifier("erase-go")
                    }
                }
            }
            .groupedFormLook()
            .navigationTitle("Radera uppgifter")
            .toolbar {
                if result == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("erase-cancel") }
                } else {
                    ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss(); finished() }.accessibilityIdentifier("erase-done") }
                }
            }
            .task { counts = await store.eraseCounts(for: person.id) }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 520, minHeight: 560)
        #endif
        .interactiveDismissDisabled(working)
    }

    private func run() {
        working = true
        Task {
            let r = await store.erasePerson(person.id)
            result = r
            working = false
        }
    }
}

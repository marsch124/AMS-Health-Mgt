import SwiftUI
import HealthCore

/// One person's profile: name, born with age, where listed, and the two plain lines every clinic asks about
/// — "Överkänslighet" and "Läkemedel just nu" — each with when it was last changed and by whom.
struct ProfileScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("tidslinje")
    @State private var picked = ""
    @State private var editing: Person?
    @State private var showing = false

    var body: some View {
        let person = visaPerson(store, picked: picked)
        List {
            Section { VisaPersonPicker(picked: $picked) }.listRowSeparator(.hidden)
            if let p = person {
                Section {
                    Text(p.name).font(.title2.weight(.semibold)).accessibilityIdentifier("profil-name")
                    if !p.born.isEmpty {
                        let age = Day.age(born: p.born, on: Day.today).map { " (\($0) år)" } ?? ""
                        field("Född", Day.shown(p.born) + age)
                    }
                    if !p.personnummer.isEmpty { field("Personnummer", p.personnummer) }
                    field("Listad på", store.data.contacts.first { $0.id == p.listedAtID && !$0.isRemoved }?.name ?? "Inte angivet")
                }
                Section {
                    lineBlock("Överkänslighet", p.hypersensitivity, at: p.hypersensitivityAt ?? p.meta.modifiedAt, by: p.hypersensitivityBy.isEmpty ? p.meta.changedBy : p.hypersensitivityBy, id: "profil-hyper")
                    lineBlock("Läkemedel just nu", p.medicinesNow, at: p.medicinesNowAt ?? p.meta.modifiedAt, by: p.medicinesNowBy.isEmpty ? p.meta.changedBy : p.medicinesNowBy, id: "profil-meds")
                } header: { Text("Frågas vid varje besök").font(.footnote.weight(.semibold)).foregroundStyle(module.ink(scheme)) }
                Section {
                    Button { editing = p } label: { Label("Ändra", systemImage: "pencil").frame(maxWidth: .infinity, minHeight: 44) }
                        .buttonStyle(MainButtonStyle(module: module)).accessibilityIdentifier("profil-edit")
                    Button { showing = true } label: { Label("Visa på mottagningen", systemImage: "rectangle.on.rectangle").frame(maxWidth: .infinity, minHeight: 44) }
                        .accessibilityIdentifier("profil-show")
                    Text("Överkänslighet och läkemedel skrivs för hand tills delarna Allergier och Läkemedel finns.").font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                ContentUnavailableView("Ingen person än", systemImage: "person")
            }
        }
        .pictureScroll()
        .navigationTitle("Profil")
        .sheet(item: $editing) { p in ProfilEditView(person: p, module: module).visaSheetFrame() }
        .sheet(isPresented: $showing) {
            NavigationStack {
                ShowScreen()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { showing = false }.keyboardShortcut(.cancelAction) } }
            }.visaSheetFrame()
        }
    }

    private func field(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) { Text(name).font(.subheadline).foregroundStyle(.secondary); Text(value).font(.body) }
            .accessibilityElement(children: .combine)
    }

    private func lineBlock(_ title: String, _ text: String, at: Date, by: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(module.ink(scheme))
            Text(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Summary.nothingEntered : text).font(.body)
            let day = at == .distantPast ? "okänt datum" : Day.text(at)
            Text("Senast ändrad \(day)" + (by.isEmpty ? "" : " av \(by)")).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier(id)
    }
}

/// Change the two lines, the personnummer and where the person is listed.
struct ProfilEditView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let module: Module
    @State private var person: Person
    private let original: Person
    init(person: Person, module: Module) { self.module = module; self.original = person; _person = State(initialValue: person) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Överkänslighet") {
                    TextField("Till exempel: penicillin (utslag 1994, angivet av läkare)", text: $person.hypersensitivity, axis: .vertical).lineLimit(2...8)
                        .accessibilityIdentifier("profil-edit-hyper")
                }
                Section("Läkemedel just nu") {
                    TextField("Namn, styrka och hur ofta", text: $person.medicinesNow, axis: .vertical).lineLimit(2...8)
                        .accessibilityIdentifier("profil-edit-meds")
                }
                Section {
                    Picker("Listad på", selection: $person.listedAtID) {
                        Text("Inte angivet").tag("")
                        ForEach(store.data.contacts.filter { !$0.isRemoved }.sorted { $0.name < $1.name }) { Text($0.name).tag($0.id) }
                    }
                    TextField("Personnummer (ÅÅÅÅMMDD-XXXX)", text: $person.personnummer).autocorrectionDisabled().accessibilityIdentifier("profil-edit-pnr")
                    #if os(iOS)
                        .keyboardType(.numbersAndPunctuation)
                    #endif
                } footer: { Text("Personnumret visas bara på utskriften och skickas aldrig någonstans.").font(.footnote) }
            }
            .formStyle(.grouped).navigationTitle("Ändra profil")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { VisaEditToolbar(canSave: true, cancel: { dismiss() }, save: save) }
        }
    }

    private func save() {
        var p = person
        p.personnummer = p.personnummer.trimmingCharacters(in: .whitespaces)
        let now = Date()
        if p.hypersensitivity != original.hypersensitivity { p.hypersensitivityAt = now; p.hypersensitivityBy = store.operatorName }
        if p.medicinesNow != original.medicinesNow { p.medicinesNowAt = now; p.medicinesNowBy = store.operatorName }
        store.put(p, in: \.people)
        dismiss()
    }
}

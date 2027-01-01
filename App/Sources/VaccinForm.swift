import SwiftUI
import HealthCore

/// Add or change one dose. A dose by hand: person, product (suggestions fill the diseases), day, Spara.
struct DoseForm: View {
    let existing: VaccineDose?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let facts = VaccineFacts.shared
    private let m = Modules.module("vaccin")

    @State private var personID = ""
    @State private var product = ""
    @State private var diseases: Set<String> = []
    @State private var day = ""
    @State private var label = ""
    @State private var number = 0
    @State private var total = 0
    @State private var batch = ""
    @State private var place = ""
    @State private var vaccinator = ""
    @State private var planned = false
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var secondOpen = false
    @State private var loaded = false

    private var normalizedDay: String? { VaccineRules.normalizedDay(day) }
    private var canSave: Bool { normalizedDay != nil && !diseases.isEmpty && !personID.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                if store.data.livePeople.count > 1 {
                    Picker("Person", selection: $personID) {
                        ForEach(store.data.livePeople) { Text($0.name).tag($0.id) }
                    }
                    .accessibilityIdentifier("dose-person")
                }
                Section {
                    HStack {
                        TextField("Produkt, till exempel FSME-Immun", text: $product).multilineTextAlignment(.leading).accessibilityIdentifier("dose-product").macTypingRow("Produkt, till exempel FSME-Immun")
                        SearchPickButton(items: PickLists.products(facts), chosen: [], label: "Förslag", tint: m.ink(scheme), words: .swedish, key: "dose-product-menu", isOpen: $listOpen) { name in
                            if let p = facts.products.first(where: { $0.name == name }) { pick(p) }
                        }
                        .fixedSize()
                    }
                    SearchPickButton(title: "Skyddar mot", items: PickLists.diseases(facts), chosen: diseases, several: true, label: PickLists.diseaseWords(diseases, facts), tint: m.ink(scheme),
                                     words: .swedish, key: "dose-diseases", isOpen: $secondOpen) { diseases.toggle($0) }
                }
                Section {
                    HStack {
                        TextField("Dag: 2026-11-30, 2019-06 eller 2019", text: $day, prompt: Text(verbatim: "Dag: 2026-11-30, 2019-06 eller 2019")).multilineTextAlignment(.leading).macBoxed()
                            .accessibilityIdentifier("dose-day")
                            #if os(iOS)
                            .keyboardType(.numbersAndPunctuation)
                            #endif
                        Button("Idag") { day = Day.today }.accessibilityIdentifier("dose-today")
                    }
                    if !day.isEmpty && normalizedDay == nil {
                        Text("Skriv ÅÅÅÅ-MM-DD, ÅÅÅÅ-MM eller bara ÅÅÅÅ.").font(.footnote).foregroundStyle(.secondary)
                    }
                    Toggle("Planerad av mig (inte given än)", isOn: $planned).accessibilityIdentifier("dose-planned")
                }
                Section {
                    Stepper(number == 0 ? "Dosnummer: inte angivet" : "Dosnummer: \(number)", value: $number, in: 0...20).accessibilityIdentifier("dose-number")
                    Stepper(total == 0 ? "Antal doser i serien: inte angivet" : "Antal doser i serien: \(total)", value: $total, in: 0...20)
                    TextField("Beteckning på kortet, till exempel Påfyllnadsdos", text: $label).multilineTextAlignment(.leading).macTypingRow("Beteckning på kortet, till exempel Påfyllnadsdos")
                    TextField("Batchnummer", text: $batch).multilineTextAlignment(.leading).accessibilityIdentifier("dose-batch").macTypingRow("Batchnummer")
                    TextField("Plats", text: $place).multilineTextAlignment(.leading).macTypingRow("Plats")
                    TextField("Vaccinatör", text: $vaccinator).multilineTextAlignment(.leading).macTypingRow("Vaccinatör")
                }
                if let e = existing {
                    Section {
                        Button("Ta bort dosen", role: .destructive) {
                            store.remove(e.id, in: \.doses, undoWord: "Dosen"); dismiss()
                        }
                        .accessibilityIdentifier("dose-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(existing == nil ? "Lägg till dos" : "Ändra dos")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.disabled(listOpen || secondOpen).accessibilityIdentifier("dose-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen || secondOpen).accessibilityIdentifier("dose-save") }
            }
            .onAppear(perform: load)
            .onChange(of: product) { _, new in
                // A known product fills what it protects against, unless the person already chose.
                if diseases.isEmpty, let p = facts.product(named: new) { diseases = Set(p.diseases) }
            }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 480, minHeight: 600)
        #endif
        .accessibilityIdentifier("dose-form")
    }

    private func pick(_ p: VaccineProduct) { product = p.name; diseases = Set(p.diseases) }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            personID = e.meta.personID; product = e.product; diseases = Set(e.diseases); day = e.day; label = e.doseLabel; number = e.doseNumber
            total = e.seriesTotal; batch = e.batch; place = e.place; vaccinator = e.vaccinator; planned = !e.given
        } else {
            personID = store.personForNew
        }
    }

    private func save() {
        guard let d = normalizedDay else { return }
        var dose = existing ?? VaccineDose(meta: Meta(personID: personID, provenance: .typed, now: Date(), by: store.operatorName))
        dose.meta.personID = personID
        dose.product = product.trimmingCharacters(in: .whitespaces)
        // Keep the order of the facts so the card reads the same however the boxes were ticked.
        dose.diseases = facts.diseases.map(\.key).filter { diseases.contains($0) } + diseases.subtracting(facts.diseases.map(\.key)).sorted()
        dose.day = d
        dose.doseNumber = number; dose.seriesTotal = total
        let typed = label.trimmingCharacters(in: .whitespaces)
        dose.doseLabel = typed.isEmpty && number > 0 ? "Dos \(number)" : typed
        dose.batch = batch.trimmingCharacters(in: .whitespaces); dose.place = place.trimmingCharacters(in: .whitespaces)
        dose.vaccinator = vaccinator.trimmingCharacters(in: .whitespaces)
        dose.given = !planned
        store.put(dose, in: \.doses)
        dismiss()
    }
}

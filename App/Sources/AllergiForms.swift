import SwiftUI
import HealthCore

// The four sheets of Allergier (0.9, "form" lane). The page opens them with `.sheet { … }`.
// Data only through `Store`; every rule comes from `AllergiRules`. The app records "as stated": it never adds a group,
// never infers a cross-reaction and never advises.

// MARK: - Ny överkänslighet / Ändra överkänslighet

struct AllergiForm: View {
    var existing: Allergy? = nil
    var personID: String = ""

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("allergier")

    @State private var loaded = false
    @State private var who = ""
    @State private var substance = ""
    @State private var category = "annat"
    @State private var type = "okant"
    @State private var group = ""
    @State private var reaction = ""
    @State private var anaphylaxis = false
    @State private var certainty = "misstankt"
    @State private var confirmedBy = ""
    @State private var confirmedDay = ""
    @State private var firstDay = ""
    @State private var lastReactionDay = ""
    @State private var onCard = true
    /// A new entry follows the type's default for "På nödkortet" until the person touches the switch.
    @State private var onCardTouched = false
    @State private var ended = false
    @State private var endedDate = Date()
    /// An old entry whose end day is only a month or a year keeps it as text (a calendar would invent a day).
    @State private var endedPartial = ""
    @State private var endedWhy = ""
    @State private var note = ""
    @State private var paperIDs: [String] = []

    private var isNew: Bool { existing == nil }
    private var groupShown: Bool { ["lakemedel", "kontrast", "anestesi"].contains(category) }
    private var daysOK: Bool {
        AllergiDayText.isOK(firstDay) && AllergiDayText.isOK(lastReactionDay) && (certainty != "bekraftad" || AllergiDayText.isOK(confirmedDay))
            && (endedPartial.isEmpty || Day.isValid(afTrim(endedPartial)))
    }
    private var canSave: Bool { !afTrim(substance).isEmpty && daysOK }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("allergi-form-person")
                }
                Section {
                    TypingRow("Ämne") { TextField("", text: $substance, prompt: Text(verbatim: "t.ex. Penicillin")).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-form-substance") }
                    Picker("Grupp", selection: $category) {
                        ForEach(AllergyCategory.all) { c in Label(c.word, systemImage: c.symbol).tag(c.key) }
                    }.accessibilityIdentifier("allergi-form-category")
                    VStack(alignment: .leading, spacing: 2) {
                        Picker("Typ", selection: $type) { ForEach(AllergyType.all) { Text($0.word).tag($0.key) } }.accessibilityIdentifier("allergi-form-type")
                        Text(AllergyType.of(type).about).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("allergi-form-type-about")
                    }
                    if groupShown {
                        VStack(alignment: .leading, spacing: 2) {
                            TypingRow("Substansgrupp enligt vården") { TextField("", text: $group).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-form-group") }
                            Text("Skriv bara det vården har skrivit. Appen lägger aldrig till en grupp själv.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    if afTrim(substance).isEmpty { Text("Ämnet behövs för att spara.") }
                }
                Section {
                    TypingRow("Reaktion") { TextField("", text: $reaction).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-form-reaction") }
                    Toggle("Vården har kallat det anafylaxi", isOn: $anaphylaxis).accessibilityIdentifier("allergi-form-anaphylaxis")
                }
                Section {
                    Picker("Visshet", selection: $certainty) {
                        ForEach(AllergyCertainty.keys, id: \.self) { Text(AllergyCertainty.word($0)).tag($0) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("allergi-form-certainty")
                    if certainty == "bekraftad" {
                        TypingRow("Bekräftad av") { TextField("", text: $confirmedBy).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-form-confirmedby") }
                        AllergiDayText(label: "När", text: $confirmedDay, fieldID: "allergi-form-confirmedday")
                    }
                    AllergiDayText(label: "Först märkt", text: $firstDay, fieldID: "allergi-form-first")
                    AllergiDayText(label: "Senaste reaktion", text: $lastReactionDay, fieldID: "allergi-form-last")
                }
                Section {
                    Toggle("På nödkortet", isOn: Binding(get: { onCard && !ended }, set: { onCard = $0; onCardTouched = true }))
                        .disabled(ended).accessibilityIdentifier("allergi-form-oncard")
                } footer: {
                    Text("Nödkortet kan läsas utan att låsa upp appen.")
                }
                Section("Gäller inte längre") {
                    Toggle("Gäller inte längre", isOn: $ended.animation()).accessibilityIdentifier("allergi-form-ended")
                    if ended {
                        if endedPartial.isEmpty {
                            AllergiCalendarDay(label: "Sedan", date: $endedDate, fieldID: "allergi-form-endedday", module: m)
                        } else {
                            AllergiDayText(label: "Sedan", text: $endedPartial, fieldID: "allergi-form-endedday")
                        }
                        TypingRow("Varför") { TextField("", text: $endedWhy).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-form-endedwhy") }
                    }
                }
                Section {
                    RichNoteRow("Anteckning", text: $note, module: m, minLines: 2, id: "allergi-form-note")
                }
                AllergiPapers(paperIDs: $paperIDs, personID: who, idPrefix: "allergi-form")
                if let e = existing {
                    Section {
                        Button("Ta bort", role: .destructive) {
                            store.remove(e.id, in: \.allergies, undoWord: "Överkänsligheten")
                            dismiss()
                        }.accessibilityIdentifier("allergi-form-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Ny överkänslighet" : "Ändra överkänslighet")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("allergi-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("allergi-form-save") }
            }
            .onAppear(perform: load)
            .onChange(of: type) { _, t in if loaded, isNew, !onCardTouched { onCard = AllergiRules.cardDefault(type: t) } }
            // An entry that no longer applies leaves the card.
            .onChange(of: ended) { _, on in if on { onCard = false } }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 760)
        .accessibilityIdentifier("allergi-form")
    }

    private func load() {
        guard !loaded else { return }
        if let e = existing {
            who = e.meta.personID; substance = e.substance; category = e.category; type = e.type; group = e.group; reaction = e.reaction
            anaphylaxis = e.anaphylaxis; certainty = e.certainty; confirmedBy = e.confirmedBy; confirmedDay = e.confirmedDay
            firstDay = e.firstDay; lastReactionDay = e.lastReactionDay; onCard = e.onCard; onCardTouched = true
            ended = !e.endedDay.isEmpty; endedWhy = e.endedWhy; note = e.note; paperIDs = e.paperIDs
            if Day.isExact(e.endedDay), let d = Day.date(e.endedDay) { endedDate = d } else if !e.endedDay.isEmpty { endedPartial = e.endedDay }
            else { endedDate = Day.date(Day.today) ?? Date() }
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            onCard = AllergiRules.cardDefault(type: type)
            endedDate = Day.date(Day.today) ?? Date()
        }
        loaded = true
    }

    private func save() {
        var x = existing ?? Allergy(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.substance = afTrim(substance); x.category = category; x.type = type; x.group = afTrim(group); x.reaction = afTrim(reaction)
        x.anaphylaxis = anaphylaxis; x.certainty = certainty; x.confirmedBy = afTrim(confirmedBy); x.confirmedDay = afTrim(confirmedDay)
        x.firstDay = afTrim(firstDay); x.lastReactionDay = afTrim(lastReactionDay)
        x.endedDay = ended ? (endedPartial.isEmpty ? Day.text(endedDate) : afTrim(endedPartial)) : ""
        x.endedWhy = ended ? afTrim(endedWhy) : ""
        x.onCard = ended ? false : onCard
        x.note = afTrim(note); x.paperIDs = paperIDs
        if isNew { x.meta.personID = who }
        guard AllergiRules.canSave(x) else { return }
        store.put(x, in: \.allergies)
        dismiss()
    }
}

// MARK: - Ny adrenalinpenna / Ändra adrenalinpenna

struct AllergiPenForm: View {
    var existing: RescuePen? = nil
    var personID: String = ""

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("allergier")

    @State private var loaded = false
    @State private var who = ""
    @State private var name = ""
    /// 0 = "Inte sagt".
    @State private var month = 0
    @State private var year = 0
    /// A pen that was saved with a whole day keeps it until the person chooses month and year instead.
    @State private var fullDay = ""
    @State private var count = 1
    @State private var place = ""
    @State private var note = ""

    private static let months = ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"]
    private var isNew: Bool { existing == nil }
    private var thisYear: Int { Int(Day.today.prefix(4)) ?? 2026 }
    private var years: [Int] {
        var r = Array((thisYear - 1)...(thisYear + 4))
        if year != 0, !r.contains(year) { r.append(year); r.sort() }
        return r
    }
    private var expiry: String {
        if !fullDay.isEmpty { return fullDay }
        return month == 0 ? "" : String(format: "%04d-%02d", year == 0 ? thisYear : year, month)
    }
    private var canSave: Bool { !afTrim(name).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("allergi-pen-person")
                }
                Section {
                    TypingRow("Namn och styrka, som det står på pennan") { TextField("", text: $name, prompt: Text(verbatim: "t.ex. Epipen 300 mikrogram")).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-pen-name") }
                } footer: {
                    if afTrim(name).isEmpty { Text("Namnet behövs för att spara.") }
                }
                Section {
                    if fullDay.isEmpty {
                        Picker("Går ut, månad", selection: $month) {
                            Text("Inte sagt").tag(0)
                            ForEach(1...12, id: \.self) { Text(Self.months[$0 - 1]).tag($0) }
                        }.accessibilityIdentifier("allergi-pen-month")
                        if month != 0 {
                            Picker("Går ut, år", selection: $year) { ForEach(years, id: \.self) { Text(verbatim: String($0)).tag($0) } }.accessibilityIdentifier("allergi-pen-year")
                        }
                    } else {
                        LabeledContent("Går ut") { Text(verbatim: Day.shown(fullDay)).monospacedDigit() }.accessibilityIdentifier("allergi-pen-fullday")
                        Button("Välj månad och år i stället") { fullDay = ""; month = 0 }.buttonStyle(.borderless).accessibilityIdentifier("allergi-pen-fullday-clear")
                    }
                } footer: {
                    Text("Månaden och året som står tryckta på pennan.")
                }
                Section {
                    LabeledContent("Antal") {
                        Stepper(value: $count, in: 1...6) { Text(verbatim: String(count)).monospacedDigit() }.accessibilityIdentifier("allergi-pen-count")
                    }
                    TypingRow("Förvaras") { TextField("", text: $place, prompt: Text(verbatim: "t.ex. röda väskan")).multilineTextAlignment(.leading).accessibilityIdentifier("allergi-pen-place") }
                }
                Section {
                    RichNoteRow("Anteckning", text: $note, module: m, minLines: 2, id: "allergi-pen-note")
                }
                if let e = existing {
                    Section {
                        Button("Ta bort", role: .destructive) {
                            store.remove(e.id, in: \.pens, undoWord: "Pennan")
                            dismiss()
                        }.accessibilityIdentifier("allergi-pen-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Ny adrenalinpenna" : "Ändra adrenalinpenna")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("allergi-pen-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("allergi-pen-save") }
            }
            .onAppear(perform: load)
            .onChange(of: month) { _, mo in if loaded, mo != 0, year == 0 { year = thisYear } }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 500, minHeight: 520)
        .accessibilityIdentifier("allergi-pen-form")
    }

    private func load() {
        guard !loaded else { return }
        if let e = existing {
            who = e.meta.personID; name = e.name; count = min(6, max(1, e.count)); place = e.place; note = e.note
            let t = afTrim(e.expiry)
            if t.count == 7, Day.isExact(t + "-01"), let y = Int(t.prefix(4)), let mo = Int(t.suffix(2)) { year = y; month = mo }
            else if !t.isEmpty { fullDay = t }   // a whole day, or a text nobody should lose
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            year = thisYear
        }
        loaded = true
    }

    private func save() {
        var x = existing ?? RescuePen(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.name = afTrim(name); x.expiry = expiry; x.count = count; x.place = afTrim(place); x.note = afTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.pens)
        dismiss()
    }
}

// MARK: - Läkarens plan

struct AllergiPlanSheet: View {
    let personID: String

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("allergier")

    @State private var loaded = false
    @State private var plan = ""
    @State private var paperIDs: [String] = []

    private var person: Person? { store.data.person(personID) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    RichNoteRow("Planen", text: $plan, module: m, minLines: 6, id: "allergi-plan-note")
                } footer: {
                    Text("Skriv av planen från pappret, eller lägg till pappret.")
                }
                AllergiPapers(paperIDs: $paperIDs, personID: personID, idPrefix: "allergi-plan", header: "Pappret med planen",
                              footer: "Appen skriver aldrig en plan själv. Planens text står inte på nödkortet.")
            }
            .formStyle(.grouped).navigationTitle("Läkarens plan")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("allergi-plan-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(person == nil).accessibilityIdentifier("allergi-plan-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 520)
        .accessibilityIdentifier("allergi-plan")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let p = person { plan = p.allergyPlan; paperIDs = p.allergyPlanPaperIDs }
    }

    private func save() {
        guard var p = person else { return }
        p.allergyPlan = afTrim(plan); p.allergyPlanPaperIDs = paperIDs
        store.put(p, in: \.people)
        dismiss()
    }
}

// MARK: - Nödkortet för <förnamn>

struct AllergiCardEditForm: View {
    let personID: String

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("allergier")

    @State private var loaded = false
    @State private var noDrugAllergies = false
    @State private var conditions = ""
    @State private var implants = ""
    @State private var important = ""
    @State private var language = ""
    @State private var blood = ""
    @State private var bloodSource = ""
    @State private var contacts: [EmergencyContact] = []
    @State private var cardOpen = true
    @State private var cardPersonnummer = false
    @State private var dropTarget = ""

    private var person: Person? { store.data.person(personID) }
    private var hasDrugAllergy: Bool { AllergiRules.active(store.data, person: personID).contains { $0.category == "lakemedel" } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Inga kända läkemedelsallergier", isOn: Binding(get: { noDrugAllergies && !hasDrugAllergy }, set: { noDrugAllergies = $0 }))
                        .disabled(hasDrugAllergy).accessibilityIdentifier("card-edit-nodrug")
                } footer: {
                    if hasDrugAllergy { Text("Du har en överkänslighet mot läkemedel i listan.") }
                    else { Text("Överkänsligheter kommer från listan här i Allergier. Läkemedel kommer från delen Läkemedel.") }
                }
                Section {
                    TypingRow("Tillstånd och diagnoser") { TextField("", text: $conditions).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-conditions") }
                    TypingRow("Implantat") { TextField("", text: $implants, prompt: Text(verbatim: "Pacemaker, insulinpump …")).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-implants") }
                    TypingRow("Viktigt att veta") { TextField("", text: $important).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-important") }
                    TypingRow("Språk") { TextField("", text: $language).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-language") }
                }
                Section {
                    TypingRow("Blodgrupp, som du själv uppger") { TextField("", text: $blood).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-blood") }
                    TypingRow("Enligt") { TextField("", text: $bloodSource, prompt: Text(verbatim: "blodgivarkort")).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-bloodsource") }
                } footer: {
                    Text("Vården testar alltid blodgruppen själv.")
                }
                Section {
                    ForEach($contacts) { $c in
                        contactRow($c)
                    }
                    Button { contacts.append(EmergencyContact()) } label: { Label("Lägg till kontakt", systemImage: "person.badge.plus") }
                        .accessibilityIdentifier("card-edit-add-contact")
                } header: { Text("Nödkontakter") } footer: {
                    if contacts.count > 1 { Text("Dra i de tre strecken för att ändra ordning.") }
                }
                Section {
                    Toggle("Nödkortet får öppnas utan att låsa upp appen", isOn: $cardOpen).accessibilityIdentifier("card-edit-open")
                    Toggle("Visa personnummer på nödkortet", isOn: $cardPersonnummer).accessibilityIdentifier("card-edit-personnummer")
                } header: { Text("Utan upplåsning") }
            }
            .formStyle(.grouped).navigationTitle(Text(verbatim: "Nödkortet för " + afFirst(person?.name ?? "")))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("card-edit-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(person == nil).accessibilityIdentifier("card-edit-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 540, minHeight: 760)
        .accessibilityIdentifier("card-edit")
    }

    /// One contact: three typed fields, "Ta bort", and a handle to drag the row to another place (never arrows).
    @ViewBuilder private func contactRow(_ c: Binding<EmergencyContact>) -> some View {
        let id = c.wrappedValue.id
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Dra", systemImage: "line.3.horizontal").font(.footnote).foregroundStyle(.secondary)
                    .draggable(id).accessibilityIdentifier("card-edit-contact-handle-\(id)")
                Spacer()
                Button("Ta bort", role: .destructive) { contacts.removeAll { $0.id == id } }
                    .buttonStyle(.borderless).accessibilityIdentifier("card-edit-contact-remove-\(id)")
            }
            TypingRow("Namn") { TextField("", text: c.name).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-contact-name-\(id)") }
            TypingRow("Relation") { TextField("", text: c.relation, prompt: Text(verbatim: "t.ex. maka, son")).multilineTextAlignment(.leading).accessibilityIdentifier("card-edit-contact-relation-\(id)") }
            TypingRow("Telefon") {
                TextField("", text: c.phone).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("card-edit-contact-phone-\(id)")
                    #if os(iOS)
                    .keyboardType(.phonePad)
                    #endif
            }
        }
        .padding(.vertical, 2)
        .background(dropTarget == id ? m.fill.opacity(0.12) : Color.clear)
        .dropDestination(for: String.self) { ids, _ in
            guard let dragged = ids.first else { return false }
            return move(dragged, onto: id)
        } isTargeted: { over in dropTarget = over ? id : (dropTarget == id ? "" : dropTarget) }
    }

    /// Puts the dragged contact where the target stands.
    @discardableResult private func move(_ dragged: String, onto target: String) -> Bool {
        guard dragged != target, let from = contacts.firstIndex(where: { $0.id == dragged }), let to = contacts.firstIndex(where: { $0.id == target }) else { return false }
        let item = contacts.remove(at: from)
        contacts.insert(item, at: to)
        return true
    }

    private func load() {
        guard !loaded, let p = person else { return }
        noDrugAllergies = p.noKnownDrugAllergies; conditions = p.cardConditions; implants = p.implants; important = p.importantToKnow; language = p.language
        blood = p.bloodType; bloodSource = p.bloodTypeSource; contacts = p.emergencyContacts; cardOpen = p.cardOpen; cardPersonnummer = p.cardPersonnummer
        loaded = true
    }

    private func save() {
        guard var p = person else { return }
        p.noKnownDrugAllergies = noDrugAllergies && !hasDrugAllergy
        p.cardConditions = afTrim(conditions); p.implants = afTrim(implants); p.importantToKnow = afTrim(important); p.language = afTrim(language)
        p.bloodType = afTrim(blood); p.bloodTypeSource = afTrim(bloodSource)
        // A row nobody filled in is not a contact.
        p.emergencyContacts = contacts.map { EmergencyContact(id: $0.id, name: afTrim($0.name), relation: afTrim($0.relation), phone: afTrim($0.phone)) }
            .filter { !$0.name.isEmpty || !$0.relation.isEmpty || !$0.phone.isEmpty }
        p.cardOpen = cardOpen; p.cardPersonnummer = cardPersonnummer
        store.put(p, in: \.people)
        dismiss()
    }
}

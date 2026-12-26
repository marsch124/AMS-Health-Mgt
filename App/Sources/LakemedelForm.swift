import SwiftUI
import HealthCore
import UserNotifications

/// Add or change one medicine (a sheet, Avbryt / Spara).
struct LakemedelForm: View {
    @Environment(\.colorScheme) private var scheme
    let existing: Medicine?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    private let m = Modules.module("lakemedel")

    @State private var med = Medicine()
    @State private var personID = ""
    @State private var withdrawals = ""
    @State private var loaded = false
    @State private var addingTime = false
    @State private var addingRoutine = false
    @State private var timePick = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var routine = ""
    @State private var casesOpen = false
    /// Whether the system lets this device remind.
    @State private var status: UNAuthorizationStatus = .authorized
    @Environment(\.scenePhase) private var phase

    private var isNew: Bool { existing == nil }
    private var hasClock: Bool { med.slots.contains { LakemedelRules.clockSlot($0) != nil } }
    private func dayOK(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespaces).isEmpty || VaccineRules.normalizedDay(s) != nil }
    private var validOK: Bool { med.validUntil.trimmingCharacters(in: .whitespaces).isEmpty || (VaccineRules.normalizedDay(med.validUntil).map(Day.isExact) ?? false) }
    private var withdrawalsOK: Bool { withdrawals.isEmpty || (Int(withdrawals).map { $0 >= 0 } ?? false) }
    private var canSave: Bool { !med.name.trimmingCharacters(in: .whitespaces).isEmpty && dayOK(med.startDay) && dayOK(med.endDay) && validOK && withdrawalsOK }
    private var personConditions: [Condition] {
        let who = isNew ? personID : med.meta.personID
        return store.data.conditions.filter { !$0.isRemoved && (who.isEmpty || $0.meta.personID == who) }.sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $personID) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("lakemedel-form-person")
                }
                Section {
                    TypingRow("Namn") { TextField("", text: $med.name).accessibilityIdentifier("lakemedel-form-name").multilineTextAlignment(.leading) }
                    Picker("Sort", selection: $med.kind) {
                        ForEach(MedicineKind.all) { Text($0.word).tag($0.key) }
                        Text("Inte angivet").tag("")
                    }.accessibilityIdentifier("lakemedel-form-kind")
                    TypingRow("Styrka") { TextField("", text: $med.strength).accessibilityIdentifier("lakemedel-form-strength").multilineTextAlignment(.leading) }
                    TypingRow("Substans") { TextField("", text: $med.substance).multilineTextAlignment(.leading) }
                    TypingRow("Form") { TextField("", text: $med.form).multilineTextAlignment(.leading) }
                    TypingRow("Dos, som det står") { TextField("", text: $med.dosage).multilineTextAlignment(.leading) }
                    TypingRow("Varför") { TextField("", text: $med.reason).multilineTextAlignment(.leading) }
                    TypingRow("Skrev ut eller rekommenderade") { TextField("", text: $med.prescriber).multilineTextAlignment(.leading) }
                }
                Section {
                    Toggle("Vid behov", isOn: $med.asNeeded).accessibilityIdentifier("lakemedel-form-asneeded")
                    if !med.asNeeded {
                        ForEach(Array(med.slots.enumerated()), id: \.offset) { i, s in
                            HStack {
                                Text(verbatim: s)
                                Spacer()
                                Button("Ta bort") { med.slots.remove(at: i) }.buttonStyle(.bordered).controlSize(.small).tint(Modules.module("lakemedel").ink(scheme)).accessibilityIdentifier("lakemedel-form-slot-remove-\(i)")
                            }
                        }
                        HStack(spacing: 12) {
                            Button { addingTime.toggle(); addingRoutine = false } label: { HStack(spacing: 4) { Image(systemName: "plus"); Text("Klockslag") } }
                                .buttonStyle(.bordered).controlSize(.small).tint(Modules.module("lakemedel").ink(scheme)).accessibilityIdentifier("lakemedel-form-add-time")
                            Button { addingRoutine.toggle(); addingTime = false } label: { HStack(spacing: 4) { Image(systemName: "plus"); Text("Rutin") } }
                                .buttonStyle(.bordered).controlSize(.small).tint(Modules.module("lakemedel").ink(scheme)).accessibilityIdentifier("lakemedel-form-add-routine")
                        }
                        if addingTime {
                            HStack {
                                DatePicker("Klockan", selection: $timePick, displayedComponents: .hourAndMinute)
                                Button("Lägg till") {
                                    let c = Calendar.current.dateComponents([.hour, .minute], from: timePick)
                                    add(String(format: "%02d:%02d", c.hour ?? 8, c.minute ?? 0)); addingTime = false
                                }.buttonStyle(.borderless).accessibilityIdentifier("lakemedel-form-time-add")
                            }
                        }
                        if addingRoutine {
                            HStack {
                                TextField("Till exempel Efter frukost", text: $routine).multilineTextAlignment(.leading).accessibilityIdentifier("lakemedel-form-routine").macTypingRow("Till exempel Efter frukost")
                                Button("Lägg till") { add(routine.trimmingCharacters(in: .whitespaces)); routine = ""; addingRoutine = false }
                                    .buttonStyle(.borderless).disabled(routine.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                        }
                        if hasClock {
                            Toggle("Påminn vid klockslaget", isOn: $med.timeCritical).accessibilityIdentifier("lakemedel-form-remind")
                            if med.timeCritical { remindProblem }
                        }
                    }
                } header: { Text("När") } footer: {
                    if !med.asNeeded && hasClock { Text("Låsskärmen visar bara ”\(LakemedelRules.reminderText)” — aldrig namnet.").font(.footnote) }
                }
                Section {
                    dayField("Startdag: 2026-11-30, 2019-06 eller 2019", $med.startDay, id: "lakemedel-form-start")
                    dayField("Slutdag: 2026-11-30, 2019-06 eller 2019", $med.endDay, id: "lakemedel-form-end")
                } header: { Text("Period") }
                Section {
                    TypingRow("Uttag kvar") { TextField("", text: $withdrawals).accessibilityIdentifier("lakemedel-form-withdrawals").multilineTextAlignment(.leading) }
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                    HStack {
                        TypingRow("Giltig till") { TextField("2027-03-14", text: $med.validUntil).accessibilityIdentifier("lakemedel-form-valid").multilineTextAlignment(.leading) }
                            #if os(iOS)
                            .keyboardType(.numbersAndPunctuation)
                            #endif
                        Button("Idag") { med.validUntil = Day.today }
                    }
                    if !validOK { Text("Skriv ÅÅÅÅ-MM-DD.").font(.footnote).foregroundStyle(.secondary) }
                    if !withdrawalsOK { Text("Skriv ett heltal.").font(.footnote).foregroundStyle(.secondary) }
                } header: { Text("Recept") }
                Section {
                    TypingRow("ATC-kod") { TextField("", text: $med.atc).autocorrectionDisabled().multilineTextAlignment(.leading) }
                    TypingRow("Varunummer") { TextField("", text: $med.productNumber).autocorrectionDisabled().multilineTextAlignment(.leading) }
                } footer: { Text("Skriv bara av det som står på förpackningen eller receptet.").font(.footnote) }
                if !personConditions.isEmpty {
                    Section {
                        DisclosureGroup(isExpanded: $casesOpen) {
                            ForEach(personConditions) { c in
                                Toggle(c.name, isOn: Binding(get: { med.conditionIDs.contains(c.id) },
                                                             set: { on in if on { if !med.conditionIDs.contains(c.id) { med.conditionIDs.append(c.id) } } else { med.conditionIDs.removeAll { $0 == c.id } } }))
                            }
                        } label: {
                            let names = personConditions.filter { med.conditionIDs.contains($0.id) }.map(\.name)
                            Text(names.isEmpty ? "Hör till ärende: välj" : "Hör till ärende: " + names.joined(separator: ", "))
                        }
                        .accessibilityIdentifier("lakemedel-form-cases")
                    }
                }
                Section { RichNoteRow("Anteckning", text: $med.note, module: Modules.module("lakemedel"), minLines: 3, id: "lakemedel-form-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort läkemedlet", role: .destructive) {
                            store.remove(e.id, in: \.medicines, undoWord: "Läkemedlet")
                            Task { await LakemedelNotifier.reschedule(store) }
                            dismiss()
                        }.accessibilityIdentifier("lakemedel-form-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt läkemedel" : "Ändra läkemedel")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("lakemedel-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("lakemedel-form-save") }
            }
            .onAppear(perform: load)
            .task { if !store.isTestRun { status = await SummaryNotifier.status() } }
            .onChange(of: phase) { _, now in if now == .active, !store.isTestRun { Task { status = await SummaryNotifier.status() } } }     // back from the device's Settings
            .onChange(of: med.timeCritical) { _, on in if on { askPermissionOnce() } }
        }
        .tint(Modules.module("lakemedel").ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: 640)
        .accessibilityIdentifier("lakemedel-form")
    }

    private func dayField(_ prompt: String, _ text: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                TypingRow(String(prompt.prefix(while: { $0 != ":" }))) { TextField(String(prompt.drop(while: { $0 != ":" }).dropFirst()).trimmingCharacters(in: .whitespaces), text: text).accessibilityIdentifier(id).multilineTextAlignment(.leading) }
                    #if os(iOS)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
                Button("Idag") { text.wrappedValue = Day.today }
            }
            if !dayOK(text.wrappedValue) { Text("Skriv ÅÅÅÅ-MM-DD, ÅÅÅÅ-MM eller bara ÅÅÅÅ.").font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private func add(_ slot: String) {
        let t = slot.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !med.slots.contains(t) else { return }
        med.slots.append(t)
    }

    /// The footnote under the switch says what the reminder is; the first time it is switched on the system asks.
    private func askPermissionOnce() {
        guard !store.isTestRun else { return }
        Task {
            if await SummaryNotifier.status() == .notDetermined { _ = await SummaryNotifier.askPermission(); await AllNotices.reschedule(store) }
            status = await SummaryNotifier.status()
        }
    }

    /// Why this device would stay silent, when it would.
    @ViewBuilder private var remindProblem: some View {
        if !store.device.summaryHere {
            Text("Den här enheten visar inga påminnelser: ”Visa på den här enheten” är av i Inställningar.").font(.footnote).foregroundStyle(.secondary)
        } else if status == .denied {
            Text("Påminnelser är avstängda för appen i enhetens inställningar.").font(.footnote).foregroundStyle(.secondary)
        } else if status == .notDetermined {
            Button { askPermissionOnce() } label: { Label("Tillåt påminnelser", systemImage: "bell") }.accessibilityIdentifier("lakemedel-form-allow")
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            med = e; withdrawals = e.withdrawalsLeft.map(String.init) ?? ""
        } else {
            personID = store.personForNew
            med = Medicine(meta: Meta(personID: personID, provenance: .typed, now: Date(), by: store.operatorName), inUse: true, startDay: Day.today)
        }
    }

    private func save() {
        var x = med
        func t(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        x.name = t(x.name); x.strength = t(x.strength); x.substance = t(x.substance); x.form = t(x.form); x.dosage = t(x.dosage); x.reason = t(x.reason)
        x.prescriber = t(x.prescriber); x.atc = t(x.atc); x.productNumber = t(x.productNumber); x.note = t(x.note)
        x.startDay = VaccineRules.normalizedDay(x.startDay) ?? ""; x.endDay = VaccineRules.normalizedDay(x.endDay) ?? ""; x.validUntil = VaccineRules.normalizedDay(x.validUntil) ?? ""
        x.withdrawalsLeft = Int(withdrawals)
        if x.asNeeded { x.slots = [] }
        if !x.slots.contains(where: { LakemedelRules.clockSlot($0) != nil }) { x.timeCritical = false }
        if isNew { x.meta.personID = personID }
        store.put(x, in: \.medicines)
        Task { await LakemedelNotifier.reschedule(store) }
        dismiss()
    }
}

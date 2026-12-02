import SwiftUI
import HealthCore

// The sheets of Hörsel (1.4, lane "sida"): a hearing test, a hearing aid, a care line on an aid, an ear problem, a loud day.
// Each is a grouped Form with Avbryt / Spara (Escape = Avbryt on the Mac), days as 2026-12-01 with Apple's calendar, Swedish words.
// Data only through `Store`. Tone: nothing is coloured by how a test turned out; choices are plain chips in the part's colour.

private let horselModule = Modules.module("horsel")
private func horselTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

/// A round-cornered choice: part colour full when chosen, outlined when not. Never red or amber.
struct HorselChip: View {
    let word: String
    let on: Bool
    let id: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            Text(word)
                .font(.subheadline).lineLimit(1).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 7)
                .foregroundStyle(on ? Color.white : horselModule.ink(scheme))
                .background(on ? horselModule.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(horselModule.ink(scheme), lineWidth: on ? 0 : 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

private struct HorselPersonRow: View {
    @Binding var who: String
    let id: String
    @EnvironmentObject private var store: Store
    var body: some View {
        if store.data.livePeople.count > 1 {
            Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier(id)
        }
    }
}

private struct HorselSideChips: View {
    @Binding var side: String
    let prefix: String
    var body: some View {
        ChipFlow(spacing: 6) {
            ForEach(HearingSide.all, id: \.key) { s in HorselChip(word: s.word, on: side == s.key, id: "\(prefix)-side-\(s.key)") { side = s.key } }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("\(prefix)-side")
    }
}

private struct HorselHelpedChips: View {
    @Binding var helped: String
    let prefix: String
    var body: some View {
        ChipFlow(spacing: 6) {
            ForEach(SleepHelped.all, id: \.key) { h in
                HorselChip(word: h.word, on: helped == h.key, id: "\(prefix)-helped-\(h.key.isEmpty ? "none" : h.key)") { helped = h.key }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("\(prefix)-helped")
    }
}

// MARK: - Nytt hörseltest / Ändra hörseltest

/// One ear's six thresholds: a stepper per frequency (dB HL, steps of 5) and "ej mätt" per frequency.
private struct EarValuesSection: View {
    let title: String
    @Binding var values: [Int]
    let prefix: String
    private static let start = 20

    var body: some View {
        Section {
            ForEach(0..<6, id: \.self) { i in
                let missing = values[i] == HearingTest.missing
                HStack(spacing: 10) {
                    Text(verbatim: HearingFrequencies.label[i] + " Hz").monospacedDigit().frame(minWidth: 70, alignment: .leading)
                    Spacer(minLength: 0)
                    if missing {
                        Text("ej mätt").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Text(verbatim: "\(values[i]) dB").monospacedDigit()
                        Stepper("", value: Binding(get: { values[i] }, set: { values[i] = $0 }), in: -10...120, step: 5)
                            .labelsHidden().fixedSize()
                            .accessibilityIdentifier("\(prefix)-\(HearingFrequencies.hz[i])")
                    }
                    Text("ej mätt").font(.caption).foregroundStyle(.secondary)
                    Toggle("ej mätt", isOn: Binding(
                        get: { values[i] == HearingTest.missing },
                        set: { values[i] = $0 ? HearingTest.missing : Self.start }))
                        .labelsHidden().fixedSize().accessibilityIdentifier("\(prefix)-missing-\(HearingFrequencies.hz[i])")
                }
            }
        } header: { Text(title) }
    }
}

struct HearingTestForm: View {
    var existing: HearingTest? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var place = ""
    @State private var left = Array(repeating: HearingTest.missing, count: 6)
    @State private var right = Array(repeating: HearingTest.missing, count: 6)
    @State private var speechLeftOn = false
    @State private var speechRightOn = false
    @State private var speechLeft = 90
    @State private var speechRight = 90
    @State private var paperID = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : horselTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }
    private var paperBinding: Binding<[String]> { Binding(get: { paperID.isEmpty ? [] : [paperID] }, set: { paperID = $0.last ?? "" }) }

    var body: some View {
        NavigationStack {
            Form {
                HorselPersonRow(who: $who, id: "horsel-testform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "horsel-testform-day", m: horselModule)
                    LabeledContent("Var") {
                        TextField("", text: $place, prompt: Text("t.ex. Audionomen")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("horsel-testform-place").macTypingRow("")
                    }
                } footer: { Text("Skriv av siffrorna från audiogrammet, i dB, så som de står på pappret.") }
                EarValuesSection(title: "Vänster öra", values: $left, prefix: "horsel-testform-left")
                EarValuesSection(title: "Höger öra", values: $right, prefix: "horsel-testform-right")
                Section {
                    Toggle("Vänster öra mätt", isOn: $speechLeftOn.animation()).accessibilityIdentifier("horsel-testform-speechleft-on")
                    if speechLeftOn {
                        Stepper(value: $speechLeft, in: 0...100, step: 2) { Text(verbatim: "Vänster \(speechLeft) %").monospacedDigit() }.accessibilityIdentifier("horsel-testform-speechleft")
                    }
                    Toggle("Höger öra mätt", isOn: $speechRightOn.animation()).accessibilityIdentifier("horsel-testform-speechright-on")
                    if speechRightOn {
                        Stepper(value: $speechRight, in: 0...100, step: 2) { Text(verbatim: "Höger \(speechRight) %").monospacedDigit() }.accessibilityIdentifier("horsel-testform-speechright")
                    }
                } header: { Text("Taluppfattning i tystnad") } footer: { Text("Procent av orden som uppfattades. Lämna av om det inte mättes.") }
                AllergiPapers(paperIDs: paperBinding, personID: who, idPrefix: "horsel-testform", header: "Papper med audiogrammet")
                Section { RichNoteRow("Anteckning", text: $note, module: horselModule, minLines: 2, id: "horsel-testform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort testet", role: .destructive) {
                            store.remove(e.id, in: \.hearingTests, undoWord: "Hörseltestet")
                            dismiss()
                        }.accessibilityIdentifier("horsel-testform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt hörseltest" : "Ändra hörseltest")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-testform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("horsel-testform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(horselModule.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 700)
        .accessibilityIdentifier("horsel-testform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; place = e.place; left = e.left; right = e.right; paperID = e.paperID; note = e.note
            speechLeftOn = e.speechLeft >= 0; speechRightOn = e.speechRight >= 0
            if e.speechLeft >= 0 { speechLeft = e.speechLeft }
            if e.speechRight >= 0 { speechRight = e.speechRight }
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? HearingTest(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.place = horselTrim(place); x.left = left; x.right = right
        x.speechLeft = speechLeftOn ? speechLeft : -1; x.speechRight = speechRightOn ? speechRight : -1
        x.paperID = paperID; x.note = horselTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.hearingTests)
        dismiss()
    }
}

// MARK: - Ny hörapparat

struct HearingAidForm: View {
    var existing: HearingAid? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var name = ""
    @State private var side = "bada"
    @State private var boughtDate = Date()
    @State private var boughtPartial = ""
    @State private var hasWarranty = false
    @State private var warrantyDate = Date()
    @State private var warrantyPartial = ""
    @State private var going = true
    @State private var toDate = Date()
    @State private var toPartial = ""
    @State private var note = ""
    @State private var careSheet = false

    private var isNew: Bool { existing == nil }
    private var boughtText: String { boughtPartial.isEmpty ? Day.text(boughtDate) : horselTrim(boughtPartial) }
    private var warrantyText: String { hasWarranty ? (warrantyPartial.isEmpty ? Day.text(warrantyDate) : horselTrim(warrantyPartial)) : "" }
    private var toText: String { going ? "" : (toPartial.isEmpty ? Day.text(toDate) : horselTrim(toPartial)) }
    private var canSave: Bool { [boughtPartial, warrantyPartial, toPartial].allSatisfy { KroppsvardDayRow.isOK(partial: $0) } }
    /// Always read fresh: care lines are saved by their own sheet, so this form never holds a stale copy.
    private var fresh: HearingAid? { existing.flatMap { e in store.data.hearingAids.first { $0.id == e.id && !$0.isRemoved } } }

    var body: some View {
        NavigationStack {
            Form {
                HorselPersonRow(who: $who, id: "horsel-aidform-person").disabled(!isNew)
                Section {
                    LabeledContent("Namn eller modell") {
                        TextField("", text: $name, prompt: Text("t.ex. Hörapparat från audionomen")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("horsel-aidform-name").macTypingRow("")
                    }
                    HorselSideChips(side: $side, prefix: "horsel-aidform")
                } header: { Text("Vilken hörapparat") }
                Section {
                    KroppsvardDayRow(label: "Köpt", date: $boughtDate, partial: $boughtPartial, fieldID: "horsel-aidform-bought", m: horselModule)
                    Toggle("Har garanti", isOn: $hasWarranty.animation()).accessibilityIdentifier("horsel-aidform-haswarranty")
                    if hasWarranty { KroppsvardDayRow(label: "Garanti till", date: $warrantyDate, partial: $warrantyPartial, fieldID: "horsel-aidform-warranty", m: horselModule) }
                    Toggle("Används fortfarande", isOn: $going.animation()).accessibilityIdentifier("horsel-aidform-going")
                    if !going { KroppsvardDayRow(label: "Ur bruk", date: $toDate, partial: $toPartial, fieldID: "horsel-aidform-to", m: horselModule) }
                }
                if let a = fresh {
                    Section {
                        ForEach(Array(a.care.enumerated()), id: \.offset) { _, c in Text(verbatim: HearingRules.careLine(c)).font(.subheadline) }
                        Button { careSheet = true } label: { Label("Ny skötsel", systemImage: "plus") }.accessibilityIdentifier("horsel-aidform-addcare")
                    } header: { Text("Skötsel") }
                } else if isNew {
                    Section { EmptyView() } footer: { Text("Batteribyte, filter, service och justeringar skrivs in på sidan när hörapparaten är sparad.") }
                }
                Section { RichNoteRow("Anteckning", text: $note, module: horselModule, minLines: 2, id: "horsel-aidform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort hörapparaten", role: .destructive) {
                            store.remove(e.id, in: \.hearingAids, undoWord: "Hörapparaten")
                            dismiss()
                        }.accessibilityIdentifier("horsel-aidform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Ny hörapparat" : "Ändra hörapparat")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-aidform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("horsel-aidform-save") }
            }
            .onAppear(perform: load)
            .sheet(isPresented: $careSheet) { if let e = existing { HearingCareForm(aidID: e.id) } }
        }
        .tint(horselModule.ink(scheme))
        .macSheetFrame(minWidth: 540, minHeight: 640)
        .accessibilityIdentifier("horsel-aidform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; name = e.name; side = e.side; note = e.note
            KroppsvardDayRow.load(e.boughtDay, date: &boughtDate, partial: &boughtPartial)
            hasWarranty = !e.warrantyTo.isEmpty
            if hasWarranty { KroppsvardDayRow.load(e.warrantyTo, date: &warrantyDate, partial: &warrantyPartial) }
            going = e.toDay.isEmpty
            if !going { KroppsvardDayRow.load(e.toDay, date: &toDate, partial: &toPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            boughtDate = Day.date(Day.today) ?? Date(); warrantyDate = boughtDate; toDate = boughtDate
        }
    }

    private func save() {
        var x = fresh ?? existing ?? HearingAid(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.name = horselTrim(name); x.side = side; x.boughtDay = boughtText; x.warrantyTo = warrantyText; x.toDay = toText; x.note = horselTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.hearingAids)
        dismiss()
    }
}

// MARK: - Ny skötsel (one care line on an aid)

struct HearingCareForm: View {
    let aidID: String
    /// nil = a new line; else the place in `care`.
    var index: Int? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var kind = "batteri"
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var note = ""

    private var aid: HearingAid? { store.data.hearingAids.first { $0.id == aidID && !$0.isRemoved } }
    private var isNew: Bool { index == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : horselTrim(partialDay) }
    private var canSave: Bool { aid != nil && KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(HearingCareKind.all, id: \.key) { k in HorselChip(word: k.word, on: kind == k.key, id: "horsel-careform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("horsel-careform-kind")
                } header: { Text("Vad gjordes") }
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "horsel-careform-day", m: horselModule)
                    LabeledContent("Anteckning") {
                        TextField("", text: $note, prompt: Text("valfritt")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("horsel-careform-note").macTypingRow("")
                    }
                }
                if !isNew {
                    Section {
                        Button("Ta bort raden", role: .destructive) { removeThis() }.accessibilityIdentifier("horsel-careform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Ny skötsel" : "Ändra skötsel")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-careform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("horsel-careform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(horselModule.ink(scheme))
        .macSheetFrame(minWidth: 500, minHeight: 440)
        .accessibilityIdentifier("horsel-careform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let i = index, let c = aid?.care.indices.contains(i) == true ? aid?.care[i] : nil {
            kind = c.kind; note = c.note
            KroppsvardDayRow.load(c.day, date: &dayDate, partial: &partialDay)
        } else {
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        guard var a = aid else { return }
        let c = HearingCare(day: dayText, kind: kind, note: horselTrim(note))
        if let i = index, a.care.indices.contains(i) { a.care[i] = c } else { a.care.append(c) }
        store.put(a, in: \.hearingAids)
        dismiss()
    }

    private func removeThis() {
        guard var a = aid, let i = index, a.care.indices.contains(i) else { return }
        a.care.remove(at: i)
        store.put(a, in: \.hearingAids)
        dismiss()
    }
}

// MARK: - Nytt öronbesvär

struct EarProblemForm: View {
    var existing: EarProblem? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var kind = "tinnitus"
    @State private var side = "bada"
    @State private var strengthOn = false
    @State private var strength = 3
    @State private var tried = ""
    @State private var helped = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : horselTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                HorselPersonRow(who: $who, id: "horsel-earform-person").disabled(!isNew)
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(EarProblemKind.all, id: \.key) { k in HorselChip(word: k.word, on: kind == k.key, id: "horsel-earform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("horsel-earform-kind")
                } header: { Text("Vad det gäller") }
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "horsel-earform-day", m: horselModule)
                    HorselSideChips(side: $side, prefix: "horsel-earform")
                    Toggle("Skriv hur starkt det var", isOn: $strengthOn.animation()).accessibilityIdentifier("horsel-earform-strength-on")
                    if strengthOn {
                        Stepper(value: $strength, in: 0...10) { Text(verbatim: "\(strength) av 10").monospacedDigit() }.accessibilityIdentifier("horsel-earform-strength")
                    }
                } footer: { Text("0 är ingenting alls och 10 är det värsta du kan tänka dig. Det är ditt eget mått.") }
                Section {
                    LabeledContent("Det jag provat") {
                        TextField("", text: $tried, prompt: Text("t.ex. Ljud på natten")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("horsel-earform-tried").macTypingRow("")
                    }
                    if !horselTrim(tried).isEmpty { HorselHelpedChips(helped: $helped, prefix: "horsel-earform") }
                } header: { Text("Vad har du provat?") }
                Section { RichNoteRow("Anteckning", text: $note, module: horselModule, minLines: 2, id: "horsel-earform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort anteckningen", role: .destructive) {
                            store.remove(e.id, in: \.earProblems, undoWord: "Anteckningen")
                            dismiss()
                        }.accessibilityIdentifier("horsel-earform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt öronbesvär" : "Ändra öronbesvär")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-earform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("horsel-earform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(horselModule.ink(scheme))
        .macSheetFrame(minWidth: 540, minHeight: 640)
        .accessibilityIdentifier("horsel-earform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = e.kind; side = e.side; tried = e.tried; helped = e.helped; note = e.note
            strengthOn = e.strength >= 0
            if e.strength >= 0 { strength = e.strength }
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? EarProblem(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.kind = kind; x.side = side; x.strength = strengthOn ? strength : -1
        x.tried = horselTrim(tried); x.helped = x.tried.isEmpty ? "" : helped; x.note = horselTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.earProblems)
        dismiss()
    }
}

// MARK: - Hög ljudnivå

struct NoiseForm: View {
    var existing: NoiseNote? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var what = ""
    @State private var hoursOn = false
    @State private var hours = 1.0
    @State private var protected = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : horselTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                HorselPersonRow(who: $who, id: "horsel-noiseform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "horsel-noiseform-day", m: horselModule)
                    LabeledContent("Vad") {
                        TextField("", text: $what, prompt: Text("t.ex. Konsert")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("horsel-noiseform-what").macTypingRow("")
                    }
                    Toggle("Skriv hur länge", isOn: $hoursOn.animation()).accessibilityIdentifier("horsel-noiseform-hours-on")
                    if hoursOn {
                        Stepper(value: $hours, in: 0.5...24, step: 0.5) { Text(verbatim: Sv.text(hours, decimals: hours == hours.rounded() ? 0 : 1) + " tim").monospacedDigit() }
                            .accessibilityIdentifier("horsel-noiseform-hours")
                    }
                } header: { Text("Vad hände") }
                Section {
                    ChipFlow(spacing: 6) {
                        HorselChip(word: "Inte sagt", on: protected.isEmpty, id: "horsel-noiseform-prot-none") { protected = "" }
                        HorselChip(word: "Med hörselskydd", on: protected == "ja", id: "horsel-noiseform-prot-ja") { protected = "ja" }
                        HorselChip(word: "Utan hörselskydd", on: protected == "nej", id: "horsel-noiseform-prot-nej") { protected = "nej" }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("horsel-noiseform-prot")
                } header: { Text("Hörselskydd") }
                Section { RichNoteRow("Anteckning", text: $note, module: horselModule, minLines: 2, id: "horsel-noiseform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort anteckningen", role: .destructive) {
                            store.remove(e.id, in: \.noiseNotes, undoWord: "Anteckningen")
                            dismiss()
                        }.accessibilityIdentifier("horsel-noiseform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Hög ljudnivå" : "Ändra anteckning")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-noiseform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("horsel-noiseform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(horselModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("horsel-noiseform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; what = e.what; protected = e.protected; note = e.note
            hoursOn = e.hours > 0
            if e.hours > 0 { hours = e.hours }
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? NoiseNote(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.what = horselTrim(what); x.hours = hoursOn ? hours : 0; x.protected = protected; x.note = horselTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.noiseNotes)
        dismiss()
    }
}

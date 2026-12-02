import SwiftUI
import HealthCore

// The sheets of Ögon (1.5, lane "sida"): an eye test, a pair of glasses (with care lines), a care line, an eye problem, a screen day.
// Each is a grouped Form with Avbryt / Spara (Escape = Avbryt on the Mac), days as 2026-12-01 with Apple's calendar, Swedish words.
// Data only through `Store`. Tone: nothing is coloured by how a test turned out; choices are plain chips in the part's colour.

private let ogonModule = Modules.module("ogon")
private func ogonTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

/// A round-cornered choice: part colour full when chosen, outlined when not. Never red or amber.
struct OgonChip: View {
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
                .foregroundStyle(on ? Color.white : ogonModule.ink(scheme))
                .background(on ? ogonModule.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(ogonModule.ink(scheme), lineWidth: on ? 0 : 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

private struct OgonPersonRow: View {
    @Binding var who: String
    let id: String
    @EnvironmentObject private var store: Store
    var body: some View {
        if store.data.livePeople.count > 1 {
            Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier(id)
        }
    }
}

private struct OgonSideChips: View {
    @Binding var side: String
    let prefix: String
    private static let all = [("vanster", "Vänster öga"), ("hoger", "Höger öga"), ("bada", "Båda ögonen")]
    var body: some View {
        ChipFlow(spacing: 6) {
            ForEach(Self.all, id: \.0) { s in OgonChip(word: s.1, on: side == s.0, id: "\(prefix)-side-\(s.0)") { side = s.0 } }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("\(prefix)-side")
    }
}

private struct OgonHelpedChips: View {
    @Binding var helped: String
    let prefix: String
    var body: some View {
        ChipFlow(spacing: 6) {
            ForEach(SleepHelped.all, id: \.key) { h in
                OgonChip(word: h.word, on: helped == h.key, id: "\(prefix)-helped-\(h.key.isEmpty ? "none" : h.key)") { helped = h.key }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("\(prefix)-helped")
    }
}

/// One number with a stepper and an "ej mätt" switch. `missing` is the stored "not measured" value; `start` is what the stepper begins at when switched on.
private struct OgonNumberRow: View {
    let label: String
    @Binding var value: Double
    let missing: Double
    let start: Double
    let range: ClosedRange<Double>
    let step: Double
    let decimals: Int
    var signed = false
    var unit = ""
    let id: String
    private var off: Bool { value == missing }
    private var shown: String {
        var s = Sv.text(abs(value), decimals: decimals)
        if signed { s = value > 0 ? "+" + s : (value < 0 ? "−" + s : s) } else if value < 0 { s = "−" + s }
        return unit.isEmpty ? s : s + " " + unit
    }
    var body: some View {
        HStack(spacing: 6) {
            Text(label).lineLimit(1).fixedSize().layoutPriority(2)
            Spacer(minLength: 0)
            if !off {
                Text(verbatim: shown).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                Stepper("", value: Binding(get: { value }, set: { value = ($0 / step).rounded() * step }), in: range, step: step)
                    .labelsHidden().fixedSize().accessibilityIdentifier(id)
            }
            Text("ej mätt").font(.subheadline).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            Toggle("ej mätt", isOn: Binding(get: { off }, set: { value = $0 ? missing : start }))
                .labelsHidden().fixedSize().accessibilityIdentifier("\(id)-missing")
        }
    }
}

/// Axis in whole degrees (0–180) with an "ingen" switch; -1 = none.
private struct OgonAxisRow: View {
    @Binding var value: Int
    let id: String
    var body: some View {
        HStack(spacing: 6) {
            Text("Axel").lineLimit(1).frame(minWidth: 0, alignment: .leading)
            Spacer(minLength: 0)
            if value >= 0 {
                Text(verbatim: "\(value)°").monospacedDigit().lineLimit(1).fixedSize()
                Stepper("", value: $value, in: 0...180, step: 5).labelsHidden().fixedSize().accessibilityIdentifier(id)
            }
            Text("ingen").font(.subheadline).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            Toggle("ingen", isOn: Binding(get: { value < 0 }, set: { value = $0 ? -1 : 90 }))
                .labelsHidden().fixedSize().accessibilityIdentifier("\(id)-missing")
        }
    }
}

// MARK: - Nytt synprov / Ändra synprov

struct EyeTestForm: View {
    var existing: EyeTest? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var place = ""
    @State private var sphereL = EyeTest.missing
    @State private var sphereR = EyeTest.missing
    @State private var cylL = EyeTest.missing
    @State private var cylR = EyeTest.missing
    @State private var axisL = -1
    @State private var axisR = -1
    @State private var addition = EyeTest.missing
    @State private var visusL = -1.0
    @State private var visusR = -1.0
    @State private var corrected = true
    @State private var pressureL = -1.0
    @State private var pressureR = -1.0
    @State private var hasNext = false
    @State private var nextDate = Date()
    @State private var nextPartial = ""
    @State private var paperID = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : ogonTrim(partialDay) }
    private var nextText: String { hasNext ? (nextPartial.isEmpty ? Day.text(nextDate) : ogonTrim(nextPartial)) : "" }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) && KroppsvardDayRow.isOK(partial: nextPartial) }
    private var paperBinding: Binding<[String]> { Binding(get: { paperID.isEmpty ? [] : [paperID] }, set: { paperID = $0.last ?? "" }) }

    var body: some View {
        NavigationStack {
            Form {
                OgonPersonRow(who: $who, id: "ogon-testform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "ogon-testform-day", m: ogonModule)
                    LabeledContent("Var") {
                        TextField("", text: $place, prompt: Text("t.ex. Optikern")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("ogon-testform-place").macTypingRow("")
                    }
                } footer: { Text("Skriv av siffrorna från receptet eller synprovet, så som de står på pappret. Styrka anges i dioptrier.") }
                eyeSection("Vänster öga", sphere: $sphereL, cyl: $cylL, axis: $axisL, prefix: "ogon-testform-left")
                eyeSection("Höger öga", sphere: $sphereR, cyl: $cylR, axis: $axisR, prefix: "ogon-testform-right")
                Section {
                    OgonNumberRow(label: "Läsdel", value: $addition, missing: EyeTest.missing, start: 1.0, range: 0...4, step: 0.25, decimals: 2, signed: true, id: "ogon-testform-addition")
                } header: { Text("Läsdel (addition)") } footer: { Text("Lämna som ej mätt om receptet inte har någon läsdel.") }
                Section {
                    OgonNumberRow(label: "Vänster", value: $visusL, missing: -1, start: 1.0, range: 0.05...2.0, step: 0.05, decimals: 2, id: "ogon-testform-visus-left")
                    OgonNumberRow(label: "Höger", value: $visusR, missing: -1, start: 1.0, range: 0.05...2.0, step: 0.05, decimals: 2, id: "ogon-testform-visus-right")
                    Toggle("Mätt med glasögon eller linser på", isOn: $corrected).accessibilityIdentifier("ogon-testform-corrected")
                } header: { Text("Synskärpa (visus)") } footer: { Text("Decimaltal så som optikern skrev det, till exempel 1,0 eller 0,8.") }
                Section {
                    OgonNumberRow(label: "Vänster", value: $pressureL, missing: -1, start: 15, range: 5...60, step: 1, decimals: 0, unit: "mmHg", id: "ogon-testform-pressure-left")
                    OgonNumberRow(label: "Höger", value: $pressureR, missing: -1, start: 15, range: 5...60, step: 1, decimals: 0, unit: "mmHg", id: "ogon-testform-pressure-right")
                } header: { Text("Ögontryck") }
                Section {
                    Toggle("Optikern nämnde en dag för nästa prov", isOn: $hasNext.animation()).accessibilityIdentifier("ogon-testform-hasnext")
                    if hasNext { KroppsvardDayRow(label: "Nästa prov", date: $nextDate, partial: $nextPartial, fieldID: "ogon-testform-next", m: ogonModule) }
                }
                AllergiPapers(paperIDs: paperBinding, personID: who, idPrefix: "ogon-testform", header: "Papper med receptet")
                Section { RichNoteRow("Anteckning", text: $note, module: ogonModule, minLines: 2, id: "ogon-testform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort provet", role: .destructive) {
                            store.remove(e.id, in: \.eyeTests, undoWord: "Synprovet")
                            dismiss()
                        }.accessibilityIdentifier("ogon-testform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt synprov" : "Ändra synprov")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-testform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("ogon-testform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(ogonModule.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 720)
        .accessibilityIdentifier("ogon-testform")
    }

    @ViewBuilder private func eyeSection(_ title: String, sphere: Binding<Double>, cyl: Binding<Double>, axis: Binding<Int>, prefix: String) -> some View {
        Section {
            OgonNumberRow(label: "Sfär", value: sphere, missing: EyeTest.missing, start: 0, range: -20...20, step: 0.25, decimals: 2, signed: true, id: "\(prefix)-sphere")
            OgonNumberRow(label: "Cylinder", value: cyl, missing: EyeTest.missing, start: -0.5, range: -8...8, step: 0.25, decimals: 2, signed: true, id: "\(prefix)-cyl")
            OgonAxisRow(value: axis, id: "\(prefix)-axis")
        } header: { Text(title) }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; place = e.place; paperID = e.paperID; note = e.note
            sphereL = e.sphereLeft; sphereR = e.sphereRight; cylL = e.cylLeft; cylR = e.cylRight; axisL = e.axisLeft; axisR = e.axisRight
            addition = e.addition; visusL = e.visusLeft; visusR = e.visusRight; corrected = e.corrected
            pressureL = e.pressureLeft >= 0 ? Double(e.pressureLeft) : -1; pressureR = e.pressureRight >= 0 ? Double(e.pressureRight) : -1
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
            hasNext = !e.nextCheckDay.isEmpty
            if hasNext { KroppsvardDayRow.load(e.nextCheckDay, date: &nextDate, partial: &nextPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date(); nextDate = dayDate
        }
    }

    private func save() {
        var x = existing ?? EyeTest(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.place = ogonTrim(place)
        x.sphereLeft = sphereL; x.sphereRight = sphereR; x.cylLeft = cylL; x.cylRight = cylR; x.axisLeft = axisL; x.axisRight = axisR
        x.addition = addition; x.visusLeft = visusL; x.visusRight = visusR; x.corrected = corrected
        x.pressureLeft = pressureL < 0 ? -1 : Int(pressureL); x.pressureRight = pressureR < 0 ? -1 : Int(pressureR)
        x.nextCheckDay = nextText; x.paperID = paperID; x.note = ogonTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.eyeTests)
        dismiss()
    }
}

// MARK: - Nya glasögon

struct GlassesForm: View {
    var existing: Glasses? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var name = ""
    @State private var kind = "avstand"
    @State private var lensType = ""
    @State private var shop = ""
    @State private var boughtDate = Date()
    @State private var boughtPartial = ""
    @State private var hasReplace = false
    @State private var replaceDate = Date()
    @State private var replacePartial = ""
    @State private var going = true
    @State private var toDate = Date()
    @State private var toPartial = ""
    @State private var note = ""
    @State private var careSheet = false

    private var isNew: Bool { existing == nil }
    private var boughtText: String { boughtPartial.isEmpty ? Day.text(boughtDate) : ogonTrim(boughtPartial) }
    private var replaceText: String { hasReplace ? (replacePartial.isEmpty ? Day.text(replaceDate) : ogonTrim(replacePartial)) : "" }
    private var toText: String { going ? "" : (toPartial.isEmpty ? Day.text(toDate) : ogonTrim(toPartial)) }
    private var canSave: Bool { [boughtPartial, replacePartial, toPartial].allSatisfy { KroppsvardDayRow.isOK(partial: $0) } }
    /// Always read fresh: care lines are saved by their own sheet, so this form never holds a stale copy.
    private var fresh: Glasses? { existing.flatMap { e in store.data.glasses.first { $0.id == e.id && !$0.isRemoved } } }

    var body: some View {
        NavigationStack {
            Form {
                OgonPersonRow(who: $who, id: "ogon-glassesform-person").disabled(!isNew)
                Section {
                    LabeledContent("Namn") {
                        TextField("", text: $name, prompt: Text("t.ex. Vardagsglasögon")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("ogon-glassesform-name").macTypingRow("")
                    }
                    ChipFlow(spacing: 6) {
                        ForEach(GlassesKind.all, id: \.key) { k in OgonChip(word: k.word, on: kind == k.key, id: "ogon-glassesform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("ogon-glassesform-kind")
                    LabeledContent("Glastyp") {
                        TextField("", text: $lensType, prompt: Text("t.ex. Reflexfri")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("ogon-glassesform-lens").macTypingRow("")
                    }
                } header: { Text("Vilka glasögon eller linser") }
                Section {
                    KroppsvardDayRow(label: "Köpta", date: $boughtDate, partial: $boughtPartial, fieldID: "ogon-glassesform-bought", m: ogonModule)
                    LabeledContent("Hos") {
                        TextField("", text: $shop, prompt: Text("t.ex. Optikern")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("ogon-glassesform-shop").macTypingRow("")
                    }
                    Toggle("Titta på dem igen en viss dag", isOn: $hasReplace.animation()).accessibilityIdentifier("ogon-glassesform-hasreplace")
                    if hasReplace { KroppsvardDayRow(label: "Titta igen", date: $replaceDate, partial: $replacePartial, fieldID: "ogon-glassesform-replace", m: ogonModule) }
                    Toggle("Används fortfarande", isOn: $going.animation()).accessibilityIdentifier("ogon-glassesform-going")
                    if !going { KroppsvardDayRow(label: "Ur bruk", date: $toDate, partial: $toPartial, fieldID: "ogon-glassesform-to", m: ogonModule) }
                }
                if let g = fresh {
                    Section {
                        ForEach(Array(g.care.enumerated()), id: \.offset) { _, c in Text(verbatim: EyeRules.careLine(c)).font(.subheadline) }
                        Button { careSheet = true } label: { Label("Ny skötsel", systemImage: "plus") }.accessibilityIdentifier("ogon-glassesform-addcare")
                    } header: { Text("Skötsel") }
                } else if isNew {
                    Section { EmptyView() } footer: { Text("Nya linser, linsvätska, reparationer och justeringar skrivs in på sidan när glasögonen är sparade.") }
                }
                Section { RichNoteRow("Anteckning", text: $note, module: ogonModule, minLines: 2, id: "ogon-glassesform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort glasögonen", role: .destructive) {
                            store.remove(e.id, in: \.glasses, undoWord: "Glasögonen")
                            dismiss()
                        }.accessibilityIdentifier("ogon-glassesform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nya glasögon" : "Ändra glasögon")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-glassesform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("ogon-glassesform-save") }
            }
            .onAppear(perform: load)
            .sheet(isPresented: $careSheet) { if let e = existing { GlassesCareForm(glassesID: e.id) } }
        }
        .tint(ogonModule.ink(scheme))
        .macSheetFrame(minWidth: 540, minHeight: 700)
        .accessibilityIdentifier("ogon-glassesform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; name = e.name; kind = e.kind; lensType = e.lensType; shop = e.shop; note = e.note
            KroppsvardDayRow.load(e.boughtDay, date: &boughtDate, partial: &boughtPartial)
            hasReplace = !e.replaceBy.isEmpty
            if hasReplace { KroppsvardDayRow.load(e.replaceBy, date: &replaceDate, partial: &replacePartial) }
            going = e.toDay.isEmpty
            if !going { KroppsvardDayRow.load(e.toDay, date: &toDate, partial: &toPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            boughtDate = Day.date(Day.today) ?? Date(); replaceDate = boughtDate; toDate = boughtDate
        }
    }

    private func save() {
        var x = fresh ?? existing ?? Glasses(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.name = ogonTrim(name); x.kind = kind; x.lensType = ogonTrim(lensType); x.shop = ogonTrim(shop)
        x.boughtDay = boughtText; x.replaceBy = replaceText; x.toDay = toText; x.note = ogonTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.glasses)
        dismiss()
    }
}

// MARK: - Ny skötsel (one care line on a pair of glasses)

struct GlassesCareForm: View {
    let glassesID: String
    /// nil = a new line; else the place in `care`.
    var index: Int? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var kind = "linsbyte"
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var note = ""

    private var pair: Glasses? { store.data.glasses.first { $0.id == glassesID && !$0.isRemoved } }
    private var isNew: Bool { index == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : ogonTrim(partialDay) }
    private var canSave: Bool { pair != nil && KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(GlassesCareKind.all, id: \.key) { k in OgonChip(word: k.word, on: kind == k.key, id: "ogon-careform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("ogon-careform-kind")
                } header: { Text("Vad gjordes") }
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "ogon-careform-day", m: ogonModule)
                    LabeledContent("Anteckning") {
                        TextField("", text: $note, prompt: Text("valfritt")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("ogon-careform-note").macTypingRow("")
                    }
                }
                if !isNew {
                    Section {
                        Button("Ta bort raden", role: .destructive) { removeThis() }.accessibilityIdentifier("ogon-careform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Ny skötsel" : "Ändra skötsel")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-careform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("ogon-careform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(ogonModule.ink(scheme))
        .macSheetFrame(minWidth: 500, minHeight: 440)
        .accessibilityIdentifier("ogon-careform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let i = index, let c = pair?.care.indices.contains(i) == true ? pair?.care[i] : nil {
            kind = c.kind; note = c.note
            KroppsvardDayRow.load(c.day, date: &dayDate, partial: &partialDay)
        } else {
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        guard var g = pair else { return }
        let c = GlassesCare(day: dayText, kind: kind, note: ogonTrim(note))
        if let i = index, g.care.indices.contains(i) { g.care[i] = c } else { g.care.append(c) }
        store.put(g, in: \.glasses)
        dismiss()
    }

    private func removeThis() {
        guard var g = pair, let i = index, g.care.indices.contains(i) else { return }
        g.care.remove(at: i)
        store.put(g, in: \.glasses)
        dismiss()
    }
}

// MARK: - Nytt ögonbesvär

struct EyeProblemForm: View {
    var existing: EyeProblem? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var kind = "torra"
    @State private var side = "bada"
    @State private var strengthOn = false
    @State private var strength = 3
    @State private var tried = ""
    @State private var helped = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : ogonTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                OgonPersonRow(who: $who, id: "ogon-problemform-person").disabled(!isNew)
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(EyeProblemKind.all, id: \.key) { k in OgonChip(word: k.word, on: kind == k.key, id: "ogon-problemform-kind-\(k.key)") { kind = k.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("ogon-problemform-kind")
                } header: { Text("Vad det gäller") }
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "ogon-problemform-day", m: ogonModule)
                    OgonSideChips(side: $side, prefix: "ogon-problemform")
                    Toggle("Skriv hur starkt det var", isOn: $strengthOn.animation()).accessibilityIdentifier("ogon-problemform-strength-on")
                    if strengthOn {
                        Stepper(value: $strength, in: 0...10) { Text(verbatim: "\(strength) av 10").monospacedDigit() }.accessibilityIdentifier("ogon-problemform-strength")
                    }
                } footer: { Text("0 är ingenting alls och 10 är det värsta du kan tänka dig. Det är ditt eget mått.") }
                Section {
                    LabeledContent("Det jag provat") {
                        TextField("", text: $tried, prompt: Text("t.ex. Ögondroppar")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("ogon-problemform-tried").macTypingRow("")
                    }
                    if !ogonTrim(tried).isEmpty { OgonHelpedChips(helped: $helped, prefix: "ogon-problemform") }
                } header: { Text("Vad har du provat?") }
                Section { RichNoteRow("Anteckning", text: $note, module: ogonModule, minLines: 2, id: "ogon-problemform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort anteckningen", role: .destructive) {
                            store.remove(e.id, in: \.eyeProblems, undoWord: "Anteckningen")
                            dismiss()
                        }.accessibilityIdentifier("ogon-problemform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt ögonbesvär" : "Ändra ögonbesvär")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-problemform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("ogon-problemform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(ogonModule.ink(scheme))
        .macSheetFrame(minWidth: 540, minHeight: 640)
        .accessibilityIdentifier("ogon-problemform")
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
        var x = existing ?? EyeProblem(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.kind = kind; x.side = side; x.strength = strengthOn ? strength : -1
        x.tried = ogonTrim(tried); x.helped = x.tried.isEmpty ? "" : helped; x.note = ogonTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.eyeProblems)
        dismiss()
    }
}

// MARK: - Skärmdag

struct ScreenForm: View {
    var existing: ScreenNote? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var hoursOn = false
    @State private var hours = 6.0
    @State private var rests = ""
    @State private var tiredOn = false
    @State private var tired = 3
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : ogonTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                OgonPersonRow(who: $who, id: "ogon-screenform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "ogon-screenform-day", m: ogonModule)
                    Toggle("Skriv hur länge", isOn: $hoursOn.animation()).accessibilityIdentifier("ogon-screenform-hours-on")
                    if hoursOn {
                        Stepper(value: $hours, in: 0.5...20, step: 0.5) { Text(verbatim: Sv.text(hours, decimals: hours == hours.rounded() ? 0 : 1) + " tim vid skärm").monospacedDigit() }
                            .accessibilityIdentifier("ogon-screenform-hours")
                    }
                } header: { Text("Skärmdagen") }
                Section {
                    ChipFlow(spacing: 6) {
                        OgonChip(word: "Inte sagt", on: rests.isEmpty, id: "ogon-screenform-rests-none") { rests = "" }
                        OgonChip(word: "Med pauser", on: rests == "ja", id: "ogon-screenform-rests-ja") { rests = "ja" }
                        OgonChip(word: "Utan pauser", on: rests == "nej", id: "ogon-screenform-rests-nej") { rests = "nej" }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("ogon-screenform-rests")
                } header: { Text("Pauser") } footer: { Text(EyeRules.restTip) }
                Section {
                    Toggle("Skriv hur trötta ögonen var", isOn: $tiredOn.animation()).accessibilityIdentifier("ogon-screenform-tired-on")
                    if tiredOn {
                        Stepper(value: $tired, in: 0...10) { Text(verbatim: "\(tired) av 10").monospacedDigit() }.accessibilityIdentifier("ogon-screenform-tired")
                    }
                } footer: { Text("0 är inte trötta alls och 10 är det värsta du kan tänka dig. Det är ditt eget mått.") }
                Section { RichNoteRow("Anteckning", text: $note, module: ogonModule, minLines: 2, id: "ogon-screenform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort anteckningen", role: .destructive) {
                            store.remove(e.id, in: \.screenNotes, undoWord: "Anteckningen")
                            dismiss()
                        }.accessibilityIdentifier("ogon-screenform-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Skärmdag" : "Ändra skärmdag")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-screenform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("ogon-screenform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(ogonModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 600)
        .accessibilityIdentifier("ogon-screenform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; rests = e.rests; note = e.note
            hoursOn = e.hours > 0
            if e.hours > 0 { hours = e.hours }
            tiredOn = e.tired >= 0
            if e.tired >= 0 { tired = e.tired }
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? ScreenNote(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.hours = hoursOn ? hours : 0; x.rests = rests; x.tired = tiredOn ? tired : -1; x.note = ogonTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.screenNotes)
        dismiss()
    }
}

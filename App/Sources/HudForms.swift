import SwiftUI
import HealthCore

// The sheets of Hud (1.1, lane "sida"): a mark, a flare-up, a sunburn, a sunscreen and the skin type. Each one is a grouped
// Form with Avbryt / Spara (Escape = Avbryt on the Mac), a day shown as 2026-12-01 with Apple's calendar, a body map to pick
// places, and Swedish words. Data only through `Store`.

private let hudModule = Modules.module("hud")

/// A round-cornered choice: part colour full when chosen, outlined when not. Symbol + word.
struct HudChip: View {
    let word: String
    var symbol: String? = nil
    let on: Bool
    let id: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            Group { if let symbol { Label(word, systemImage: symbol) } else { Text(word) } }
                .font(.subheadline).lineLimit(1).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 7)
                .foregroundStyle(on ? Color.white : hudModule.ink(scheme))
                .background(on ? hudModule.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(hudModule.ink(scheme), lineWidth: on ? 0 : 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// A person picker for a new record when two people exist.
private struct HudPersonRow: View {
    @Binding var who: String
    var includeShared = false
    let id: String
    @EnvironmentObject private var store: Store
    var body: some View {
        if store.data.livePeople.count > 1 {
            Picker("Person", selection: $who) {
                if includeShared { Text("Vi båda").tag("") }
                ForEach(store.data.livePeople) { Text($0.name).tag($0.id) }
            }.accessibilityIdentifier(id)
        }
    }
}

private func hudTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

// MARK: - Nytt märke / Ändra märke

struct SkinMarkForm: View {
    var existing: SkinMark? = nil
    var personID: String? = nil
    var zone: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var name = ""
    @State private var zoneKey: String?
    @State private var view = "framsida"
    @State private var spot = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : hudTrim(partialDay) }
    private var canSave: Bool { zoneKey != nil && KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                HudPersonRow(who: $who, id: "hud-markform-person").disabled(!isNew)
                Section {
                    LabeledContent("Namn") {
                        TextField("", text: $name, prompt: Text("t.ex. Fläcken på ryggen")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("hud-markform-name").macTypingRow("")
                    }
                    KroppsvardDayRow(label: "Första dagen", date: $dayDate, partial: $partialDay, fieldID: "hud-markform-day", m: hudModule)
                }
                Section {
                    HudZonePicker(one: $zoneKey, view: $view, fieldID: "hud-markform-map")
                    LabeledContent("Hitta det igen") {
                        TextField("", text: $spot, prompt: Text("t.ex. två cm under skulderbladet")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("hud-markform-spot").macTypingRow("")
                    }
                } header: { Text("Var sitter det") } footer: {
                    Text("Tryck på kroppen där märket sitter. Några ord om stället hjälper dig att hitta det igen.")
                }
                Section {
                    RichNoteRow("Anteckning", text: $note, module: hudModule, minLines: 2, id: "hud-markform-note")
                }
                if let e = existing {
                    Section {
                        Button("Ta bort märket", role: .destructive) {
                            store.remove(e.id, in: \.skinMarks, undoWord: "Märket")
                            dismiss()
                        }.accessibilityIdentifier("hud-markform-remove")
                    } footer: { Text("Fotona av märket finns kvar i appen tills du tar bort dem.") }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt märke" : "Ändra märke")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-markform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("hud-markform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(hudModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 600)
        .accessibilityIdentifier("hud-markform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; name = e.name; zoneKey = e.zone.isEmpty ? nil : e.zone; view = e.view; spot = e.spot; note = e.note
            KroppsvardDayRow.load(e.firstDay, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            if let zone, BodyZone.of(zone) != nil { zoneKey = zone }
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? SkinMark(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.name = hudTrim(name).isEmpty ? (zoneKey.map { "Märke, " + BodyZone.word($0).lowercased() } ?? "Märke") : hudTrim(name)
        x.zone = zoneKey ?? x.zone; x.view = view; x.spot = hudTrim(spot); x.firstDay = dayText; x.note = hudTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.skinMarks)
        dismiss()
    }
}

// MARK: - Nytt besvär / Ändra besvär

struct SkinFlareForm: View {
    var existing: SkinFlare? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var kind = "eksem"
    @State private var startDate = Date()
    @State private var startPartial = ""
    @State private var going = true
    @State private var endDate = Date()
    @State private var endPartial = ""
    @State private var zones: Set<String> = []
    @State private var scoreOn = false
    @State private var score = 5
    @State private var medicineIDs: Set<String> = []
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var used = ""
    @State private var helped = ""
    @State private var triggers: Set<String> = []
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var startText: String { startPartial.isEmpty ? Day.text(startDate) : hudTrim(startPartial) }
    private var endText: String { going ? "" : (endPartial.isEmpty ? Day.text(endDate) : hudTrim(endPartial)) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: startPartial) && KroppsvardDayRow.isOK(partial: endPartial) }
    private var medicines: [Medicine] { store.data.of(store.data.medicines, who).sorted { $0.name < $1.name } }
    private var orderedZones: [String] { BodyZone.all.map(\.key).filter { zones.contains($0) } + zones.filter { BodyZone.of($0) == nil }.sorted() }

    var body: some View {
        NavigationStack {
            Form {
                HudPersonRow(who: $who, id: "hud-flareform-person").disabled(!isNew)
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(SkinTrouble.all) { w in HudChip(word: w.word, symbol: w.symbol, on: kind == w.key, id: "hud-flareform-kind-\(w.key)") { kind = w.key } }
                    }
                    .accessibilityElement(children: .contain).accessibilityIdentifier("hud-flareform-kind")
                } header: { Text("Vad är det") }
                Section {
                    KroppsvardDayRow(label: "Började", date: $startDate, partial: $startPartial, fieldID: "hud-flareform-start", m: hudModule)
                    Toggle("Pågår fortfarande", isOn: $going.animation()).accessibilityIdentifier("hud-flareform-going")
                    if !going { KroppsvardDayRow(label: "Slutade", date: $endDate, partial: $endPartial, fieldID: "hud-flareform-end", m: hudModule) }
                    Toggle("Skriv in hur illa, 0–10", isOn: $scoreOn.animation()).accessibilityIdentifier("hud-flareform-score-on")
                    if scoreOn { KroppsvardPainRow(label: "Hur illa", value: $score, fieldID: "hud-flareform-score") }
                } footer: { Text("0–10 så som du själv upplever det: 0 är inget alls, 10 är värst.") }
                Section {
                    HudZonePicker(many: $zones, fieldID: "hud-flareform-map")
                } header: { Text("Var på kroppen") } footer: { Text("Tryck på kroppen; tryck igen för att ta bort ett ställe.") }
                Section {
                    if medicines.isEmpty {
                        Text("Inga läkemedel inskrivna än. Skriv det du använde här under.").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        SearchPickButton(title: "Läkemedel", items: PickLists.medicines(medicines), chosen: medicineIDs, several: true, tint: hudModule.ink(scheme), words: .swedish,
                                         key: "hud-flareform-med", isOpen: $listOpen) { medicineIDs.toggle($0) }
                    }
                    LabeledContent("Annat du använde") {
                        TextField("", text: $used, prompt: Text("t.ex. Mjukgörande kräm")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("hud-flareform-used").macTypingRow("")
                    }
                    ChipFlow(spacing: 6) {
                        ForEach(Helped.all) { h in HudChip(word: h.word, symbol: h.symbol, on: helped == h.key, id: "hud-flareform-helped-\(h.key)") { helped = helped == h.key ? "" : h.key } }
                    }
                } header: { Text("Det du använde") } footer: { Text("Tryck på ett val igen för att ta bort det.") }
                Section {
                    ChipFlow(spacing: 6) {
                        ForEach(SkinTrigger.all) { t in HudChip(word: t.word, symbol: t.symbol, on: triggers.contains(t.key), id: "hud-flareform-trigger-\(t.key)") {
                            if triggers.contains(t.key) { triggers.remove(t.key) } else { triggers.insert(t.key) }
                        } }
                    }
                } header: { Text("Det du tror kan ha spelat in") } footer: {
                    Text("Det är din egen gissning. Appen räknar bara hur ofta du har kryssat i något; den säger aldrig att något orsakade besvären.")
                }
                Section { RichNoteRow("Anteckning", text: $note, module: hudModule, minLines: 2, id: "hud-flareform-note") }
                if let e = existing {
                    Section {
                        let photos = HudRules.photos(flare: e.id, store.data)
                        if !photos.isEmpty {
                            ScrollView(.horizontal) {
                                HStack(spacing: 8) {
                                    ForEach(photos) { p in
                                        VStack(spacing: 2) {
                                            HudPhotoView(photo: p, showDay: false).frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 8))
                                            Text(verbatim: Day.shown(p.day)).font(.caption2).foregroundStyle(.secondary)
                                        }
                                        .contextMenu { Button("Ta bort fotot", role: .destructive) { HudPhotos.remove(p, store: store) } }
                                    }
                                }
                            }
                        }
                        HudPhotoButton(word: "Ta foto", person: e.meta.personID, flareID: e.id, ghost: HudRules.photos(flare: e.id, store.data).last, id: "hud-flareform-photo")
                    } header: { Text("Foton") }
                    Section {
                        Button("Ta bort besväret", role: .destructive) {
                            store.remove(e.id, in: \.skinFlares, undoWord: "Besväret")
                            dismiss()
                        }.accessibilityIdentifier("hud-flareform-remove")
                    }
                } else {
                    Section { Text("Foton läggs till när besväret är sparat.").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt besvär" : "Ändra besvär")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("hud-flareform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("hud-flareform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(hudModule.ink(scheme))
        .macSheetFrame(minWidth: 540, minHeight: 680)
        .accessibilityIdentifier("hud-flareform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = e.kind; zones = Set(e.zones); medicineIDs = Set(e.medicineIDs); used = e.used; helped = e.helped
            triggers = Set(e.triggers); note = e.note
            if let s = e.score { scoreOn = true; score = min(10, max(0, s)) }
            KroppsvardDayRow.load(e.day, date: &startDate, partial: &startPartial)
            going = e.endDay.isEmpty
            if !e.endDay.isEmpty { KroppsvardDayRow.load(e.endDay, date: &endDate, partial: &endPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            startDate = Day.date(Day.today) ?? Date(); endDate = startDate
        }
    }

    private func save() {
        var x = existing ?? SkinFlare(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = kind; x.day = startText; x.endDay = endText; x.zones = orderedZones; x.score = scoreOn ? score : nil
        // Only medicines of this person that still exist; the order of the list, never the order of ticking.
        x.medicineIDs = medicines.map(\.id).filter { medicineIDs.contains($0) } + medicineIDs.filter { id in !medicines.contains { $0.id == id } }.sorted()
        x.used = hudTrim(used); x.helped = helped
        x.triggers = SkinTrigger.all.map(\.key).filter { triggers.contains($0) } + triggers.filter { t in !SkinTrigger.all.contains { $0.key == t } }.sorted()
        x.note = hudTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.skinFlares)
        dismiss()
    }
}

// MARK: - Ny solbränna / Ändra solbränna

struct SunburnForm: View {
    var existing: Sunburn? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var level = "rodnad"
    @State private var zones: Set<String> = []
    @State private var place = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : hudTrim(partialDay) }
    private var orderedZones: [String] { BodyZone.all.map(\.key).filter { zones.contains($0) } + zones.filter { BodyZone.of($0) == nil }.sorted() }

    var body: some View {
        NavigationStack {
            Form {
                HudPersonRow(who: $who, id: "hud-burnform-person").disabled(!isNew)
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "hud-burnform-day", m: hudModule)
                    Picker("Hur såg det ut", selection: $level) {
                        ForEach(BurnLevel.all) { Label($0.word, systemImage: $0.symbol).tag($0.key) }
                    }.accessibilityIdentifier("hud-burnform-level")
                    LabeledContent("Var var du") {
                        TextField("", text: $place, prompt: Text("t.ex. Exempelstranden")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("hud-burnform-place").macTypingRow("")
                    }
                }
                Section {
                    HudZonePicker(many: $zones, fieldID: "hud-burnform-map")
                } header: { Text("Var på kroppen") } footer: { Text("Tryck på kroppen; tryck igen för att ta bort ett ställe.") }
                Section { RichNoteRow("Anteckning", text: $note, module: hudModule, minLines: 2, id: "hud-burnform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort solbrännan", role: .destructive) {
                            store.remove(e.id, in: \.sunburns, undoWord: "Solbrännan")
                            dismiss()
                        }.accessibilityIdentifier("hud-burnform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny solbränna" : "Ändra solbränna")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-burnform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!KroppsvardDayRow.isOK(partial: partialDay)).accessibilityIdentifier("hud-burnform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(hudModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 620)
        .accessibilityIdentifier("hud-burnform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; level = e.level; zones = Set(e.zones); place = e.place; note = e.note
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? Sunburn(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.day = dayText; x.level = level; x.zones = orderedZones; x.place = hudTrim(place); x.note = hudTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.sunburns)
        dismiss()
    }
}

// MARK: - Nytt solskydd / Ändra solskydd

struct SunscreenForm: View {
    var existing: Sunscreen? = nil
    var personID: String? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var loaded = false
    @State private var who = ""
    @State private var brand = ""
    @State private var spf = ""
    @State private var opened = true
    @State private var openedDate = Date()
    @State private var openedPartial = ""
    @State private var months = HudFacts.shared.monthsAfterOpeningDefault
    @State private var finished = false
    @State private var finishedDate = Date()
    @State private var finishedPartial = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var spfOK: Bool { hudTrim(spf).isEmpty || Int(hudTrim(spf)) != nil }
    private var canSave: Bool { spfOK && KroppsvardDayRow.isOK(partial: openedPartial) && KroppsvardDayRow.isOK(partial: finishedPartial) }

    var body: some View {
        NavigationStack {
            Form {
                if store.data.livePeople.count > 1 {
                    HudPersonRow(who: $who, includeShared: true, id: "hud-sunform-person")
                }
                Section {
                    LabeledContent("Märke") {
                        TextField("", text: $brand, prompt: Text("t.ex. Exempelsol Sport")).multilineTextAlignment(.leading)
                            .accessibilityIdentifier("hud-sunform-brand").macTypingRow("")
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        TypingRow("SPF") {
                            TextField("", text: $spf, prompt: Text("t.ex. 30")).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("hud-sunform-spf")
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #endif
                        }
                        if !spfOK { Text("Skriv bara siffror, t.ex. 30.").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                Section {
                    Toggle("Har öppnats", isOn: $opened.animation()).accessibilityIdentifier("hud-sunform-opened-on")
                    if opened { KroppsvardDayRow(label: "Öppnades", date: $openedDate, partial: $openedPartial, fieldID: "hud-sunform-opened", m: hudModule) }
                    Stepper(value: $months, in: 1...60) {
                        Text(verbatim: "Håller efter öppnad: \(months) månader").monospacedDigit()
                    }.accessibilityIdentifier("hud-sunform-months")
                } header: { Text("Öppnad burk") } footer: {
                    Text("Burkmärket på tuben (t.ex. 12M) säger hur många månader den håller efter öppnad. Standard är \(HudFacts.shared.monthsAfterOpeningDefault).")
                }
                Section {
                    Toggle("Slut eller bortkastad", isOn: $finished.animation()).accessibilityIdentifier("hud-sunform-finished-on")
                    if finished { KroppsvardDayRow(label: "Dag", date: $finishedDate, partial: $finishedPartial, fieldID: "hud-sunform-finished", m: hudModule) }
                }
                Section { RichNoteRow("Anteckning", text: $note, module: hudModule, minLines: 2, id: "hud-sunform-note") }
                if let e = existing {
                    Section {
                        Button("Ta bort solskyddet", role: .destructive) {
                            store.remove(e.id, in: \.sunscreens, undoWord: "Solskyddet")
                            dismiss()
                        }.accessibilityIdentifier("hud-sunform-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Nytt solskydd" : "Ändra solskydd")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-sunform-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave).accessibilityIdentifier("hud-sunform-save") }
            }
            .onAppear(perform: load)
        }
        .tint(hudModule.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("hud-sunform")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; brand = e.brand; spf = e.spf.map(String.init) ?? ""; months = max(1, e.monthsAfterOpening); note = e.note
            opened = !e.openedDay.isEmpty
            if opened { KroppsvardDayRow.load(e.openedDay, date: &openedDate, partial: &openedPartial) }
            finished = !e.finishedDay.isEmpty
            if finished { KroppsvardDayRow.load(e.finishedDay, date: &finishedDate, partial: &finishedPartial) }
        } else {
            // A sunscreen is usually shared by both of us; one person's own tube is picked in the list.
            who = (personID?.isEmpty == false ? personID : nil) ?? ""
            openedDate = Day.date(Day.today) ?? Date(); finishedDate = openedDate
        }
    }

    private func save() {
        var x = existing ?? Sunscreen(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.brand = hudTrim(brand); x.spf = Int(hudTrim(spf)); x.monthsAfterOpening = months; x.note = hudTrim(note)
        x.openedDay = opened ? (openedPartial.isEmpty ? Day.text(openedDate) : hudTrim(openedPartial)) : ""
        x.finishedDay = finished ? (finishedPartial.isEmpty ? Day.text(finishedDate) : hudTrim(finishedPartial)) : ""
        if isNew { x.meta.personID = who }
        store.put(x, in: \.sunscreens)
        dismiss()
    }
}

// MARK: - Hudtyp

/// The skin type of one person, set once: six rows with the Swedish Radiation Safety Authority's own lines.
struct SkinTypeSheet: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var type = ""
    @State private var loaded = false
    private let facts = HudFacts.shared

    private static let roman = ["1": "I", "2": "II", "3": "III", "4": "IV", "5": "V", "6": "VI"]
    private var person: Person? { store.data.person(personID) }
    private var source: HudFacts.Source? { facts.sources.first { $0.name.hasPrefix("SSM") } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(facts.skinTypes, id: \.type) { t in
                        Button { type = type == t.type ? "" : t.type } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: type == t.type ? "checkmark.circle.fill" : "circle").foregroundStyle(hudModule.ink(scheme)).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: "Hudtyp " + (Self.roman[t.type] ?? t.type)).font(.subheadline.weight(.semibold))
                                    Text(verbatim: t.word).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(type == t.type ? .isSelected : [])
                        .accessibilityIdentifier("hud-skintype-\(t.type)")
                    }
                } header: {
                    Text(verbatim: person.map { "Hudtyp för \(store.name(of: $0.id))" } ?? "Hudtyp")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Du väljer själv den rad som liknar dig mest. Tryck på den valda raden igen för att ta bort valet.")
                        if let s = source { Text(verbatim: "Källa: \(s.name), hämtad \(s.checked)") }
                    }
                }
            }
            .groupedFormLook().navigationTitle("Hudtyp")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-skintype-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().accessibilityIdentifier("hud-skintype-save") }
            }
            .onAppear { if !loaded { loaded = true; type = person?.skinType ?? "" } }
        }
        .tint(hudModule.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: 520)
        .accessibilityIdentifier("hud-skintype")
    }

    private func save() {
        guard var p = person else { dismiss(); return }
        p.skinType = type
        store.put(p, in: \.people)
        dismiss()
    }
}

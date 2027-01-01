import SwiftUI
import HealthCore

// The sheets of Kroppsvård (0.7, "kroppform" lane): a treatment and a pain figure here; the exercise, the reminder and the
// next-day card are in KroppsvardFormExercise.swift. The page opens them with `.sheet { … }`. Data only through `Store`.
// Built the Apple way: a grouped Form, labels on the left, a calendar for a day, pickers over typing.

// MARK: - Ny behandling / Ändra behandling

struct KroppsvardTreatmentForm: View {
    var existing: TimelineEntry? = nil
    var personID: String? = nil
    var presetZones: [String] = []

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kroppsvard")

    @State private var loaded = false
    @State private var who = ""
    @State private var kind = "kiropraktor"
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var status = "klar"
    @State private var contact = ""
    @State private var title = ""
    @State private var zones: Set<String> = []
    @State private var text = ""
    @State private var beforeOn = false
    @State private var before = 5
    @State private var afterOn = false
    @State private var after = 3
    @State private var nextDay = ""
    @State private var cost = ""

    private var isNew: Bool { existing == nil }
    private var kindInfo: VisitKind { VisitKind.of(kind) }
    private var orderedZones: [String] { BodyZone.all.map(\.key).filter { zones.contains($0) } + zones.filter { BodyZone.of($0) == nil }.sorted() }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : kfTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) && TandvardKronor.ok(cost) }
    /// "Kiropraktor, ländrygg" — what an empty title becomes.
    private var defaultTitle: String {
        guard let z = orderedZones.first else { return kindInfo.word }
        return kindInfo.word + ", " + BodyZone.word(z).lowercased()
    }
    private var contacts: [String] {
        var seen = Set<String>(), out: [String] = []
        for t in KroppsvardRules.treatments(store.data, person: who) { let c = kfTrim(t.contact); if !c.isEmpty, seen.insert(c).inserted { out.append(c) } }
        return out
    }
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    private var statusWords: [(String, String)] { [("klar", "Klar"), ("bokad", "Bokad"), ("planerad", "Planerad")] }
    private var futureButDone: Bool { status == "klar" && dayText > Day.today && Day.isExact(dayText) }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("kroppsvard-form-person")
                }
                Section {
                    Picker("Typ", selection: $kind) {
                        ForEach(KroppsvardRules.treatmentKinds, id: \.self) { k in Label(VisitKind.of(k).word, systemImage: VisitKind.of(k).symbol).tag(k) }
                    }.accessibilityIdentifier("kroppsvard-form-kind")
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "kroppsvard-form-day")
                    Picker("Status", selection: $status) {
                        ForEach(statusWords, id: \.0) { Text($0.1).tag($0.0) }
                    }.accessibilityIdentifier("kroppsvard-form-status")
                    if futureButDone { Text("Dagen ligger framåt i tiden, men statusen är Klar.").font(.footnote).foregroundStyle(.secondary) }
                    LabeledContent("Vem behandlade") {
                        HStack(spacing: 6) {
                            TextField("", text: $contact).multilineTextAlignment(.leading).accessibilityIdentifier("kroppsvard-form-contact").macTypingRow("")
                            if !contacts.isEmpty {
                                Button { listOpen = true } label: { Image(systemName: "person.crop.circle.badge.clock") }
                                    .buttonStyle(.borderless).fixedSize().accessibilityLabel("Välj en tidigare behandlare").accessibilityIdentifier("kroppsvard-form-earlier")
                                    .searchPick(isPresented: $listOpen, items: PickLists.names(contacts), chosen: [contact], tint: m.ink(scheme), words: .swedish, key: "kroppsvard-form-earlier") { contact = $0 }
                            }
                        }
                    }
                    LabeledContent("Rubrik") {
                        TextField("", text: $title, prompt: Text(verbatim: defaultTitle)).multilineTextAlignment(.leading).accessibilityIdentifier("kroppsvard-form-title").macTypingRow("")
                    }
                }
                Section {
                    KroppsvardZonePicker(personID: who, zones: $zones, fieldID: "kroppsvard-form-zones")
                } header: { Text("Ställen") } footer: { Text("Tryck på kroppen där behandlingen gavs; tryck igen för att ta bort ett ställe.") }
                Section {
                    RichNoteRow("Vad gjordes", text: $text, module: m, minLines: 2, id: "kroppsvard-form-text")
                }
                Section {
                    KroppsvardOptionalPainRow(label: "Före behandlingen", on: $beforeOn, value: $before, fieldID: "kroppsvard-form-before")
                    KroppsvardOptionalPainRow(label: "Efter behandlingen", on: $afterOn, value: $after, fieldID: "kroppsvard-form-after")
                } header: { Text("Smärta, 0–10 som du själv känner det") }
                Section {
                    Picker("Dagen efter", selection: $nextDay) {
                        Text("Inte sagt").tag("")
                        ForEach(NextDay.all) { Label($0.word, systemImage: $0.symbol).tag($0.key) }
                    }.accessibilityIdentifier("kroppsvard-form-nextday")
                    VStack(alignment: .leading, spacing: 2) {
                        TypingRow("Kostnad (kr)") { TextField("", text: $cost).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("kroppsvard-form-cost")
                            #if os(iOS)
                            .keyboardType(.decimalPad)
                            #endif
                        }
                        if !TandvardKronor.ok(cost) { Text("Skriv ett belopp, t.ex. 650 eller 650,50.").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                if let e = existing {
                    Section {
                        Button("Ta bort behandlingen", role: .destructive) {
                            store.remove(e.id, in: \.timeline, undoWord: "Behandlingen")
                            dismiss()
                        }.accessibilityIdentifier("kroppsvard-form-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny behandling" : "Ändra behandling")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("kroppsvard-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("kroppsvard-form-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("kroppsvard-form")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; kind = KroppsvardRules.treatmentKinds.contains(e.kind) ? e.kind : "kiropraktor"
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
            status = ["klar", "bokad", "planerad"].contains(e.status) ? e.status : "klar"
            contact = e.contact; title = e.title; zones = Set(e.bodyZones); text = e.text
            if let b = e.painBefore { beforeOn = true; before = b }
            if let a = e.painAfter { afterOn = true; after = a }
            nextDay = e.nextDay
            cost = e.cost.map { Sv.text($0) } ?? ""
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            dayDate = Day.date(Day.today) ?? Date()
            zones = Set(presetZones)
        }
    }

    private func save() {
        var x = existing ?? TimelineEntry(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = kind; x.day = dayText; x.status = status
        x.contact = kfTrim(contact); x.text = kfTrim(text)
        x.title = kfTrim(title).isEmpty ? defaultTitle : kfTrim(title)
        x.bodyZones = orderedZones
        x.painBefore = beforeOn ? before : nil; x.painAfter = afterOn ? after : nil
        x.nextDay = nextDay
        x.cost = TandvardKronor.value(cost)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.timeline)
        dismiss()
    }
}

// MARK: - Smärta / Ändra smärta

struct KroppsvardPainSheet: View {
    var personID: String? = nil
    var zone: String? = nil
    var existing: PainNote? = nil

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kroppsvard")

    @State private var loaded = false
    @State private var who = ""
    @State private var zoneKey = "landrygg"
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var pain = 5
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("kroppsvard-pain-person")
                }
                Section {
                    // A place a newer version wrote must not be dropped silently on save.
                    SearchPickButton(title: "Ställe", items: PickLists.keeping(zoneKey, PickLists.zones), chosen: [zoneKey], tint: m.ink(scheme), words: .swedish,
                                     key: "kroppsvard-pain-zone", isOpen: $listOpen) { zoneKey = $0 }
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "kroppsvard-pain-day")
                    KroppsvardPainRow(label: "Hur ont, 0–10", value: $pain, fieldID: "kroppsvard-pain-value")
                    RichNoteRow("Anteckning", text: $note, module: m, minLines: 2, id: "kroppsvard-pain-note")
                } footer: { Text("Så som du själv känner det: 0 är ingen smärta, 10 är den värsta du kan tänka dig.") }
                if let e = existing {
                    Section {
                        Button("Ta bort", role: .destructive) {
                            store.remove(e.id, in: \.painNotes, undoWord: "Smärtan")
                            dismiss()
                        }.accessibilityIdentifier("kroppsvard-pain-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Smärta" : "Ändra smärta")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("kroppsvard-pain-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("kroppsvard-pain-save") }
            }
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: 420)
        .accessibilityIdentifier("kroppsvard-pain")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; zoneKey = e.zone; pain = min(10, max(0, e.pain)); note = e.note
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            if let zone, BodyZone.of(zone) != nil { zoneKey = zone }
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? PainNote(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.zone = zoneKey; x.day = partialDay.isEmpty ? Day.text(dayDate) : kfTrim(partialDay); x.pain = pain; x.note = kfTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.painNotes)
        dismiss()
    }
}

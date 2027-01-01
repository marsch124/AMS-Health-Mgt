import SwiftUI
import UserNotifications
import UniformTypeIdentifiers
import HealthCore
#if os(iOS)
import PhotosUI
#endif

// The exercise form, the reminder sheet and the next-day card of Kroppsvård (0.7, "kroppform" lane).

// MARK: - Ny övning / Ändra övning

struct KroppsvardExerciseForm: View {
    var existing: Exercise? = nil
    var personID: String? = nil
    var presetZones: [String] = []

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kroppsvard")

    @State private var loaded = false
    @State private var who = ""
    @State private var name = ""
    @State private var howTo = ""
    @State private var amount = ""
    @State private var perDay = 1
    @State private var zones: Set<String> = []
    @State private var visitID = ""
    @State private var givenBy = ""
    @State private var startDate = Date()
    @State private var startPartial = ""
    @State private var going = true
    @State private var endDate = Date()
    @State private var endPartial = ""
    @State private var paperIDs: [String] = []
    @State private var picking = false
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var problem = ""
    #if os(iOS)
    @State private var photos: [PhotosPickerItem] = []
    #endif

    private var isNew: Bool { existing == nil }
    private var visits: [TimelineEntry] { KroppsvardRules.treatments(store.data, person: who) }
    private var canSave: Bool {
        !kfTrim(name).isEmpty && KroppsvardDayRow.isOK(partial: startPartial) && (going || KroppsvardDayRow.isOK(partial: endPartial))
    }
    private var orderedZones: [String] { BodyZone.all.map(\.key).filter { zones.contains($0) } + zones.filter { BodyZone.of($0) == nil }.sorted() }

    var body: some View {
        NavigationStack {
            Form {
                if isNew && store.data.livePeople.count > 1 {
                    Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("kroppsvard-ex-form-person")
                }
                Section {
                    TypingRow("Namn") { TextField("", text: $name).multilineTextAlignment(.leading).accessibilityIdentifier("kroppsvard-ex-form-name") }
                    RichNoteRow("Så gör du", text: $howTo, module: m, minLines: 3, id: "kroppsvard-ex-form-howto")
                    TypingRow("Mängd") { TextField("", text: $amount, prompt: Text(verbatim: "3 × 12")).multilineTextAlignment(.leading).accessibilityIdentifier("kroppsvard-ex-form-amount") }
                    LabeledContent("Gånger om dagen") {
                        Stepper(value: $perDay, in: 1...6) { Text(verbatim: String(perDay)).monospacedDigit() }.accessibilityIdentifier("kroppsvard-ex-form-perday")
                    }
                } footer: { Text("Skriv det som visades för dig. Appen hittar inte på några övningar.") }
                Section {
                    KroppsvardZonePicker(personID: who, zones: $zones, fieldID: "kroppsvard-ex-form-zones")
                } header: { Text("Ställen") }
                Section {
                    SearchPickButton(title: "Gavs vid", items: PickLists.keeping(visitID, [PickLists.none("Inget besök")] + PickLists.visits(visits), word: "Besöket finns inte längre"), chosen: [visitID],
                                     tint: m.ink(scheme), words: .swedish, key: "kroppsvard-ex-form-visit", isOpen: $listOpen) { visitID = $0 }
                    TypingRow("Gavs av") { TextField("", text: $givenBy).multilineTextAlignment(.leading).accessibilityIdentifier("kroppsvard-ex-form-givenby") }
                    KroppsvardDayRow(label: "Startade", date: $startDate, partial: $startPartial, fieldID: "kroppsvard-ex-form-start")
                    Toggle("Pågår", isOn: $going.animation()).accessibilityIdentifier("kroppsvard-ex-form-going")
                    if !going { KroppsvardDayRow(label: "Slutade", date: $endDate, partial: $endPartial, fieldID: "kroppsvard-ex-form-end") }
                }
                Section {
                    if !paperIDs.isEmpty {
                        ForEach(paperIDs, id: \.self) { id in
                            HStack(spacing: 10) {
                                KroppsvardThumb(paperID: id)
                                Text(store.data.paper(id)?.title.isEmpty == false ? store.data.paper(id)!.title : "Bild").lineLimit(1)
                                Spacer()
                                Button("Ta bort", role: .destructive) { paperIDs.removeAll { $0 == id } }
                                    .buttonStyle(.borderless).accessibilityIdentifier("kroppsvard-ex-form-picture-remove-\(id)")
                            }
                        }
                    }
                    Button { picking = true } label: { Label("Lägg till bild eller fil", systemImage: "photo.badge.plus") }
                        .accessibilityIdentifier("kroppsvard-ex-form-picture-add")
                    #if os(iOS)
                    PhotosPicker(selection: $photos, maxSelectionCount: 4, matching: .images) { Label("Välj ur Bilder", systemImage: "photo.on.rectangle") }
                        .accessibilityIdentifier("kroppsvard-ex-form-picture-photos")
                    #endif
                    if !problem.isEmpty { Text(problem).font(.footnote).foregroundStyle(.secondary) }
                } header: { Text("Bilder") } footer: { Text("Ett foto av bladet du fick, eller en ritning. Bilderna läses inte av någon utan stannar i Dokument.") }
                if let e = existing {
                    Section {
                        Button("Ta bort övningen", role: .destructive) {
                            store.remove(e.id, in: \.exercises, undoWord: "Övningen")
                            Task { await KroppsvardNotifier.reschedule(store) }
                            dismiss()
                        }.accessibilityIdentifier("kroppsvard-ex-form-remove")
                    }
                }
            }
            .groupedFormLook().navigationTitle(isNew ? "Ny övning" : "Ändra övning")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("kroppsvard-ex-form-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("kroppsvard-ex-form-save") }
            }
            .onAppear(perform: load)
            .onChange(of: who) { _, _ in if isNew, !visits.contains(where: { $0.id == visitID }) { visitID = "" } }
            // Who gave it is the visit's contact, unless the person already wrote someone.
            .onChange(of: visitID) { _, id in
                if loaded, kfTrim(givenBy).isEmpty, let v = visits.first(where: { $0.id == id }) { givenBy = v.contact }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.image, .pdf], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                for url in urls {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    var bytes: Data?
                    var err: NSError?
                    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
                    if let bytes { attach(bytes, name: url.deletingPathExtension().lastPathComponent, ext: url.pathExtension) } else { problem = "Filen gick inte att öppna." }
                }
            }
            #if os(iOS)
            .onChange(of: photos) { _, items in
                Task {
                    for (i, item) in items.enumerated() {
                        if let bytes = try? await item.loadTransferable(type: Data.self) { attach(bytes, name: "Övningsbild \(i + 1)", ext: "jpg") }
                    }
                    photos = []
                }
            }
            #endif
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("kroppsvard-ex-form")
    }

    /// A picture becomes a `Paper` filed as it is (never sent to the reading service); its id goes into `paperIDs`.
    private func attach(_ bytes: Data, name: String, ext: String) {
        guard ImportPages.pageCount(bytes) > 0 else { problem = "Det här är inte en PDF eller en bild."; return }
        let sha = PapersFolder.sha256(bytes)
        if let have = store.data.papers.first(where: { !$0.isRemoved && $0.sha256 == sha }) {
            if !paperIDs.contains(have.id) { paperIDs.append(have.id) }
            problem = ""
            return
        }
        let e = ImportEngine.cleanExt(ext, bytes)
        let shown = name.isEmpty ? "Övningsbild" : name
        let owner = store.data.person(who)?.name ?? ""
        guard let file = store.papers.add(bytes, personName: owner, day: Day.today, title: shown, ext: e) else { problem = "Filen kunde inte sparas. Inget är ändrat."; return }
        let paper = Paper(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName), title: shown, kind: "annat", day: Day.today, file: file,
                          originalName: shown + "." + e, pages: ImportPages.pageCount(bytes), sha256: sha, status: .filed, module: "kroppsvard")
        store.put(paper, in: \.papers, action: "tillagd")
        paperIDs.append(paper.id)
        problem = ""
    }

    private func load() {
        guard !loaded else { return }
        if let e = existing {
            who = e.meta.personID; name = e.name; howTo = e.howTo; amount = e.amount; perDay = min(6, max(1, e.perDay)); zones = Set(e.zones)
            visitID = e.visitID; givenBy = e.givenBy; paperIDs = e.paperIDs
            KroppsvardDayRow.load(e.startDay, date: &startDate, partial: &startPartial)
            if e.startDay.isEmpty { startDate = Day.date(Day.today) ?? Date() }
            going = e.endDay.isEmpty
            if !going { KroppsvardDayRow.load(e.endDay, date: &endDate, partial: &endPartial) }
        } else {
            who = (personID?.isEmpty == false ? personID : nil) ?? store.personForNew
            startDate = Day.date(Day.today) ?? Date(); endDate = startDate
            zones = Set(presetZones)
        }
        loaded = true
    }

    private func save() {
        var x = existing ?? Exercise(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.name = kfTrim(name); x.howTo = kfTrim(howTo); x.amount = kfTrim(amount); x.perDay = perDay; x.zones = orderedZones
        x.visitID = visitID; x.givenBy = kfTrim(givenBy); x.paperIDs = paperIDs
        x.startDay = startPartial.isEmpty ? Day.text(startDate) : kfTrim(startPartial)
        x.endDay = going ? "" : (endPartial.isEmpty ? Day.text(endDate) : kfTrim(endPartial))
        if isNew { x.meta.personID = who }
        store.put(x, in: \.exercises)
        Task { await KroppsvardNotifier.reschedule(store) }
        dismiss()
    }
}

// MARK: - Påminnelse för övningar

struct KroppsvardReminderSheet: View {
    var personID: String

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kroppsvard")

    @State private var loaded = false
    @State private var on = false
    @State private var time = Date()
    @State private var status: UNAuthorizationStatus = .authorized
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Påminn mig varje dag", isOn: $on.animation()).accessibilityIdentifier("kroppsvard-reminder-on")
                    if on {
                        DatePicker("Klockan", selection: $time, displayedComponents: .hourAndMinute).accessibilityIdentifier("kroppsvard-reminder-time")
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("En påminnelse om dagen, bara när du har en övning i gång.")
                        Text("Låsskärmen visar bara ”Dags för din påminnelse” — aldrig vad övningen heter.")
                    }
                }
                if on && status == .notDetermined {
                    Section {
                        Text("Appen behöver din tillåtelse för att visa påminnelsen. Den säger inget om vad det gäller.").font(.footnote)
                        Button { Task { _ = await SummaryNotifier.askPermission(); status = await SummaryNotifier.status(); await AllNotices.reschedule(store) } } label: { Label("Tillåt påminnelser", systemImage: "bell") }
                            .accessibilityIdentifier("kroppsvard-reminder-allow")
                    }
                } else if on && status == .denied {
                    Section { Text("Påminnelser är avstängda för appen i enhetens inställningar.").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .groupedFormLook().navigationTitle("Påminnelse för övningar")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("kroppsvard-reminder-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().accessibilityIdentifier("kroppsvard-reminder-save") }
            }
            .onAppear(perform: load)
            .task { if !store.isTestRun { status = await SummaryNotifier.status() } }
            .onChange(of: phase) { _, now in if now == .active, !store.isTestRun { Task { status = await SummaryNotifier.status() } } }     // back from the device's Settings
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 460, minHeight: 320)
        .accessibilityIdentifier("kroppsvard-reminder")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let t = KroppsvardRules.time(store.data.person(personID)?.exerciseReminder ?? "") ?? (7, 30)
        on = KroppsvardRules.time(store.data.person(personID)?.exerciseReminder ?? "") != nil
        time = Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: Date()) ?? Date()
    }

    private func save() {
        guard var p = store.data.person(personID) else { dismiss(); return }
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        p.exerciseReminder = on ? String(format: "%02d:%02d", c.hour ?? 7, c.minute ?? 30) : ""
        store.put(p, in: \.people)
        Task { await KroppsvardNotifier.reschedule(store) }
        dismiss()
    }
}

// MARK: - Hur kändes dagen efter?

/// "Inte nu" hides a card until the app is closed — no stored field.
@MainActor private final class KroppsvardNextDayHidden: ObservableObject {
    static let shared = KroppsvardNextDayHidden()
    @Published var ids: Set<String> = []
}

struct KroppsvardNextDayCard: View {
    let visit: TimelineEntry
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var hidden = KroppsvardNextDayHidden.shared
    private let m = Modules.module("kroppsvard")

    private func buttons() -> some View {
        ForEach(NextDay.all) { n in
            Button { set(n.key) } label: {
                Label(n.word, systemImage: n.symbol).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(m.fill.opacity(0.14), in: RoundedRectangle(cornerRadius: Look.corner))
                    .overlay(RoundedRectangle(cornerRadius: Look.corner).stroke(m.ink(scheme), lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: Look.corner))
            }
            .buttonStyle(.plain).foregroundStyle(m.ink(scheme))
            .accessibilityIdentifier("kroppsvard-nextday-" + n.key)
        }
    }

    var body: some View {
        if !hidden.ids.contains(visit.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Hur kändes dagen efter?").font(.headline).accessibilityIdentifier("kroppsvard-nextday-" + visit.id)
                Text(verbatim: visit.day + " · " + visit.title).font(.subheadline).foregroundStyle(.secondary)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { buttons() }
                    VStack(spacing: 8) { buttons() }
                }
                Button("Inte nu") { hidden.ids.insert(visit.id) }.buttonStyle(.borderless).font(.footnote).foregroundStyle(m.ink(scheme))
                    .accessibilityIdentifier("kroppsvard-nextday-later-" + visit.id)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(m.fill.opacity(0.10), in: RoundedRectangle(cornerRadius: Look.corner))
        }
    }

    private func set(_ key: String) {
        var v = store.data.timeline.first { $0.id == visit.id && !$0.isRemoved } ?? visit
        v.nextDay = key
        store.put(v, in: \.timeline)
    }
}

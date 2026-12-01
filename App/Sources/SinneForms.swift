import SwiftUI
import HealthCore

// Sinne (0.8) sheets: the diary, a feeling, stress / calm lines, questionnaire totals, a therapy talk, "Inför samtalet" and
// "För vården". The app shows what was written — never advice, never a verdict, no numbers on feelings. Data only through `Store`.

private let sinneModule = "sinne"
private func sTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
private func nowHHMM() -> String {
    var c = KroppsvardFormDays.calendar; c.timeZone = KroppsvardFormDays.stockholm
    let p = c.dateComponents([.hour, .minute], from: Date())
    return String(format: "%02d:%02d", p.hour ?? 0, p.minute ?? 0)
}
private func validTime(_ t: String) -> Bool {
    let parts = sTrim(t).split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2, parts[0].count == 2, parts[1].count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return false }
    return (0..<24).contains(h) && (0..<60).contains(m)
}

/// Person row for a new record when two people exist.
private struct SinnePersonPicker: View {
    @EnvironmentObject private var store: Store
    @Binding var who: String
    let id: String
    var body: some View {
        if store.data.livePeople.count > 1 {
            Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier(id)
        }
    }
}

private struct SinneCancelSave: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let prefix: String, canSave: Bool, save: () -> Void
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { dismiss() } label: { Label("Avbryt", systemImage: "xmark") }.keyboardShortcut(.cancelAction).accessibilityIdentifier(prefix + "-cancel")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Label("Spara", systemImage: "checkmark") }.disabled(!canSave).accessibilityIdentifier(prefix + "-save")
            }
        }
    }
}
private extension View {
    func sinneToolbar(_ prefix: String, canSave: Bool, save: @escaping () -> Void) -> some View { modifier(SinneCancelSave(prefix: prefix, canSave: canSave, save: save)) }
}

// MARK: - Dagbok, känsla, stress, lugn

/// New / change one Mind line. `kind`: "dagbok", "stress", "lugn" or "kansla" (a feeling: change its word or add words, or remove it).
struct SinneNoteForm: View {
    var existing: MindNote? = nil
    var personID: String = ""
    var kind: String = "dagbok"

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module(sinneModule)

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var text = ""
    @State private var feeling = ""
    @State private var time = ""

    private var k: String { existing?.kind ?? kind }
    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : sTrim(partialDay) }
    private var canSave: Bool {
        guard KroppsvardDayRow.isOK(partial: partialDay) else { return false }
        switch k {
        case "kansla": return !feeling.isEmpty && validTime(time)
        default: return !sTrim(text).isEmpty
        }
    }
    private var title: String {
        switch k {
        case "stress": return isNew ? "Något som stressar" : "Ändra"
        case "lugn": return isNew ? "Något som lugnar" : "Ändra"
        case "kansla": return "Ändra känslan"
        default: return isNew ? "Ny rad i dagboken" : "Ändra i dagboken"
        }
    }

    /// Mac: the sheet as tall as its rows, so a short form leaves no empty white field under it.
    private var sheetHeight: CGFloat {
        let base: CGFloat
        switch k {
        case "kansla": base = 470
        case "dagbok": base = 300
        default: base = 200
        }
        return base + (existing != nil ? 50 : 0) + (isNew && store.data.livePeople.count > 1 ? 50 : 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew { SinnePersonPicker(who: $who, id: "sinne-note-person") }
                switch k {
                case "dagbok":
                    Section {
                        KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "sinne-note-day", m: Modules.module("sinne"))
                        SinneTextRow("Vad vill du skriva?", text: $text, lines: 4...12, id: "sinne-note-text")
                    }
                case "kansla":
                    Section {
                        Picker("Känsla", selection: $feeling) {
                            ForEach(Feeling.all) { f in Label(f.word, systemImage: f.symbol).tag(f.key) }
                            if !feeling.isEmpty, Feeling.of(feeling) == nil { Text(feeling).tag(feeling) }
                        }.pickerStyle(.inline).accessibilityIdentifier("sinne-note-feeling")
                    }
                    Section {
                        KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "sinne-note-day", m: Modules.module("sinne"))
                        TypingRow("Klockan") { TextField("", text: $time, prompt: Text("tt:mm")).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("sinne-note-time") }
                        if !validTime(time) { Text("Skriv klockan som tt:mm, t.ex. 08:10.").font(.footnote).foregroundStyle(.secondary) }
                        SinneTextRow("Några ord", text: $text, lines: 2...6, id: "sinne-note-text")
                    }
                default:
                    Section {
                        TypingRow(kind == "stress" ? "Vad stressar?" : "Vad lugnar?") { TextField("", text: $text).multilineTextAlignment(.leading).accessibilityIdentifier("sinne-note-text") }
                    }
                }
                if let e = existing {
                    Section {
                        Button(role: .destructive) {
                            store.remove(e.id, in: \.mindNotes, undoWord: "Raden")
                            dismiss()
                        } label: { Label("Ta bort", systemImage: "trash") }.accessibilityIdentifier("sinne-note-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .sinneToolbar("sinne-note", canSave: canSave, save: save)
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: sheetHeight)
        .accessibilityIdentifier("sinne-note")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; text = e.text; feeling = e.feeling; time = e.time
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? MindNote(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName), kind: kind)
        x.text = sTrim(text)
        if k != "stress" && k != "lugn" { x.day = dayText } else if isNew { x.day = Day.today }
        if k == "kansla" { x.feeling = feeling; x.time = sTrim(time) }
        else if k == "dagbok", isNew { x.time = nowHHMM() }
        if isNew { x.meta.personID = who }
        store.put(x, in: \.mindNotes)
        dismiss()
    }
}

// MARK: - Formulärsvar

/// New / change a questionnaire total (PHQ-9, GAD-7, MADRS-S or another name).
struct SinneFormScoreForm: View {
    var existing: FormScore? = nil
    var personID: String = ""

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module(sinneModule)
    private static let other = "__annat"

    @State private var loaded = false
    @State private var who = ""
    @State private var choice = KnownForm.all.first?.name ?? SinneFormScoreForm.other
    @State private var otherName = ""
    @State private var total = 0
    @State private var totalText = "0"
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var place = ""
    @State private var note = ""

    private var isNew: Bool { existing == nil }
    private var formName: String { choice == Self.other ? sTrim(otherName) : choice }
    private var known: KnownForm? { KnownForm.of(formName) }
    private var typedTotal: Int? { Int(sTrim(totalText)) }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : sTrim(partialDay) }
    private var canSave: Bool {
        guard !formName.isEmpty, KroppsvardDayRow.isOK(partial: partialDay), let t = typedTotal else { return false }
        return SinneRules.totalIsValid(form: formName, total: t)
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew { SinnePersonPicker(who: $who, id: "sinne-score-person") }
                Section {
                    Picker("Formulär", selection: $choice) {
                        ForEach(KnownForm.all) { Text($0.name).tag($0.name) }
                        Text("Annat").tag(Self.other)
                    }.accessibilityIdentifier("sinne-score-form")
                    if choice == Self.other {
                        TypingRow("Namn på formuläret") { TextField("", text: $otherName).multilineTextAlignment(.leading).accessibilityIdentifier("sinne-score-name") }
                    }
                    if let k = known {
                        Text(verbatim: "\(k.name): \(k.about)").font(.footnote).foregroundStyle(.secondary)
                    }
                    LabeledContent("Summa") {
                        HStack(spacing: 8) {
                            TextField("", text: $totalText).multilineTextAlignment(.trailing).frame(width: 56)
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #else
                                .textFieldStyle(.roundedBorder)
                                #endif
                                .accessibilityIdentifier("sinne-score-total")
                            Stepper("Summa", value: Binding(get: { typedTotal ?? 0 }, set: { totalText = String($0) }), in: 0...(known?.maxTotal ?? 999)).labelsHidden()
                            if let k = known { Text(verbatim: "av \(k.maxTotal)").foregroundStyle(.secondary).monospacedDigit().fixedSize() }
                        }
                    }
                    if let t = typedTotal, !SinneRules.totalIsValid(form: formName, total: t) {
                        Text(verbatim: known.map { "Summan ska vara mellan 0 och \($0.maxTotal)." } ?? "Summan kan inte vara under 0.").font(.footnote).foregroundStyle(.secondary)
                    } else if typedTotal == nil {
                        Text("Skriv en siffra.").font(.footnote).foregroundStyle(.secondary)
                    }
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "sinne-score-day", m: Modules.module("sinne"))
                    TypingRow("Var") { TextField("", text: $place).multilineTextAlignment(.leading).accessibilityIdentifier("sinne-score-place") }
                    SinneTextRow("Anteckning", text: $note, lines: 2...5, id: "sinne-score-note")
                } footer: { Text("Skriv summan som den står på pappret. Appen ställer inte frågorna och bedömer inte siffran.") }
                if let e = existing {
                    Section {
                        Button(role: .destructive) {
                            store.remove(e.id, in: \.formScores, undoWord: "Formulärsvaret")
                            dismiss()
                        } label: { Label("Ta bort", systemImage: "trash") }.accessibilityIdentifier("sinne-score-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt formulärsvar" : "Ändra formulärsvar")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .sinneToolbar("sinne-score", canSave: canSave, save: save)
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 500, minHeight: (isNew ? 470 : 520) + (isNew && store.data.livePeople.count > 1 ? 50 : 0))
        .accessibilityIdentifier("sinne-score")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID
            if let k = KnownForm.of(e.form) { choice = k.name } else { choice = Self.other; otherName = e.form }
            totalText = String(e.total); place = e.place; note = e.note
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        guard let t = typedTotal else { return }
        var x = existing ?? FormScore(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.form = formName; x.total = t; x.day = dayText; x.place = sTrim(place); x.note = sTrim(note)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.formScores)
        dismiss()
    }
}

// MARK: - Samtal

/// New / change a therapy talk (a Tidslinje row of kind "samtal").
struct SinneTalkForm: View {
    var existing: TimelineEntry? = nil
    var personID: String = ""

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module(sinneModule)

    @State private var loaded = false
    @State private var who = ""
    @State private var dayDate = Date()
    @State private var partialDay = ""
    @State private var status = "klar"
    @State private var contact = ""
    @State private var title = ""
    @State private var text = ""
    @State private var cost = ""

    private var isNew: Bool { existing == nil }
    private var dayText: String { partialDay.isEmpty ? Day.text(dayDate) : sTrim(partialDay) }
    private var canSave: Bool { KroppsvardDayRow.isOK(partial: partialDay) && TandvardKronor.ok(cost) }
    private var contacts: [String] {
        var seen = Set<String>(), out: [String] = []
        for t in SinneRules.sessions(store.data, person: who, today: Day.today).done + SinneRules.sessions(store.data, person: who, today: Day.today).coming {
            let c = sTrim(t.contact); if !c.isEmpty, seen.insert(c).inserted { out.append(c) }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew { SinnePersonPicker(who: $who, id: "sinne-talk-person") }
                Section {
                    KroppsvardDayRow(label: "Dag", date: $dayDate, partial: $partialDay, fieldID: "sinne-talk-day", m: Modules.module("sinne"))
                    Picker("Status", selection: $status) {
                        Text("Klar").tag("klar"); Text("Bokad").tag("bokad")
                    }.accessibilityIdentifier("sinne-talk-status")
                    LabeledContent("Med vem") {
                        HStack(spacing: 6) {
                            TextField("", text: $contact).multilineTextAlignment(.leading).accessibilityIdentifier("sinne-talk-contact").macTypingRow("")
                            if !contacts.isEmpty {
                                Menu { ForEach(contacts, id: \.self) { c in Button(c) { contact = c } } } label: { Image(systemName: "person.crop.circle.badge.clock") }
                                    .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Välj en tidigare kontakt")
                            }
                        }
                    }
                    TypingRow("Rubrik") { TextField("", text: $title, prompt: Text("Samtal")).multilineTextAlignment(.leading).accessibilityIdentifier("sinne-talk-title") }
                }
                Section {
                    SinneTextRow("Vad pratade vi om", text: $text, lines: 3...8, id: "sinne-talk-text")
                    VStack(alignment: .leading, spacing: 2) {
                        TypingRow("Kostnad (kr)") {
                            TextField("", text: $cost).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("sinne-talk-cost")
                                #if os(iOS)
                                .keyboardType(.decimalPad)
                                #endif
                        }
                        if !TandvardKronor.ok(cost) { Text("Skriv ett belopp, t.ex. 650 eller 650,50.").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                if let e = existing {
                    Section {
                        Button(role: .destructive) {
                            store.remove(e.id, in: \.timeline, undoWord: "Samtalet")
                            dismiss()
                        } label: { Label("Ta bort samtalet", systemImage: "trash") }.accessibilityIdentifier("sinne-talk-remove")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Nytt samtal" : "Ändra samtal")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .sinneToolbar("sinne-talk", canSave: canSave, save: save)
            .onAppear(perform: load)
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 500)
        .accessibilityIdentifier("sinne-talk")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            who = e.meta.personID; status = e.status == "bokad" ? "bokad" : "klar"
            KroppsvardDayRow.load(e.day, date: &dayDate, partial: &partialDay)
            contact = e.contact; title = e.title; text = e.text; cost = e.cost.map { Sv.text($0) } ?? ""
        } else {
            who = personID.isEmpty ? store.personForNew : personID
            dayDate = Day.date(Day.today) ?? Date()
        }
    }

    private func save() {
        var x = existing ?? TimelineEntry(meta: Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName))
        x.kind = "samtal"; x.day = dayText; x.status = status
        x.contact = sTrim(contact); x.text = sTrim(text)
        x.title = sTrim(title).isEmpty ? "Samtal" : sTrim(title)
        x.cost = TandvardKronor.value(cost)
        if isNew { x.meta.personID = who }
        store.put(x, in: \.timeline)
        dismiss()
    }
}

// MARK: - Inför samtalet

/// "Inför samtalet": since the last talk — feelings as words, diary lines — and the next booked talk. Read only, Klar.
struct SinnePrepView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module(sinneModule)

    var body: some View {
        let since = SinneRules.sinceLastTalk(store.data, person: personID, today: Day.today)
        let next = SinneRules.sessions(store.data, person: personID, today: Day.today).coming.first
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: store.name(of: personID)).font(.headline)
                        Text(verbatim: since.lastTalk == nil ? "Senaste 30 dagarna" : "Sedan förra samtalet \(since.fromDay)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let n = next {
                        Label { Text(verbatim: "Nästa samtal \(n.day)" + (n.contact.isEmpty ? "" : " · \(n.contact)")) } icon: { Image(systemName: "calendar") }
                            .font(.subheadline)
                    }
                }
                if since.feelings.isEmpty && since.diary.isEmpty {
                    Section { Text("Inget skrivet under den tiden.").foregroundStyle(.secondary) }
                }
                if !since.feelings.isEmpty {
                    Section {
                        ForEach(since.feelings) { n in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(verbatim: n.day + (n.time.isEmpty ? "" : " " + n.time)).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                                    Label(Feeling.word(n.feeling), systemImage: Feeling.of(n.feeling)?.symbol ?? "circle").font(.subheadline.weight(.semibold))
                                }
                                if !n.text.isEmpty { Text(verbatim: n.text).font(.subheadline) }
                            }.accessibilityElement(children: .combine)
                        }
                    } header: { sinneHeader("Känslor", "cloud.sun", m.ink(scheme)) }
                }
                if !since.diary.isEmpty {
                    Section {
                        ForEach(since.diary) { n in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: n.day).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                                Text(verbatim: n.text).font(.subheadline)
                            }.accessibilityElement(children: .combine)
                        }
                    } header: { sinneHeader("Dagbok", "book.closed", m.ink(scheme)) }
                }
            }
            .formStyle(.grouped).navigationTitle("Inför samtalet")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Label("Klar", systemImage: "checkmark") }
                        .buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("sinne-prep-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: 560)
        .accessibilityIdentifier("sinne-prep")
    }
}

// MARK: - För vården

/// "För vården": the questionnaire totals by form, number + date + place. No colours, no verdict words. Klar.
struct SinneForCareView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module(sinneModule)

    var body: some View {
        let groups = SinneRules.scores(store.data, person: personID)
        NavigationStack {
            Form {
                Section {
                    Text(verbatim: store.name(of: personID)).font(.headline)
                }
                if groups.isEmpty {
                    Section { Text("Inga formulärsvar inskrivna.").foregroundStyle(.secondary) }
                }
                ForEach(groups, id: \.form) { g in
                    Section {
                        ForEach(g.scores) { s in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                DayText(day: s.day)
                                Text(verbatim: SinneRules.totalText(s)).monospacedDigit().frame(minWidth: 64, alignment: .leading)
                                Text(verbatim: s.place).foregroundStyle(.secondary).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        sinneHeader(g.form + (KnownForm.of(g.form).map { " · " + $0.about } ?? ""), "list.clipboard", m.ink(scheme))
                    }
                }
                Section { } footer: { Text("Summorna står som på pappret. Appen bedömer dem inte.") }
            }
            .formStyle(.grouped).navigationTitle("För vården")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Label("Klar", systemImage: "checkmark") }
                        .buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("sinne-forcare-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: min(640, 190 + CGFloat(max(groups.count, 1)) * 62 + CGFloat(groups.reduce(0) { $0 + $1.scores.count }) * 40))
        .accessibilityIdentifier("sinne-forcare")
    }
}

/// A section heading in the read-only sheets: Sinne's colour and a symbol, like the card headings on the page.
private func sinneHeader(_ word: String, _ symbol: String, _ ink: Color) -> some View {
    Label { Text(verbatim: word) } icon: { Image(systemName: symbol) }
        .font(.subheadline.weight(.semibold)).foregroundStyle(ink).textCase(nil)
}

/// What a sheet of the Sinne page shows. One `sheet(item:)` for all of them.
enum SinnePageSheet: Identifiable {
    case note(existing: MindNote?, person: String, kind: String)
    case score(existing: FormScore?, person: String)
    case talk(existing: TimelineEntry?, person: String)
    case prep(person: String)
    case forCare(person: String)
    case visit(String)
    case editVisit(TimelineEntry)
    var id: String {
        switch self {
        case .note(let e, let p, let k): return "note-\(e?.id ?? "new")-\(p)-\(k)"
        case .score(let e, let p): return "score-\(e?.id ?? "new")-\(p)"
        case .talk(let e, let p): return "talk-\(e?.id ?? "new")-\(p)"
        case .prep(let p): return "prep-\(p)"
        case .forCare(let p): return "care-\(p)"
        case .visit(let i): return "visit-\(i)"
        case .editVisit(let e): return "edit-\(e.id)"
        }
    }
}


/// A many-line typed row. On the Mac it is the usual label + box; on the iPhone the label is the field's own prompt, because a
/// many-line field inside a label row collapses and clips its label there.
struct SinneTextRow: View {
    let label: String
    @Binding var text: String
    let lines: ClosedRange<Int>
    let id: String
    init(_ label: String, text: Binding<String>, lines: ClosedRange<Int>, id: String) { self.label = label; self._text = text; self.lines = lines; self.id = id }
    var body: some View {
        #if os(macOS)
        TypingRow(label) { TextField("", text: $text, axis: .vertical).lineLimit(lines).multilineTextAlignment(.leading).accessibilityIdentifier(id) }
        #else
        TextField(label, text: $text, axis: .vertical).lineLimit(lines).multilineTextAlignment(.leading).accessibilityIdentifier(id)
        #endif
    }
}

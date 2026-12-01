import SwiftUI
import HealthCore

/// Sinne (0.8): tiles, "Hur känns det?" (one tap on a word), the two add buttons, then cards — diary, talks, what
/// stresses / what calms, sleep and HRV, questionnaires for the care, who to call.
/// 🚨 Words, never numbers on feelings; no streaks; a day without a note leaves no gap; the app never advises or judges.
struct SinneScreen: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var hub = EnheterHub.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: SinnePageSheet?
    @State private var width: CGFloat = 700
    @State private var showAllDiary = false
    private let m = Modules.module("sinne")
    private let diaryAtFirst = 5

    private var filter: String { store.personFilter }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func who(_ id: String) -> String { store.showsBoth ? store.name(of: id) : "" }
    private func titled(_ t: String, _ p: Person) -> String { store.showsBoth ? t + " · " + store.name(of: p.id) : t }

    var body: some View {
        let today = Day.today
        let talks = SinneRules.sessions(store.data, person: filter, today: today)
        let diary = SinneRules.notes(store.data, person: filter, kind: "dagbok")
        let scores = store.data.of(store.data.formScores, filter)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(talks: talks.done.count, diary: diary.count, forms: scores.count)
                ForEach(shownPeople) { p in feelingCard(p, today: today) }
                MacColumns {
                    diaryCard(diary)
                    talksCard(talks)
                    if !macWide { stressCalmCards }
                    ForEach(shownPeople) { p in sleepCard(p, today: today) }
                    ForEach(shownPeople) { p in forCareCard(p) }
                } side: {
                    if macWide { stressCalmCards }
                    helpCard
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Sinne")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("sinne-screen")
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: SinnePageSheet) -> some View {
        let visitModule = Modules.module("tidslinje")
        switch s {
        case .note(let e, let p, let k): SinneNoteForm(existing: e, personID: p, kind: k)
        case .score(let e, let p): SinneFormScoreForm(existing: e, personID: p)
        case .talk(let e, let p): SinneTalkForm(existing: e, personID: p)
        case .prep(let p): SinnePrepView(personID: p)
        case .forCare(let p): SinneForCareView(personID: p)
        case .visit(let id):
            TidslinjeDetailView(entryID: id, module: visitModule) { e in
                sheet = nil
                Task { try? await Task.sleep(nanoseconds: 400_000_000); sheet = .editVisit(e) }
            }
        case .editVisit(let e): SinneTalkForm(existing: e, personID: e.meta.personID)
        }
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(talks: Int, diary: Int, forms: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(talks)", word: "samtal", id: "sinne-tile-talks")
            VaccinTile(value: "\(diary)", word: "i dagboken", id: "sinne-tile-diary")
            VaccinTile(value: "\(forms)", word: "formulärsvar", id: "sinne-tile-forms")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .note(existing: nil, person: store.personForNew, kind: "dagbok") } label: { topLabel("Skriv i dagboken", "square.and.pencil") }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("sinne-add-diary")
        let talk = Button { sheet = .talk(existing: nil, person: store.personForNew) } label: {
            topLabel("Nytt samtal", "bubble.left.and.bubble.right").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("sinne-add-talk")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; talk } }
            else { HStack(spacing: 8) { add; talk }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Hur känns det?

    private func feelingCard(_ p: Person, today: String) -> some View {
        let recent = SinneRules.feelings(store.data, person: p.id, today: today)
        return VaccinCard(module: m, symbol: "cloud.sun", title: titled("Hur känns det just nu?", p), titleID: "sinne-feeling-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(Feeling.all) { f in
                        Button { tap(f, person: p.id) } label: {
                            VStack(spacing: 4) {
                                Image(systemName: f.symbol).font(.title3).frame(height: 24)
                                Text(f.word).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(m.ink(scheme))
                            .background(m.ink(scheme).opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("sinne-feel-\(f.key)")
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                Text("Ett tryck sparar ordet med dagens datum och klockslag. Inget räknas, och en dag utan tryck syns inte.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.bottom, 6)
                if !recent.isEmpty {
                    Divider()
                    Text("Senaste känslorna").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.top, 6)
                    ForEach(recent.prefix(7)) { n in
                        CardLine {
                            Button { sheet = .note(existing: n, person: n.meta.personID, kind: "kansla") } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    DayText(day: n.day)
                                    Text(verbatim: n.time).font(.subheadline).foregroundStyle(.secondary).frame(minWidth: 40, alignment: .leading)
                                    Label(Feeling.word(n.feeling), systemImage: Feeling.of(n.feeling)?.symbol ?? "circle").font(.subheadline)
                                    if !n.text.isEmpty { Text(verbatim: RichNote.plain(n.text).replacingOccurrences(of: "\n", with: " ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("sinne-feeling-row-\(n.id)")
                        }
                    }
                }
            }
        }
    }

    private func tap(_ f: Feeling, person: String) {
        let note = MindNote(meta: Meta(personID: person, provenance: .typed, now: Date(), by: store.operatorName),
                            day: Day.today, time: LakemedelRules.clock(Date()), kind: "kansla", feeling: f.key)
        store.put(note, in: \.mindNotes)
        // Never say "Sparat" when the device could not save (it must be updated first, or the person was erased).
        guard store.data.mindNotes.contains(where: { $0.id == note.id }) else {
            if store.needsUpdate { store.showToast("Uppdatera den här enheten först.") }
            return
        }
        store.showToast("Sparat: \(f.word) \(note.time)") { [store] in store.remove(note.id, in: \.mindNotes) }
    }

    // MARK: Dagbok

    private func diaryCard(_ list: [MindNote]) -> some View {
        VaccinCard(module: m, symbol: "book.closed", title: "Dagbok · \(list.count)", titleID: "sinne-diary") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty {
                    Text("Inget skrivet än. ”Skriv i dagboken” lägger till en rad.").font(.subheadline).foregroundStyle(.secondary)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                }
                ForEach(showAllDiary ? list : Array(list.prefix(diaryAtFirst))) { n in
                    CardLine {
                        // The day line is the button that opens the note; the note under it opens it too, while its own
                        // "Lägg i PARAGON" button (an action line) stays its own tap.
                        VStack(alignment: .leading, spacing: 2) {
                            Button { sheet = .note(existing: n, person: n.meta.personID, kind: "dagbok") } label: {
                                HStack(spacing: 8) {
                                    DayText(day: n.day)
                                    Text(verbatim: [n.time, who(n.meta.personID)].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.footnote).foregroundStyle(.secondary)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("sinne-diary-\(n.id)")
                            RichNoteView(text: n.text, module: m, context: "Sinne · dagbok \(n.day)", maxLines: wide ? 4 : 6) { new in
                                var x = n; x.text = new; store.put(x, in: \.mindNotes)
                            }
                            .font(.subheadline).multilineTextAlignment(.leading)
                            .contentShape(Rectangle())
                            .onTapGesture { sheet = .note(existing: n, person: n.meta.personID, kind: "dagbok") }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if list.count > diaryAtFirst {
                    MoreButton(word: showAllDiary ? "Visa färre" : "Visa alla \(list.count)", open: showAllDiary) { showAllDiary.toggle() }
                        .accessibilityIdentifier("sinne-diary-more")
                }
            }
        }
    }

    // MARK: Samtal

    private func talksCard(_ t: (done: [TimelineEntry], coming: [TimelineEntry])) -> some View {
        VaccinCard(module: m, symbol: "bubble.left.and.bubble.right", title: "Samtal · \(t.done.count)", titleID: "sinne-talks") {
            VStack(spacing: 0) {
                if t.done.isEmpty && t.coming.isEmpty {
                    Text("Inga samtal än. Samtal med psykolog, kurator eller terapeut hamnar här och i Tidslinje.")
                        .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                }
                ForEach(t.coming + t.done.prefix(6)) { v in
                    CardLine {
                        Button { sheet = .visit(v.id) } label: {
                            DoseLine(wide: wide, day: v.day, main: Text(verbatim: v.title.isEmpty ? "Samtal" : v.title),
                                     caption: [who(v.meta.personID), v.contact].filter { !$0.isEmpty }.joined(separator: " · "),
                                     chip: AnyView(talkSide(v, coming: t.coming.contains(where: { $0.id == v.id }))),
                                     dw: 92, tw: 0, lw: 0,
                                     third: { EmptyView() },
                                     last: { EmptyView() })
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("sinne-talk-\(v.id)")
                        .contextMenu { Button("Ändra samtal") { sheet = .talk(existing: v, person: v.meta.personID) } }
                    }
                }
                HStack(spacing: 8) {
                    ForEach(shownPeople) { p in
                        SmallButton(word: titled("Inför samtalet", p), module: m, symbol: "list.bullet.clipboard") { sheet = .prep(person: p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "sinne-prep-open-\(p.id)" : "sinne-prep-open")
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.top, 6)
                Text("Samtalen är samma som i Tidslinje.").font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 6)
            }
        }
    }

    /// Booked mark or the cost, right beside the talk's name (a figure stands next to its name).
    @ViewBuilder private func talkSide(_ v: TimelineEntry, coming: Bool) -> some View {
        if coming { MarkLabel(mark: .planned, word: v.status == "bokad" ? "Bokad" : "Planerad") }
        else if let c = v.cost { Text(verbatim: Sv.kronor(c)).font(.footnote).foregroundStyle(.secondary).monospacedDigit() }
    }

    // MARK: Det som stressar / lugnar

    @ViewBuilder private var stressCalmCards: some View {
        listCard(kind: "stress", title: "Det som stressar", symbol: "bolt.heart", add: "Lägg till")
        listCard(kind: "lugn", title: "Det som lugnar", symbol: "leaf", add: "Lägg till")
    }

    private func listCard(kind: String, title: String, symbol: String, add: String) -> some View {
        let list = SinneRules.list(store.data, person: filter, kind: kind)
        return VaccinCard(module: m, symbol: symbol, title: title, titleID: "sinne-\(kind)") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(list) { n in
                    CardLine {
                        Button { sheet = .note(existing: n, person: n.meta.personID, kind: kind) } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: n.text).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                if store.showsBoth { Text(store.name(of: n.meta.personID)).font(.footnote).foregroundStyle(.secondary) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("sinne-\(kind)-\(n.id)")
                    }
                }
                HStack {
                    SmallButton(word: add, module: m, symbol: "plus") { sheet = .note(existing: nil, person: store.personForNew, kind: kind) }
                        .accessibilityIdentifier("sinne-\(kind)-add")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
            }
        }
    }

    // MARK: Sömn och HRV

    private func sleepCard(_ p: Person, today: String) -> some View {
        let sleep = Trend.primary(hub.sleepLines(person: p.id, data: store.data)).flatMap { SinneRules.sleepLine($0.points, today: today) }
        let hrv = Trend.primary(hub.lines(.hrv, person: p.id, data: store.data)).flatMap { Trend.summary(card: .hrv, line: $0, today: today) }
        return VaccinCard(module: m, symbol: "bed.double", title: titled("Sömn och HRV", p), titleID: "sinne-sleep-\(p.id)") {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: sleep.map { "Sömn: " + $0 } ?? "Sömn: ingen mätning de senaste 7 nätterna.").font(.subheadline)
                    .accessibilityIdentifier("sinne-sleep-line")
                Text(verbatim: hrv.map { $0.hasPrefix("HRV") ? $0 : "HRV: " + $0 } ?? "HRV: ingen mätning än.").font(.subheadline)
                Text("Från klockan eller Apple Hälsa. Appen säger inget om orsaker.").font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
        }
    }

    // MARK: För vården

    private func forCareCard(_ p: Person) -> some View {
        let groups = SinneRules.scores(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "list.clipboard", title: titled("Formulär för vården", p), titleID: "sinne-forms-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if groups.isEmpty {
                    Text("Inga formulärsvar. PHQ-9, GAD-7 och MADRS-S fylls i hos vården. Skriv in summan här om du vill.")
                        .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 8)
                }
                ForEach(groups, id: \.form) { g in
                    ForEach(g.scores.reversed().prefix(3)) { s in
                        CardLine {
                            Button { sheet = .score(existing: s, person: p.id) } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    DayText(day: s.day)
                                    Text(verbatim: g.form).font(.subheadline.weight(.semibold)).frame(minWidth: 70, alignment: .leading)
                                    Text(verbatim: SinneRules.totalText(s)).font(.subheadline).monospacedDigit().frame(minWidth: 64, alignment: .leading)
                                    Text(verbatim: s.place).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("sinne-score-\(s.id)")
                        }
                    }
                }
                HStack(spacing: 8) {
                    SmallButton(word: "Lägg till formulärsvar", module: m, symbol: "plus") { sheet = .score(existing: nil, person: p.id) }
                        .accessibilityIdentifier("sinne-score-add-\(p.id)")
                    if !groups.isEmpty {
                        SmallButton(word: "Visa för vården", module: m, symbol: "person.text.rectangle") { sheet = .forCare(person: p.id) }
                            .accessibilityIdentifier("sinne-forcare-open-\(p.id)")
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                Text("Summan står som på pappret. Appen bedömer den inte.").font(.footnote).foregroundStyle(.secondary)
                    .padding(.horizontal, 12).padding(.bottom, 6)
            }
        }
    }

    // MARK: Vem kan jag ringa?

    private var helpCard: some View {
        VaccinCard(module: m, symbol: "phone", title: "Vem kan jag ringa?", titleID: "sinne-help") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(SinneRules.helpLines) { l in
                    CardLine {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: l.name).font(.subheadline.weight(.semibold))
                                Spacer(minLength: 0)
                                if let url = URL(string: "tel:" + l.dial) {
                                    Link(destination: url) { Label(l.number, systemImage: "phone.fill").font(.subheadline) }
                                        .tint(m.ink(scheme)).accessibilityIdentifier("sinne-call-\(l.key)")
                                }
                            }
                            Text(verbatim: [l.hours, l.what].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let url = URL(string: l.url) {
                                Link(destination: url) {
                                    Text(verbatim: "Källa: " + (URL(string: l.url)?.host() ?? l.url) + (l.checked.isEmpty ? "" : " · kontrollerad " + l.checked))
                                        .font(.caption).multilineTextAlignment(.leading)
                                }
                                .tint(m.ink(scheme))
                            }
                        }
                    }
                }
                if !SinneFacts.shared.abroad.isEmpty {
                    Text(SinneFacts.shared.abroad).font(.footnote).foregroundStyle(.secondary)
                        .padding(.horizontal, 12).padding(.vertical, 6).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

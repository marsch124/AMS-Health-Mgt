import SwiftUI
import HealthCore

/// Sömn (1.3): Garmin's nights on one page, a goal bar, sleep problems with what was tried, snoring and aids, sleep medicines,
/// evening meals, the link to the Morning app, and a page for the doctor. 🚨 Plain and calm: figures only, no score, no streak,
/// nothing red or amber for a short night. The nights are read when the page opens and never stored.
/// Top to bottom: three tiles, the main pair "Nytt problem" + "Ny anteckning om snarkning", "Senaste natten", "Senaste 7 nätterna",
/// problems, snoring and aids, sleep medicines, evening meals, "Morgonrutinen", "Visa för läkaren", the footer. Mac wide: nights left, the rest right.
struct SomnScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @State private var sheet: SomnPageSheet?
    @State private var width: CGFloat = 390
    @State private var nights: [String: [SleepNight]] = [:]
    @State private var loadedNights = false
    @State private var morningFile = MorningNightsFile()
    @State private var morningMissing = false
    private let m = Modules.module("somn")

    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func titled(_ t: String, _ p: Person) -> String { store.showsBoth ? t + " · " + store.name(of: p.id) : t }
    /// The Morning app is the owner's: the first person of the app (the one made first). Nobody else gets its nights.
    private func isMorningPerson(_ p: Person) -> Bool { p.id == store.data.livePeople.first?.id }
    private func shows(_ f: MorningNightsFile) -> Bool { f.newerFormat || !MorningNights.choose(f.nights, today: Day.today).isEmpty }
    private func morningOf(_ p: String) -> [MorningNight] { store.data.livePeople.first?.id == p ? morningFile.nights : [] }
    private func nightsOf(_ p: String) -> [SleepNight] { nights[p] ?? [] }

    var body: some View {
        let d = store.data
        let today = Day.today
        let people = shownPeople
        let from = Day.adding(today, days: -6) ?? today
        let n7 = people.map { SleepRules.nights(nightsOf($0.id), from: from, to: today).count }.reduce(0, +)
        let on = people.map { SleepRules.problems(d, person: $0.id, on: true).count }.reduce(0, +)
        let aids = people.map { SleepRules.aids(d, person: $0.id, on: true).count }.reduce(0, +)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(n7: n7, on: on, aids: aids)
                MacColumns(sideWidth: 340) {
                    ForEach(people) { lastNightCard($0, today: today) }
                    ForEach(people) { weekCard($0, today: today) }
                    if people.contains(where: isMorningPerson), shows(morningFile) { MorningNightsCard(file: morningFile, today: today) }
                    if !macWide { rest(people, today: today) }
                } side: {
                    if macWide { rest(people, today: today) }
                }
                Text(SleepRules.footer).font(.footnote).foregroundStyle(.secondary).padding(.top, 4).accessibilityIdentifier("somn-footer")
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .pictureScroll()
        .task(id: people.map(\.id).joined(separator: ",")) {
            for p in shownPeople { nights[p.id] = await SomnNightsFeed.load(person: p.id) }
            loadedNights = true
            // 1.5.3: hand the first person's Garmin nights to the Morning app (silent without a papers folder).
            if let first = store.data.livePeople.first, let ns = nights[first.id], !ns.isEmpty { await SomnShare.write(ns, papers: store.papers) }
            morningFile = await MorningNightsReader.load(papers: store.papers)
        }
        .navigationTitle("Sömn")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("somn-screen")
    }

    @ViewBuilder private func rest(_ people: [Person], today: String) -> some View {
        ForEach(people) { problemCard($0) }
        ForEach(people) { snoreCard($0) }
        ForEach(people) { medicineCard($0) }
        ForEach(people) { eveningCard($0, today: today) }
        morningCard
        doctorCard(people)
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: SomnPageSheet) -> some View {
        switch s {
        case .problem(let e, let p): SleepProblemForm(existing: e, personID: p)
        case .attempt(let prob, let i): SleepAttemptForm(problemID: prob, index: i)
        case .snore(let e, let p): SnoreForm(existing: e, personID: p)
        case .aid(let e, let p): SleepAidForm(existing: e, personID: p)
        case .goal(let p): SleepGoalForm(personID: p)
        case .doctor(let p): SomnDoctorView(personID: p, nights: nightsOf(p), morning: morningOf(p))
        case .medicine(let id): SomnDetailSheet(title: "Läkemedel") { LakemedelDetailView(medicineID: id) }
        case .kost: SomnDetailSheet(title: "Kost") { KostScreen() }
        case .sinne: SomnDetailSheet(title: "Sinne") { SinneScreen() }
        }
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(n7: Int, on: Int, aids: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(n7)", word: n7 == 1 ? "natt, 7 dagar" : "nätter, 7 dagar", id: "somn-tile-nights")
            VaccinTile(value: "\(on)", word: "problem som pågår", id: "somn-tile-problems")
            VaccinTile(value: "\(aids)", word: "hjälpmedel", id: "somn-tile-aids")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .problem(existing: nil, person: store.personForNew) } label: { topLabel("Nytt problem", "plus") }
            .buttonStyle(MainButtonStyle(module: m)).keyboardShortcut("n", modifiers: .command).accessibilityIdentifier("somn-add-problem")
        let snore = Button { sheet = .snore(existing: nil, person: store.personForNew) } label: {
            topLabel("Ny anteckning om snarkning", "waveform").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("somn-add-snore")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; snore } }
            else { HStack(spacing: 8) { add; snore }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Senaste natten

    private func lastNightCard(_ p: Person, today: String) -> some View {
        let all = SleepRules.nights(nightsOf(p.id), from: Day.adding(today, days: -29) ?? today, to: today)
        let goal = SleepRules.goalMinutes(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "moon.zzz.fill", title: titled("Senaste natten", p), trailing: all.last.map { Day.shown($0.day) } ?? "", titleID: "somn-last-\(p.id)") {
            VStack(alignment: .leading, spacing: 8) {
                if let n = all.last {
                    Text(verbatim: SleepRules.goalLine(n, goal: goal)).font(.title3.weight(.semibold)).monospacedDigit().accessibilityIdentifier("somn-goalline-\(p.id)")
                    GoalBar(fraction: SleepRules.goalFraction(n, goal: goal), module: m)
                        .accessibilityElement(children: .ignore).accessibilityLabel("Sömn mot mål").accessibilityValue(SleepRules.goalLine(n, goal: goal))
                    let stages = SleepRules.stagesLine(n)
                    if !stages.isEmpty { Text(verbatim: stages).font(.subheadline).accessibilityIdentifier("somn-stages-\(p.id)") }
                    if !n.bed.isEmpty || !n.wake.isEmpty {
                        Text(verbatim: "Till sängs " + (n.bed.isEmpty ? "—" : n.bed) + " · Vaknade " + (n.wake.isEmpty ? "—" : n.wake)).font(.subheadline).monospacedDigit()
                    }
                    figures(n)
                    let breath = SleepRules.breathingLine(n)
                    if !breath.isEmpty { Text(verbatim: "Nattandning: " + breath).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("somn-breathing-\(p.id)") }
                } else if loadedNights {
                    Text("Inga nätter att visa. Garmin är kanske inte kopplad på den här enheten, eller så finns ingen natt hämtad än. Garmin kopplas under Inställningar.")
                        .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("somn-nogarmin")
                } else {
                    Text("Hämtar nätterna från Garmin …").font(.subheadline).foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    Text(verbatim: "Mitt mål: " + SleepRules.duration(goal)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("somn-goal-\(p.id)")
                    SmallButton(word: "Ändra målet", module: m, symbol: "target") { sheet = .goal(p.id) }.accessibilityIdentifier("somn-goal-edit-\(p.id)")
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    private func figures(_ n: SleepNight) -> some View {
        var items: [(String, String)] = []
        if let v = n.hrv { items.append(("HRV", Sv.text(v, decimals: 0) + " ms")) }
        if let v = n.resting { items.append(("Vilopuls", Sv.text(v, decimals: 0) + " slag/min")) }
        if let v = n.batteryGain { items.append(("Body battery", "+" + String(v))) }
        if let v = n.stress { items.append(("Stress", String(v))) }
        return ChipFlow(spacing: 14) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, it in
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: it.0).font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: it.1).font(.subheadline.weight(.semibold)).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Senaste 7 nätterna

    private func weekCard(_ p: Person, today: String) -> some View {
        let ns = SleepRules.nights(nightsOf(p.id), from: Day.adding(today, days: -6) ?? today, to: today)
        let goal = max(1, SleepRules.goalMinutes(store.data, person: p.id))
        let top = max(goal, ns.map(\.minutes).max() ?? goal)
        return VaccinCard(module: m, symbol: "chart.bar", title: titled("Senaste 7 nätterna", p), titleID: "somn-week-\(p.id)") {
            VStack(alignment: .leading, spacing: 6) {
                if ns.isEmpty {
                    Text("Inga nätter de senaste 7 dagarna.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(ns, id: \.day) { n in
                            VStack(spacing: 3) {
                                Text(verbatim: Sv.text(Double(n.minutes) / 60, decimals: 1))
                                    .font(.caption2).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(m.ink(scheme).opacity(0.25 + 0.6 * Double(n.minutes) / Double(top)))
                                    .frame(height: max(6, 80 * CGFloat(n.minutes) / CGFloat(top)))
                                Text(verbatim: String(n.day.suffix(2))).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Day.shown(n.day)).accessibilityValue(SleepRules.duration(n.minutes))
                        }
                    }
                    .frame(height: 118, alignment: .bottom).accessibilityIdentifier("somn-bars-\(p.id)")
                    Text(verbatim: "Timmar per natt. Talet under stapeln är dagen i månaden du vaknade.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    // MARK: Sömnproblem

    private func problemCard(_ p: Person) -> some View {
        let list = SleepRules.problems(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "bed.double.fill", title: titled("Sömnproblem", p), titleID: "somn-problems-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga sömnproblem inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { x in
                    CardLine {
                        VStack(alignment: .leading, spacing: 4) {
                            Button { sheet = .problem(existing: x, person: p.id) } label: {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: SleepRules.problemLine(x)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                        if !x.note.isEmpty { Text(verbatim: x.note).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("somn-problem-\(x.id)")
                            if !x.tried.isEmpty {
                                Text("Det jag provat").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                                ForEach(Array(x.tried.enumerated()), id: \.offset) { i, a in
                                    Button { sheet = .attempt(problem: x.id, index: i) } label: {
                                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                                            Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(m.ink(scheme)).accessibilityHidden(true)
                                            Text(verbatim: SleepRules.attemptLine(a)).font(.footnote).multilineTextAlignment(.leading)
                                            Spacer(minLength: 0)
                                        }
                                        .frame(minHeight: 32).contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain).accessibilityIdentifier("somn-attempt-\(x.id)-\(i)")
                                }
                            }
                            HStack { SmallButton(word: "Det jag provat", module: m, symbol: "plus") { sheet = .attempt(problem: x.id, index: nil) }.accessibilityIdentifier("somn-add-attempt-\(x.id)"); Spacer(minLength: 0) }
                        }
                    }
                }
                HStack { SmallButton(word: "Nytt problem", module: m, symbol: "plus") { sheet = .problem(existing: nil, person: p.id) }.accessibilityIdentifier("somn-add-problem-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Snarkning och andning

    private func snoreCard(_ p: Person) -> some View {
        let notes = SleepRules.snores(store.data, person: p.id)
        let aids = SleepRules.aids(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "waveform", title: titled("Snarkning och andning", p), titleID: "somn-snore-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if notes.isEmpty && aids.isEmpty { Text("Inga anteckningar om snarkning och inga hjälpmedel inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(notes) { x in
                    CardLine {
                        Button { sheet = .snore(existing: x, person: p.id) } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: SleepRules.snoreLine(x)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("somn-snorenote-\(x.id)")
                    }
                }
                if !aids.isEmpty {
                    Text("Hjälpmedel").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme)).padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 2)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(aids) { x in
                    CardLine {
                        Button { sheet = .aid(existing: x, person: p.id) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: SleepAidKinds.symbol(x.kind)).foregroundStyle(m.ink(scheme)).frame(width: 22).accessibilityHidden(true)
                                Text(verbatim: SleepRules.aidLine(x)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("somn-aid-\(x.id)")
                    }
                }
                HStack(spacing: 8) {
                    SmallButton(word: "Ny anteckning", module: m, symbol: "plus") { sheet = .snore(existing: nil, person: p.id) }.accessibilityIdentifier("somn-add-snore-\(p.id)")
                    SmallButton(word: "Nytt hjälpmedel", module: m, symbol: "plus") { sheet = .aid(existing: nil, person: p.id) }.accessibilityIdentifier("somn-add-aid-\(p.id)")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Läkemedel för sömn

    private func medicineCard(_ p: Person) -> some View {
        let list = SleepRules.sleepMedicines(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "pills", title: titled("Läkemedel för sömn", p), titleID: "somn-meds-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga läkemedel för sömn inskrivna under Läkemedel.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { med in
                    CardLine {
                        Button { sheet = .medicine(med.id) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: med.name).font(.subheadline.weight(.semibold))
                                if !med.dosage.isEmpty { Text(verbatim: med.dosage).font(.footnote).foregroundStyle(.secondary) }
                                if !med.inUse { Text("slutat").font(.footnote).foregroundStyle(.secondary) }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("somn-med-\(med.id)")
                    }
                }
            }
        }
    }

    // MARK: Kvällsmat + Sinne

    private func eveningCard(_ p: Person, today: String) -> some View {
        let list = SleepRules.eveningMeals(store.data, person: p.id, today: today).sorted { ($0.day, $0.time) > ($1.day, $1.time) }
        return VaccinCard(module: m, symbol: "fork.knife", title: titled("Kvällsmat de senaste dagarna", p), titleID: "somn-evening-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Ingen kvällsmat skriven i Kost de senaste 7 dagarna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { meal in
                    CardLine {
                        Button { sheet = .kost } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: Day.shown(meal.day) + " · " + KostRules.mealLine(meal)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("somn-meal-\(meal.id)")
                    }
                }
                HStack(spacing: 8) {
                    SmallButton(word: "Öppna Kost", module: m, symbol: "fork.knife") { sheet = .kost }.accessibilityIdentifier("somn-open-kost")
                    SmallButton(word: "Sinne", module: m, symbol: "ear") { sheet = .sinne }.accessibilityIdentifier("somn-open-sinne")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Morgonrutinen

    private var morningCard: some View {
        VaccinCard(module: m, symbol: "sunrise", title: "Morgonrutinen", titleID: "somn-morning") {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    guard let url = URL(string: MorningAppLink.url) else { return }
                    morningMissing = false
                    openURL(url) { accepted in if !accepted { morningMissing = true } }
                } label: {
                    Label(MorningAppLink.word, systemImage: "sunrise").font(.subheadline.weight(.semibold)).lineLimit(1).foregroundStyle(m.ink(scheme))
                        .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme))).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("somn-morning-open")
                if morningMissing { Text("Morgonrutinen är inte installerad på den här enheten.").font(.footnote).accessibilityIdentifier("somn-morning-missing") }
                Text(MorningAppLink.note).font(.footnote).foregroundStyle(.secondary)
                SleepWeeklyNoteSwitch()
                SleepIdagSwitch()
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    // MARK: Visa för läkaren

    private func doctorCard(_ people: [Person]) -> some View {
        VaccinCard(module: m, symbol: "person.text.rectangle", title: "För läkaren", titleID: "somn-doctor-card") {
            VStack(alignment: .leading, spacing: 8) {
                Text("De senaste 30 nätterna, sömnproblem och vad du provat, snarkning och andning, hjälpmedel och sömnläkemedel på en sida.").font(.footnote).foregroundStyle(.secondary)
                ForEach(people) { p in
                    HStack {
                        SmallButton(word: store.showsBoth ? "Visa för läkaren · " + store.name(of: p.id) : "Visa för läkaren", module: m, symbol: "person.text.rectangle") { sheet = .doctor(p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "somn-doctor-open-\(p.id)" : "somn-doctor-open")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }
}

/// The nights for the page. TODO(merge): the lead replaces the body with `SomnNights.load(person:days:)` (the data lane); until then
/// a sample or UI-test run gets the invented nights and everything else gets none.
enum SomnNightsFeed {
    static func load(person: String) async -> [SleepNight] {
        if RunMode.isUITest || ProcessInfo.processInfo.arguments.contains("-sample") { return Sample.nights() }
        return await SomnNights.load(person: person)
    }
}

/// Symbols of the aid kinds (the Core list has them; a missing key stays calm).
enum SleepAidKinds {
    static func symbol(_ key: String) -> String { SleepAidKind.all.first { $0.key == key }?.symbol ?? "ellipsis.circle.fill" }
}

/// Hours against the goal: a track and a fill in the part's colour. Never changes colour, whatever the hours.
struct GoalBar: View {
    let fraction: Double
    let module: Module
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(module.ink(scheme).opacity(0.15))
                Capsule().fill(module.fill).frame(width: max(8, g.size.width * CGFloat(min(1, max(0, fraction)))))
            }
        }
        .frame(height: 10)
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum SomnPageSheet: Identifiable {
    case problem(existing: SleepProblem?, person: String)
    case attempt(problem: String, index: Int?)
    case snore(existing: SnoreNote?, person: String)
    case aid(existing: SleepAid?, person: String)
    case goal(String)
    case doctor(String)
    case medicine(String)
    case kost
    case sinne
    var id: String {
        switch self {
        case .problem(let e, let p): return "problem-\(e?.id ?? "new")-\(p)"
        case .attempt(let x, let i): return "attempt-\(x)-\(i.map(String.init) ?? "new")"
        case .snore(let e, let p): return "snore-\(e?.id ?? "new")-\(p)"
        case .aid(let e, let p): return "aid-\(e?.id ?? "new")-\(p)"
        case .goal(let p): return "goal-\(p)"
        case .doctor(let p): return "doctor-\(p)"
        case .medicine(let i): return "med-\(i)"
        case .kost: return "kost"
        case .sinne: return "sinne"
        }
    }
}

/// An existing page (a medicine, Kost, Sinne) shown in a sheet with "Klar".
struct SomnDetailSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("somn")
    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("somn-detail-done")
                    }
                }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 560)
    }
}

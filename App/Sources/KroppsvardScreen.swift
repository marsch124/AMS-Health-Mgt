import SwiftUI
import HealthCore

/// Kroppsvård: question card, tiles, the two add buttons, then cards — the body map, home exercises, coming and past
/// treatments, costs. 🚨 The app informs: it shows what was written, counts only, never advice or praise.
struct KroppsvardScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: KroppsvardPageSheet?
    @State private var width: CGFloat = 700
    @State private var showAll = false
    private let m = Modules.module("kroppsvard")
    private let shownAtFirst = 8
    @ScaledMetric(relativeTo: .subheadline) private var placesWidth: CGFloat = 130
    @ScaledMetric(relativeTo: .subheadline) private var painWidth: CGFloat = 110
    @ScaledMetric(relativeTo: .subheadline) private var nextWidth: CGFloat = 80
    @ScaledMetric(relativeTo: .subheadline) private var costWidth: CGFloat = 70

    private var filter: String { store.personFilter }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private var who: (String) -> String { { store.showsBoth ? store.name(of: $0) : "" } }

    var body: some View {
        let past = KroppsvardRules.past(store.data, person: filter)
        let active = KroppsvardRules.active(store.data, person: filter)
        let empty = past.isEmpty && active.isEmpty && KroppsvardRules.ended(store.data, person: filter).isEmpty
            && KroppsvardRules.painNotes(store.data, person: filter).isEmpty && KroppsvardRules.coming(store.data, person: filter).isEmpty
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(KroppsvardRules.askNextDay(store.data, person: filter)) { v in
                    KroppsvardNextDayCard(visit: v)
                }
                .accessibilityIdentifier("kroppsvard-nextday")
                topRow(treatments: past.count, exercises: active.count, paid: paidLastYear(past))
                ForEach(shownPeople) { p in
                    KroppsvardPageMapCard(person: p, title: store.showsBoth ? "Kroppskarta · " + store.name(of: p.id) : "Kroppskarta", open: { sheet = $0 })
                }
                if empty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lägg till din första behandling").font(.headline)
                        Text("Kiropraktor, massage, fysioterapi eller naprapat. Tryck på kroppen för att följa ett ställe över tid.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                    .accessibilityIdentifier("kroppsvard-empty")
                }
                ForEach(shownPeople) { p in
                    KroppsvardPageExercisesCard(person: p, title: store.showsBoth ? "Hemövningar · " + store.name(of: p.id) : "Hemövningar", open: { sheet = $0 })
                }
                let coming = KroppsvardRules.coming(store.data, person: filter)
                if !coming.isEmpty { comingCard(coming) }
                if !past.isEmpty { treatmentsCard(past) }
                let costs = costsByYear(past)
                if !costs.isEmpty { costsCard(costs) }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Kroppsvård")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("kroppsvard-screen")
    }

    // MARK: Sums

    private func paidLastYear(_ past: [TimelineEntry]) -> Double {
        let from = Day.adding(Day.today, years: -1) ?? Day.today
        return past.filter { $0.day > from }.compactMap(\.cost).reduce(0, +)
    }
    private func costsByYear(_ past: [TimelineEntry]) -> [(year: String, count: Int, sum: Double)] {
        let withCost = past.filter { ($0.cost ?? 0) > 0 }
        return Dictionary(grouping: withCost) { String($0.day.prefix(4)) }
            .map { (year: $0.key, count: $0.value.count, sum: $0.value.compactMap(\.cost).reduce(0, +)) }
            .sorted { $0.year > $1.year }
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: KroppsvardPageSheet) -> some View {
        let visitModule = Modules.module("tidslinje")
        switch s {
        case .treatment(let existing, let person, let zones): KroppsvardTreatmentForm(existing: existing, personID: person, presetZones: zones)
        case .pain(let person, let zone, let existing): KroppsvardPainSheet(personID: person, zone: zone, existing: existing)
        case .exercise(let existing, let person): KroppsvardExerciseForm(existing: existing, personID: person)
        case .reminder(let person): KroppsvardReminderSheet(personID: person)
        case .therapist(let person): KroppsvardTherapistView(personID: person)
        case .visit(let id):
            TidslinjeDetailView(entryID: id, module: visitModule) { e in
                sheet = nil
                Task { try? await Task.sleep(nanoseconds: 400_000_000); sheet = .editVisit(e) }
            }
        case .editVisit(let e): TidslinjeEditView(entry: e, module: visitModule).visaSheetFrame()
        }
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(treatments: Int, exercises: Int, paid: Double) -> some View {
        // Neutral colour: nothing here is missing and nothing is overdue.
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(treatments)", word: "behandlingar", id: "kroppsvard-tile-treatments")
            VaccinTile(value: "\(exercises)", word: "övningar i gång", id: "kroppsvard-tile-exercises")
            VaccinTile(value: Sv.text(paid.rounded(), decimals: 0), word: "kr senaste 12 månaderna", id: "kroppsvard-tile-paid")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .treatment(existing: nil, person: "", zones: []) } label: { topLabel("Lägg till behandling", "plus") }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("kroppsvard-add")
        let pain = Button { sheet = .pain(person: store.personForNew, zone: nil, existing: nil) } label: {
            topLabel("Skriv in smärta", "waveform.path.ecg").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-add-pain")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; pain } }
            else { HStack(spacing: 8) { add; pain }.fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 8) {
                ForEach(shownPeople) { p in
                    SmallButton(word: store.showsBoth ? "Visa för behandlaren · " + store.name(of: p.id) : "Visa för behandlaren", module: m, symbol: "person.text.rectangle") { sheet = .therapist(person: p.id) }
                        .accessibilityIdentifier(store.showsBoth ? "kroppsvard-therapist-open-\(p.id)" : "kroppsvard-therapist-open")
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Coming and past treatments

    private func comingCard(_ list: [TimelineEntry]) -> some View {
        VaccinCard(module: m, symbol: "calendar", title: "Kommande · \(list.count)", titleID: "kroppsvard-coming") {
            VStack(spacing: 0) {
                ForEach(list) { v in
                    CardLine {
                        Button { sheet = .visit(v.id) } label: {
                            DoseLine(wide: wide, day: v.day, main: Text(verbatim: v.title.isEmpty ? VisitKind.of(v.kind).word : v.title),
                                     caption: [who(v.meta.personID), v.contact].filter { !$0.isEmpty }.joined(separator: " · "),
                                     dw: 92, tw: 0, lw: 120,
                                     third: { EmptyView() },
                                     last: { MarkLabel(mark: .planned, word: v.status == "bokad" ? "Bokad" : "Planerad") })
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-coming-\(v.id)")
                    }
                }
            }
        }
    }

    private func treatmentsCard(_ list: [TimelineEntry]) -> some View {
        VaccinCard(module: m, symbol: "figure.stand", title: "Behandlingar · \(list.count)", titleID: "kroppsvard-treatments") {
            VStack(spacing: 0) {
                if wide {
                    HStack(spacing: 10) {
                        DayText(day: "0000-00-00").hidden().overlay(alignment: .leading) { Text("Datum") }
                        Text("Behandling").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Ställen").frame(width: placesWidth, alignment: .leading)
                        Text("Smärta").frame(width: painWidth, alignment: .leading)
                        Text("Dagen efter").frame(width: nextWidth, alignment: .leading)
                        Text("Kostnad").frame(width: costWidth, alignment: .leading)
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                ForEach(showAll ? list : Array(list.prefix(shownAtFirst))) { row($0) }
                if list.count > shownAtFirst {
                    MoreButton(word: showAll ? "Visa färre" : "Visa alla \(list.count)", open: showAll) { showAll.toggle() }
                        .accessibilityIdentifier("kroppsvard-visits-more")
                }
                Text("Behandlingarna är samma som i Tidslinje.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6)
            }
        }
    }

    private func row(_ v: TimelineEntry) -> some View {
        let kind = VisitKind.of(v.kind)
        let places = v.bodyZones.isEmpty ? "—" : BodyZone.words(v.bodyZones)
        let pain = KroppsvardRules.painText(v).isEmpty ? "—" : KroppsvardRules.painText(v)
        let next = NextDay.word(v.nextDay).isEmpty ? "—" : NextDay.word(v.nextDay)
        let cost = v.cost.map { Sv.kronor($0) } ?? "—"
        let caption = [who(v.meta.personID), v.contact].filter { !$0.isEmpty }.joined(separator: " · ")
        let title = v.title.isEmpty ? kind.word : v.title
        return CardLine {
            Button { sheet = .visit(v.id) } label: {
                Group {
                    if wide {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            DayText(day: v.day)
                            VStack(alignment: .leading, spacing: 1) {
                                Label(title, systemImage: kind.symbol).font(.subheadline).multilineTextAlignment(.leading)
                                if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: places).font(.subheadline).frame(width: placesWidth, alignment: .leading)
                            Text(verbatim: pain).font(.subheadline).frame(width: painWidth, alignment: .leading)
                            Text(verbatim: next).font(.subheadline).frame(width: nextWidth, alignment: .leading)
                            Text(verbatim: cost).font(.subheadline).frame(width: costWidth, alignment: .leading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            DayText(day: v.day)
                            Label(title, systemImage: kind.symbol).font(.subheadline).multilineTextAlignment(.leading)
                            if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                            let line = [v.bodyZones.isEmpty ? "" : places, pain == "—" ? "" : "Smärta " + pain, next == "—" ? "" : "Dagen efter: " + next, cost == "—" ? "" : "Kostnad " + cost]
                                .filter { !$0.isEmpty }.joined(separator: " · ")
                            if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-visit-\(v.id)")
            .contextMenu { Button("Ändra behandling") { sheet = .treatment(existing: v, person: v.meta.personID, zones: []) } }
        }
    }

    // MARK: Kostnader

    private func costsCard(_ list: [(year: String, count: Int, sum: Double)]) -> some View {
        VaccinCard(module: m, symbol: "banknote", title: "Kostnader", titleID: "kroppsvard-costs") {
            VStack(spacing: 0) {
                ForEach(list, id: \.year) { c in
                    CardLine { Text(verbatim: "\(c.year) · " + (c.count == 1 ? "1 behandling" : "\(c.count) behandlingar") + " · " + Sv.kronor(c.sum)).font(.subheadline) }
                }
            }
        }
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum KroppsvardPageSheet: Identifiable {
    case treatment(existing: TimelineEntry?, person: String, zones: [String])
    case pain(person: String, zone: String?, existing: PainNote?)
    case exercise(existing: Exercise?, person: String)
    case reminder(person: String)
    case therapist(person: String)
    case visit(String)
    case editVisit(TimelineEntry)
    var id: String {
        switch self {
        case .treatment(let e, let p, let z): return "treatment-\(e?.id ?? "new")-\(p)-\(z.joined(separator: ","))"
        case .pain(let p, let z, let e): return "pain-\(e?.id ?? "new")-\(p)-\(z ?? "")"
        case .exercise(let e, let p): return "exercise-\(e?.id ?? "new")-\(p)"
        case .reminder(let p): return "reminder-\(p)"
        case .therapist(let p): return "therapist-\(p)"
        case .visit(let i): return "visit-\(i)"
        case .editVisit(let e): return "edit-\(e.id)"
        }
    }
}

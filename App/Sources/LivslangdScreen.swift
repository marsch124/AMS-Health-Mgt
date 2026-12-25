import SwiftUI
import HealthCore

/// Livslängd, read at a glance: three tiles and the quarterly form's button, then one "Översikt" card per person with the
/// four areas in columns (each shows ONE figure and how it stands against the person's own past — never against others,
/// never as cause and effect, never good or bad), the quarterly form and the check-up letters.
struct LivslangdScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showForm = false
    @State private var editingLetter: CheckupLetter?
    @State private var width: CGFloat = 700
    /// The item open beside the list on the wide Mac (0.7.2).
    @State private var macPicked: AnyHashable?
    private let m = Modules.module("livslangd")

    private var people: [Person] {
        store.personFilter.isEmpty ? store.data.livePeople : store.data.livePeople.filter { $0.id == store.personFilter }
    }
    /// Columns side by side when there is room; stacked on an iPhone and at the largest text sizes.
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }

    var body: some View {
        MacSplit(picked: $macPicked, hint: "Klicka på ett område till vänster. Här visas då värdena, kurvorna och vad de bygger på.",
                 available: people.flatMap { p in [LivslangdRoute.blod, .hjarta(p.id), .kondition, .bio(p.id)] }.map { AnyHashable($0) }) {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow
                ForEach(people) { p in
                    LivslangdCards(personID: p.id, title: people.count > 1 ? "Översikt · \(first(p.name))" : "Översikt", wide: wide)
                }
                formCard
                LivslangdLetters(editing: $editingLetter, wide: wide)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        } detail: { picked in
            if let route = picked.base as? LivslangdRoute {
                switch route {
                case .blod: BlodScreen()
                case .hjarta(let id): LivslangdHjartaScreen(personID: id)
                case .kondition: TrendsScreen()
                case .bio(let id): LivslangdBioScreen(personID: id)
                }
            }
        }
        .navigationTitle(m.name)
        // Value links, not destination links: a screen pushed by a destination link could not push its own value links
        // (a blood value did nothing when tapped on the iPhone).
        .navigationDestination(for: LivslangdRoute.self) { route in
            Group {
                switch route {
                case .blod: BlodScreen()
                case .hjarta(let id): LivslangdHjartaScreen(personID: id)
                case .kondition: TrendsScreen()
                case .bio(let id): LivslangdBioScreen(personID: id)
                }
            }.partColoured("livslangd")
        }
        .sheet(isPresented: $showForm) { LifestyleFormView() }
        .sheet(item: $editingLetter) { LivslangdLetterEditor(letter: $0) }
        .accessibilityIdentifier("livslangd-screen")
    }

    // MARK: Tiles and the main button

    @ViewBuilder private var topRow: some View {
        let draws = people.reduce(0) { $0 + Poang.draws(store.data, person: $1.id).count }
        let due = people.filter { Poang.formDue(store.data, person: $0.id) }.count
        let open = store.data.of(store.data.letters, store.personFilter).filter { $0.doneDay.isEmpty }.count
        let tiles = TileBand {
            VaccinTile(value: "\(draws)", word: draws == 1 ? "provtagning" : "provtagningar", id: "livslangd-tile-draws")
            VaccinTile(value: "\(due)", word: "formulär att göra", tint: due == 0 ? .primary : Look.missing(scheme), id: "livslangd-tile-forms")
            VaccinTile(value: "\(open)", word: open == 1 ? "kallelse öppen" : "kallelser öppna", id: "livslangd-tile-letters")
        }
        .fixedSize(horizontal: false, vertical: true)
        let fill = Button { showForm = true } label: { Label("Fyll i kvartalsformuläret", systemImage: "list.bullet.clipboard").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: m))
            .accessibilityIdentifier("livslangd-form-button")
        if wide { HStack(spacing: 8) { tiles; fill.frame(width: 270) } } else { VStack(spacing: 8) { tiles; fill } }
    }

    // MARK: Kvartalsformulär

    private var formCard: some View {
        VaccinCard(module: m, symbol: "list.bullet.clipboard", title: "Kvartalsformulär", trailing: "ett per person och kvartal") {
            VStack(spacing: 0) {
                ForEach(people) { p in CardLine { formLine(p) } }
                Text("Två minuter en gång per kvartal: rökning, sjukdomar som formlerna frågar om, medicin, rörelse, sömn och kost.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 6)
            }
        }
    }

    @ViewBuilder private func formLine(_ p: Person) -> some View {
        let last = Poang.latestForm(store.data, person: p.id)
        let due = Poang.formDue(store.data, person: p.id)
        DoseLine(wide: wide, day: last?.day ?? "", dateText: last == nil ? "—" : nil,
                 main: Text(first(p.name)).fontWeight(.semibold) + Text(last == nil ? " · inte ifyllt än" : " · senast ifyllt"),
                 tw: 220, lw: 20,
                 third: { if due { MarkLabel(mark: .due, word: "Att göra detta kvartal") } else { MarkLabel(mark: .done, word: "Ifyllt detta kvartal") } },
                 last: { EmptyView() })
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("livslangd-form-line-\(p.id)")
    }

    private func first(_ name: String) -> String { name.components(separatedBy: " ").first ?? name }
}

enum LivslangdRoute: Hashable { case blod, hjarta(String), kondition, bio(String) }

/// "Översikt" for one person: the four areas, one row each — day, area with its ONE figure, the line against the person's
/// own past, and the arrow that opens the area.
struct LivslangdCards: View {
    let personID: String
    var title: String = "Översikt"
    var wide: Bool = false
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("livslangd")

    var body: some View {
        let d = store.data
        VaccinCard(module: m, symbol: "list.bullet.rectangle", title: title, trailing: "mot ditt eget värde för ett år sedan") {
            VStack(spacing: 0) {
                if wide {
                    HStack(spacing: 10) {
                        Text("Datum").frame(width: 92, alignment: .leading)
                        Text("Område · senaste värde").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Mot förr").frame(width: 230, alignment: .leading)
                        Text("").frame(width: 20)
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                area(.blod, "livslangd-card-blod", "Blodvärden", "drop.fill", blodFigure(d), past: nil, plain: blodPast(d))
                area(.hjarta(personID), "livslangd-card-hjarta", "Hjärta och kärl", "heart.fill", bpFigure(d), past: bpPast(d), hint: "SCORE2 och Life's Essential 8")
                let body_ = bodyFigure(d)
                area(.kondition, "livslangd-card-kondition", "Kondition och kropp", "figure.run", body_.0, past: body_.1)
                area(.bio(personID), "livslangd-card-bio", "Biologisk ålder", "hourglass", bioFigure(d), past: nil, hint: "Forskningsuppskattning enligt PhenoAge")
            }
        }
    }

    /// One area: the whole row opens it.
    private func area(_ route: LivslangdRoute, _ id: String, _ title: String, _ symbol: String, _ figure: (day: String, text: String),
                      past: (Mark, String)?, plain: String? = nil, hint: String = "") -> some View {
        PickLink(value: route) {
            CardLine {
                DoseLine(wide: wide, day: figure.day, dateText: figure.day.isEmpty ? "—" : nil,
                         lead: AnyView(Image(systemName: symbol).font(.footnote).foregroundStyle(m.ink(scheme)).frame(width: 18).accessibilityHidden(true)),
                         main: Text(title).fontWeight(.semibold).foregroundStyle(m.ink(scheme)) + Text(" · \(figure.text)"),
                         caption: hint, tw: 230, lw: 20,
                         third: {
                             if let past { MarkLabel(mark: past.0, word: past.1) }
                             else if let plain { Text(plain).font(.footnote).foregroundStyle(.secondary) }
                             else if wide { Text("—").font(.footnote).foregroundStyle(.secondary) }
                         },
                         last: { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary) })
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, figure.text, figure.day.isEmpty ? nil : Day.shown(figure.day), past?.1 ?? plain, hint.isEmpty ? nil : hint].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Öppnar \(title.lowercased())")
        .accessibilityIdentifier(id)
    }

    // Blood values: the newest draw and how many values it holds.
    private func blodFigure(_ d: AppData) -> (day: String, text: String) {
        guard let n = Poang.draws(d, person: personID).first else { return ("", "inga blodvärden än") }
        return (n.day, "\(n.values.count) värden i senaste provtagningen")
    }
    private func blodPast(_ d: AppData) -> String? {
        let draws = Poang.draws(d, person: personID)
        guard draws.count > 1, let first = draws.last else { return nil }
        return "\(draws.count) provtagningar sedan \(Day.shown(first.day))"
    }

    // Heart: the newest blood pressure, and the upper value against a year ago in the SAME setting.
    private func bpFigure(_ d: AppData) -> (day: String, text: String) {
        guard let s = Poang.latest(d, person: personID, kind: .systolic) else { return ("", "inget blodtryck än") }
        let dia = d.of(d.measurements, personID).first { $0.kind == MeasureKind.diastolic.rawValue && $0.day == s.day && $0.setting == s.setting && $0.meta.personID == personID }
        let place = s.setting.isEmpty ? "" : " (\(s.setting.lowercased()))"
        return (s.day, "blodtryck \(Sv.text(s.value))\(dia.map { "/" + Sv.text($0.value) } ?? "") mmHg\(place)")
    }
    private func bpPast(_ d: AppData) -> (Mark, String)? {
        guard let s = Poang.latest(d, person: personID, kind: .systolic) else { return nil }
        let series = d.measurements(for: personID, kind: .systolic).filter { $0.setting == s.setting && $0.meta.personID == personID }.map { (day: $0.day, value: $0.value) }
        return Poang.yearChange(series).map { (mark($0.direction), "Övre \($0.words)") }
    }

    // Fitness and body: resting pulse, else VO2max, else weight — the first the person has.
    private func bodyFigure(_ d: AppData) -> ((day: String, text: String), (Mark, String)?) {
        for (kind, decimals) in [(MeasureKind.restingPulse, 0), (.vo2max, 0), (.weight, 1)] {
            let series = d.measurements(for: personID, kind: kind).filter { $0.meta.personID == personID }
            guard let last = series.last else { continue }
            let change = Poang.yearChange(series.map { (day: $0.day, value: $0.value) }, decimals: decimals)
            return ((last.day, "\(kind.name.lowercased()) \(Sv.text(last.value, decimals: decimals)) \(kind.unit)"), change.map { (mark($0.direction), "\(kind.name) \($0.words)") })
        }
        return (("", "inga mätningar än"), nil)
    }

    // Biological age is never a headline: the row says only whether it could be worked out.
    private func bioFigure(_ d: AppData) -> (day: String, text: String) {
        let r = Poang.phenoAge(d, person: personID)
        switch r.status {
        case .value: return (r.drawDay, "uppskattning finns")
        case .missing(let m): return ("", "kan inte räknas: \(m.count) av 9 blodvärden saknas")
        case .notValid: return ("", "kan inte räknas från senaste provtagningen")
        case .notVerified: return ("", "formeln är inte verifierad än")
        }
    }

    private func mark(_ d: Poang.Direction) -> Mark { d == .up ? .trendUp : d == .down ? .trendDown : .trendSteady }
}

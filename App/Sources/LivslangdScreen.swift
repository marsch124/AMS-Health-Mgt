import SwiftUI
import HealthCore

/// Livslängd: a calm overview with four cards (his pick). Each card shows ONE figure beside its name and how it
/// stands against the person's own past — never against others, never as cause and effect, never good or bad.
/// Below: the quarterly form and the check-up letters.
struct LivslangdScreen: View {
    @EnvironmentObject private var store: Store
    @State private var showForm = false
    @State private var editingLetter: CheckupLetter?
    private let m = Modules.module("livslangd")

    private var people: [Person] {
        store.personFilter.isEmpty ? store.data.livePeople : store.data.livePeople.filter { $0.id == store.personFilter }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Look.gap) {
                ForEach(people) { p in
                    if people.count > 1 { PartHeading(text: p.name, module: m) }
                    LivslangdCards(personID: p.id)
                }
                PartHeading(text: "Kvartalsformulär", module: m)
                ForEach(people) { p in formLine(p) }
                Button { showForm = true } label: { Label("Fyll i kvartalsformuläret", systemImage: "list.bullet.clipboard") }
                    .buttonStyle(MainButtonStyle(module: m))
                    .accessibilityIdentifier("livslangd-form-button")
                Text("Två minuter en gång per kvartal: rökning, sjukdomar som formlerna frågar om, medicin, rörelse, sömn och kost.")
                    .font(.footnote).foregroundStyle(.secondary)
                LivslangdLetters(editing: $editingLetter)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 16)
        }
        .pictureScroll()
        .navigationTitle(m.name)
        // Value links, not destination links: a screen pushed by a destination link could not push its own value links
        // (a blood value did nothing when tapped on the iPhone).
        .navigationDestination(for: LivslangdRoute.self) { route in
            switch route {
            case .blod: BlodScreen()
            case .hjarta(let id): LivslangdHjartaScreen(personID: id)
            case .kondition: TrendsScreen()
            case .bio(let id): LivslangdBioScreen(personID: id)
            }
        }
        .sheet(isPresented: $showForm) { LifestyleFormView() }
        .sheet(item: $editingLetter) { LivslangdLetterEditor(letter: $0) }
        .accessibilityIdentifier("livslangd-screen")
    }

    @ViewBuilder private func formLine(_ p: Person) -> some View {
        let last = Poang.latestForm(store.data, person: p.id)
        let due = Poang.formDue(store.data, person: p.id)
        let who = people.count > 1 ? (p.name.components(separatedBy: " ").first ?? p.name) + ": " : ""
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: who + (last.map { "senast ifyllt \($0.day)" } ?? "inte ifyllt än")).font(.subheadline)
            if due { MarkLabel(mark: .due, word: "Att göra detta kvartal") } else { MarkLabel(mark: .done, word: "Ifyllt detta kvartal") }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("livslangd-form-line-\(p.id)")
    }
}

enum LivslangdRoute: Hashable { case blod, hjarta(String), kondition, bio(String) }

/// The four cards for one person.
struct LivslangdCards: View {
    let personID: String
    @EnvironmentObject private var store: Store

    var body: some View {
        let d = store.data
        let body_ = bodyFigure(d)
        VStack(spacing: Look.gap) {
            NavigationLink(value: LivslangdRoute.blod) { LivslangdCard(title: "Blodvärden", symbol: "drop.fill", figure: blodFigure(d), past: blodPast(d)) }
                .buttonStyle(.plain).accessibilityIdentifier("livslangd-card-blod")
            NavigationLink(value: LivslangdRoute.hjarta(personID)) {
                LivslangdCard(title: "Hjärta och kärl", symbol: "heart.fill", figure: bpFigure(d), past: bpPast(d), hint: "SCORE2 och Life's Essential 8")
            }
            .buttonStyle(.plain).accessibilityIdentifier("livslangd-card-hjarta")
            NavigationLink(value: LivslangdRoute.kondition) { LivslangdCard(title: "Kondition och kropp", symbol: "figure.run", figure: body_.0, past: body_.1) }
                .buttonStyle(.plain).accessibilityIdentifier("livslangd-card-kondition")
            NavigationLink(value: LivslangdRoute.bio(personID)) {
                LivslangdCard(title: "Biologisk ålder", symbol: "hourglass", figure: bioFigure(d), past: nil, hint: "Forskningsuppskattning enligt PhenoAge")
            }
            .buttonStyle(.plain).accessibilityIdentifier("livslangd-card-bio")
        }
    }

    // Blood values: the newest draw and how many there are.
    private func blodFigure(_ d: AppData) -> String {
        guard let n = Poang.draws(d, person: personID).first else { return "Inga blodvärden än" }
        return "Senaste provtagning \(n.day), \(n.values.count) värden"
    }
    private func blodPast(_ d: AppData) -> (Mark, String)? {
        let draws = Poang.draws(d, person: personID)
        guard draws.count > 1, let first = draws.last else { return nil }
        return (.source, "\(draws.count) provtagningar sedan \(first.day)")
    }

    // Heart: the newest blood pressure, and the upper value against a year ago in the SAME setting.
    private func bpFigure(_ d: AppData) -> String {
        guard let s = Poang.latest(d, person: personID, kind: .systolic) else { return "Inget blodtryck än" }
        let dia = d.of(d.measurements, personID).first { $0.kind == MeasureKind.diastolic.rawValue && $0.day == s.day && $0.setting == s.setting && $0.meta.personID == personID }
        let place = s.setting.isEmpty ? "" : " (\(s.setting.lowercased()))"
        return "Blodtryck \(Sv.text(s.value))\(dia.map { "/" + Sv.text($0.value) } ?? "") mmHg\(place) \(s.day)"
    }
    private func bpPast(_ d: AppData) -> (Mark, String)? {
        guard let s = Poang.latest(d, person: personID, kind: .systolic) else { return nil }
        let series = d.measurements(for: personID, kind: .systolic).filter { $0.setting == s.setting && $0.meta.personID == personID }.map { (day: $0.day, value: $0.value) }
        return Poang.yearChange(series).map { (mark($0.direction), "Övre \($0.words)") }
    }

    // Fitness and body: resting pulse, else VO2max, else weight — the first the person has.
    private func bodyFigure(_ d: AppData) -> (String, (Mark, String)?) {
        for (kind, decimals) in [(MeasureKind.restingPulse, 0), (.vo2max, 0), (.weight, 1)] {
            let series = d.measurements(for: personID, kind: kind).filter { $0.meta.personID == personID }
            guard let last = series.last else { continue }
            let change = Poang.yearChange(series.map { (day: $0.day, value: $0.value) }, decimals: decimals)
            return ("\(kind.name) \(Sv.text(last.value, decimals: decimals)) \(kind.unit) \(last.day)", change.map { (mark($0.direction), "\(kind.name) \($0.words)") })
        }
        return ("Inga mätningar än", nil)
    }

    // Biological age is never a headline: the card says only whether it could be worked out.
    private func bioFigure(_ d: AppData) -> String {
        let r = Poang.phenoAge(d, person: personID)
        switch r.status {
        case .value: return "Uppskattning finns, provtagning \(r.drawDay)"
        case .missing(let m): return "Kan inte räknas: \(m.count) av 9 blodvärden saknas"
        case .notValid: return "Kan inte räknas från senaste provtagningen"
        case .notVerified: return "Formeln är inte verifierad än"
        }
    }

    private func mark(_ d: Poang.Direction) -> Mark { d == .up ? .trendUp : d == .down ? .trendDown : .trendSteady }
}

/// One card: symbol, name, ONE figure beside it, and the line against the person's own past.
struct LivslangdCard: View {
    let title: String
    let symbol: String
    let figure: String
    let past: (Mark, String)?
    var hint: String? = nil
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("livslangd")

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).font(.body).foregroundStyle(m.ink(scheme)).frame(minWidth: 24).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(m.ink(scheme))
                Text(verbatim: figure).font(.subheadline)
                if let past { MarkLabel(mark: past.0, word: past.1) }
                if let hint { Text(hint).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 4)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(m.ink(scheme).opacity(0.10), in: RoundedRectangle(cornerRadius: Look.corner))
        .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        .accessibilityElement(children: .combine)
        .accessibilityLabel([title, figure, past?.1, hint].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint("Öppnar \(title.lowercased())")
    }
}

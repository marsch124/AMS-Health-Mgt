import SwiftUI
import HealthCore

/// Vaccin: the card as on paper, what is coming (by whose rule), what protects against what, and the trip.
/// 🚨 The app informs. A day appears only by a named, dated rule; otherwise it says "fråga vaccinationsmottagningen".
struct VaccinScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var editing: DoseEdit?
    @State private var cardOf: CardTarget?
    private let m = Modules.module("vaccin")
    private let facts = VaccineFacts.shared

    private var people: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private var today: String { Day.today }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Look.gap) {
                Text(VaccineRules.headline(store.data, person: store.personFilter, facts: facts))
                    .font(.headline).foregroundStyle(m.ink(scheme))
                    .accessibilityIdentifier("vaccin-summary")
                Button { editing = DoseEdit(dose: nil) } label: { Label("Lägg till dos", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(module: m))
                    .keyboardShortcut("n", modifiers: .command)
                    .accessibilityIdentifier("vaccin-add")
                upcomingSection
                finishingSection
                cardSection
                protectionSection
                travelSection
                showCardButtons
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 8)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .pictureScroll()
        .navigationTitle("Vaccin")
        .sheet(item: $editing) { DoseForm(existing: $0.dose) }
        .sheet(item: $cardOf) { VaccinCardView(personID: $0.id) }
    }

    // MARK: Kommande

    @ViewBuilder private var upcomingSection: some View {
        let up = VaccineRules.upcoming(store.data, person: store.personFilter, facts: facts)
        PartHeading(text: "Kommande", module: m)
        if up.isEmpty {
            Text("Inget planerat. Lägg till en dos du planerar, så visas den här.").font(.subheadline).foregroundStyle(.secondary)
                .accessibilityIdentifier("vaccin-upcoming-empty")
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(up) { u in upcomingRow(u) }
            }
            .accessibilityIdentifier("vaccin-upcoming")
        }
    }

    private func upcomingRow(_ u: Upcoming) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rowTitle(u.personID, u.disease)).font(.subheadline.weight(.semibold))
            ForEach(u.planned) { p in
                AdaptiveRow(spacing: 6) {
                    MarkLabel(mark: .planned)
                    Text("\(p.doseLabel.isEmpty ? "Dos" : p.doseLabel) \(Day.shown(p.day))").font(.subheadline)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(u.suggestions) { s in
                VStack(alignment: .leading, spacing: 0) {
                    AdaptiveRow(spacing: 6) {
                        if s.lastDay < today { MarkLabel(mark: .overdue) }
                        Text("\(s.label) \(windowText(s))").font(.subheadline)
                    }
                    Text("enligt \(s.ruleName) · uppdaterad \(s.source.pageDate)").font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            if u.plannedDiffers {
                Text("Din planerade dag och regelns dag skiljer sig. Båda visas.").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func windowText(_ s: RuleSuggestion) -> String {
        s.to.map { "\(Day.shown(s.from)) till \(Day.shown($0))" } ?? Day.shown(s.from)
    }

    // MARK: Att göra klart

    @ViewBuilder private var finishingSection: some View {
        let todo = store.data.of(store.data.doses, store.personFilter).filter(VaccineRules.needsFinishing).sorted { $0.day > $1.day }
        if !todo.isEmpty {
            PartHeading(text: "Att göra klart", module: m)
            Text("Dessa doser saknar produkt eller dosnummer. Tryck för att fylla i.").font(.footnote).foregroundStyle(.secondary)
            ForEach(todo) { d in DoseRow(dose: d, showName: store.showsBoth) { editing = DoseEdit(dose: d) } }
                .accessibilityIdentifier("vaccin-finishing")
        }
    }

    // MARK: Vaccinationskort

    @ViewBuilder private var cardSection: some View {
        let all = store.data.of(store.data.doses, store.personFilter).filter { !VaccineRules.needsFinishing($0) }
        PartHeading(text: "Vaccinationskort", module: m)
        if store.data.of(store.data.doses, store.personFilter).isEmpty {
            Text("Lägg till din första dos. Det tar ungefär 15 sekunder.").font(.subheadline).foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(groupKeys(all), id: \.self) { key in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(facts.diseaseName(key)).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                        ForEach(all.filter { $0.diseases.contains(key) }.sorted { $0.day < $1.day }) { d in
                            DoseRow(dose: d, showName: store.showsBoth) { editing = DoseEdit(dose: d) }
                        }
                    }
                }
            }
            .accessibilityIdentifier("vaccin-card")
        }
    }

    private func groupKeys(_ doses: [VaccineDose]) -> [String] {
        let keys = Set(doses.flatMap(\.diseases))
        return facts.diseases.map(\.key).filter { keys.contains($0) } + keys.subtracting(facts.diseases.map(\.key)).sorted()
    }

    // MARK: Skydd

    @ViewBuilder private var protectionSection: some View {
        PartHeading(text: "Skydd", module: m)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(people) { p in
                ForEach(VaccineRules.diseasesWithDoses(store.data, person: p.id, facts: facts), id: \.self) { key in
                    ProtectionRow(personID: p.id, disease: key, showName: store.showsBoth)
                }
            }
        }
        .accessibilityIdentifier("vaccin-protection")
    }

    // MARK: Inför resa

    @ViewBuilder private var travelSection: some View {
        PartHeading(text: "Inför resa", module: m)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(people) { p in
                let keys = VaccineRules.diseasesWithDoses(store.data, person: p.id, facts: facts)
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.name.components(separatedBy: " ").first ?? p.name).font(.subheadline.weight(.semibold))
                    if keys.isEmpty { Text("Inga doser inlagda.").font(.footnote).foregroundStyle(.secondary) }
                    ForEach(keys, id: \.self) { k in
                        Text("\(short(k)): \(VaccineRules.protection(store.data, person: p.id, disease: k, facts: facts).text)").font(.footnote)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text(facts.travel.line).font(.subheadline)
            if let url = URL(string: facts.travel.source.url) {
                Link(destination: url) { Label("1177: Checklista inför resan", systemImage: "arrow.up.right.square") }
                    .font(.subheadline).frame(minHeight: 44, alignment: .leading)
                Text("\(facts.travel.source.name) · uppdaterad \(facts.travel.source.pageDate)").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("vaccin-travel")
    }

    // MARK: Visa kort

    @ViewBuilder private var showCardButtons: some View {
        if store.showsBoth {
            Menu {
                ForEach(store.data.livePeople) { p in Button(p.name) { cardOf = CardTarget(id: p.id) } }
            } label: { Label("Visa kort", systemImage: "rectangle.on.rectangle") }
                .frame(minHeight: 44).accessibilityIdentifier("vaccin-show-card")
        } else if let p = store.activePerson {
            Button { cardOf = CardTarget(id: p.id) } label: { Label("Visa kort", systemImage: "rectangle.on.rectangle") }
                .frame(minHeight: 44).accessibilityIdentifier("vaccin-show-card")
        }
    }

    private func short(_ key: String) -> String { facts.diseaseName(key).components(separatedBy: " (").first ?? key }
    private func rowTitle(_ personID: String, _ key: String) -> String {
        store.showsBoth ? "\(store.name(of: personID)) · \(short(key))" : short(key)
    }
}

struct DoseEdit: Identifiable {
    let dose: VaccineDose?
    var id: String { dose?.id ?? "new" }
}
struct CardTarget: Identifiable { let id: String }

// MARK: - One dose, as on the paper card

struct DoseRow: View {
    let dose: VaccineDose
    var showName: Bool
    var open: () -> Void
    @EnvironmentObject private var store: Store
    private var series: String {
        let label = dose.doseLabel.isEmpty ? (dose.doseNumber > 0 ? "Dos \(dose.doseNumber)" : "Dos saknar nummer") : dose.doseLabel
        return dose.seriesTotal > 0 && dose.doseNumber > 0 ? "\(label) av \(dose.seriesTotal)" : label
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        if showName { Text(store.name(of: dose.meta.personID)).font(.footnote.weight(.semibold)).foregroundStyle(.secondary) }
                        Text("\(series) · \(dose.product.isEmpty ? "produkt saknas" : dose.product)").font(.subheadline)
                    }
                    Text(Day.shown(dose.day)).font(.subheadline.weight(.semibold))
                    if !dose.batch.isEmpty { Text("batchnummer \(dose.batch)").font(.footnote).foregroundStyle(.secondary) }
                    let where_ = [dose.place, dose.vaccinator.isEmpty ? "" : "vaccinatör \(dose.vaccinator)"].filter { !$0.isEmpty }.joined(separator: " · ")
                    if !where_.isEmpty { Text(where_).font(.footnote).foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            AdaptiveRow(spacing: 10) {
                if !dose.given { MarkLabel(mark: .planned) } else { MarkLabel(mark: dose.meta.provenance.mark) }
                ForEach(dose.paperIDs, id: \.self) { PaperLink(paperID: $0) }
                if dose.meta.provenance == .documentUnconfirmed {
                    Button("Bekräfta") { store.confirm(dose.id, in: \.doses) }
                        .font(.footnote.weight(.semibold)).frame(minHeight: 44)
                        .accessibilityIdentifier("dose-confirm-\(dose.id)")
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dose-row-\(dose.id)")
        .contextMenu {
            Button("Ändra", action: open)
            Button("Ta bort", role: .destructive) { store.remove(dose.id, in: \.doses, undoWord: "Dosen") }
        }
    }
}

// MARK: - Protection, next dose, source

struct ProtectionRow: View {
    let personID: String
    let disease: String
    var showName: Bool
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var showSource = false
    private let facts = VaccineFacts.shared
    private let m = Modules.module("vaccin")

    var body: some View {
        let data = store.data
        let info = facts.disease(disease)
        let series = VaccineRules.series(data, person: personID, disease: disease)
        let protection = VaccineRules.protection(data, person: personID, disease: disease, facts: facts)
        let next = VaccineRules.next(data, person: personID, disease: disease, facts: facts)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if showName { Text(store.name(of: personID)).font(.footnote.weight(.semibold)).foregroundStyle(.secondary) }
                Text("\(facts.diseaseName(disease)) · \(series.text)").font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
            }
            if let info { Text(info.protects).font(.footnote).foregroundStyle(.secondary) }
            if !protection.text.isEmpty { Text(protection.text).font(.subheadline) }
            nextLines(next)
            if disease == "tbe" { Text(riskLine).font(.footnote).foregroundStyle(.secondary) }
            DisclosureGroup(isExpanded: $showSource) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(sources(next, protection, info), id: \.self) { s in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(s.name).font(.footnote)
                            Text("uppdaterad \(s.pageDate) · kontrollerad \(s.checked)").font(.footnote).foregroundStyle(.secondary)
                            if let u = URL(string: s.url) { Link("Öppna sidan", destination: u).font(.footnote).frame(minHeight: 44, alignment: .leading) }
                        }
                    }
                }
            } label: { MarkLabel(mark: .source) }
            .font(.footnote)
            .accessibilityIdentifier("source-\(personID)-\(disease)")
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func nextLines(_ next: NextDose) -> some View {
        switch next {
        case .none: EmptyView()
        case let .suggestions(list):
            ForEach(list) { s in
                Text("Nästa: \(s.label.lowercased()) \(s.to.map { "\(Day.shown(s.from)) till \(Day.shown($0))" } ?? Day.shown(s.from)) enligt \(s.by)").font(.subheadline)
            }
            if Set(list.map(\.from)).count > 1 { Text("Reglerna ger olika dagar. Båda visas; ingen är fel.").font(.footnote).foregroundStyle(.secondary) }
        case let .ask(reason):
            Text("Nästa dos: \(vaccinAskWord)").font(.subheadline)
            Text(reason).font(.footnote).foregroundStyle(.secondary)
        case let .complete(rule, _): Text("Serien är klar enligt \(rule)").font(.subheadline)
        case let .noReminder(text, _, _): Text(text).font(.subheadline)
        case let .info(text, _, _): Text(text).font(.subheadline)
        }
    }

    private var riskLine: String {
        let one = facts.riskAreas.filter { $0.area == 1 }.map(\.municipality), two = facts.riskAreas.filter { $0.area == 2 }.map(\.municipality)
        let date = facts.riskAreas.first?.source.pageDate ?? ""
        return "Riskområde för TBE: \(one.joined(separator: " och ")) område 1, \(two.joined(separator: " och ")) område 2 (Folkhälsomyndigheten, \(date))"
    }

    private func sources(_ next: NextDose, _ protection: Protection, _ info: VaccineDisease?) -> [FactSource] {
        var out: [FactSource] = []
        func add(_ s: FactSource?) { if let s, !out.contains(s) { out.append(s) } }
        add(info?.source)
        switch next {
        case let .suggestions(l): l.forEach { add($0.source) }
        case let .complete(_, s): add(s)
        case let .noReminder(_, _, s): add(s)
        case let .info(_, _, s): add(s)
        default: break
        }
        switch protection {
        case let .until(_, _, _, s): add(s)
        case let .lifelong(_, s): add(s)
        default: break
        }
        for d in store.data.doses(for: personID) where d.diseases.contains(disease) { add(facts.product(named: d.product)?.source) }
        return out
    }
}

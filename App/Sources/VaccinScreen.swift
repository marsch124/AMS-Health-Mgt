import SwiftUI
import QuickLook
import HealthCore

/// Vaccin, read at a glance: three tiles, what is coming, what is left to fill in, then one card per disease laid out
/// like the paper card (doses in columns), and the trip.
/// 🚨 The app informs. A day appears only by a named, dated rule; otherwise it says "fråga vaccinationsmottagningen".
struct VaccinScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: DoseEdit?
    @State private var cardOf: CardTarget?
    @State private var width: CGFloat = 700
    @State private var allFinishing = false
    @State private var openOlder: Set<String> = []
    @State private var openDetail: Set<String> = []
    private let m = Modules.module("vaccin")
    private let facts = VaccineFacts.shared

    private var people: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private var today: String { Day.today }
    /// Columns side by side when there is room; two lines per dose on an iPhone and at the largest text sizes.
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var mine: [VaccineDose] { store.data.of(store.data.doses, store.personFilter) }
    private var todo: [VaccineDose] { mine.filter { $0.given && VaccineRules.needsFinishing($0) }.sorted { $0.day > $1.day } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow
                upcomingCard
                finishingCard
                PartHeading(text: "Vaccinationskort", module: m).accessibilityIdentifier("vaccin-card")
                diseaseCards
                travelCard
                showCardButtons
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Vaccin")
        .sheet(item: $editing) { DoseForm(existing: $0.dose) }
        .sheet(item: $cardOf) { VaccinCardView(personID: $0.id) }
    }

    // MARK: Tiles and the main button

    @ViewBuilder private var topRow: some View {
        let given = mine.filter(\.given).count
        let planned = mine.filter { !$0.given }.count
        let firstPlanned = mine.filter { !$0.given }.min { $0.day < $1.day }
        let nextLine = firstPlanned.map { "\(diseaseNames($0)) \(Day.shown($0.day))" } ?? ""
        let tiles = HStack(spacing: 8) {
            VaccinTile(value: "\(given)", word: given == 1 ? "dos tagen" : "doser tagna", tint: .primary, id: "vaccin-summary")
            VaccinTile(value: "\(planned)", word: planned == 0 ? "planerade" : (planned == 1 ? "planerad" : "planerade") + (nextLine.isEmpty ? "" : " · \(nextLine)"), tint: .primary, id: "vaccin-tile-planned")
            VaccinTile(value: "\(todo.count)", word: "att göra klart", tint: todo.isEmpty ? .primary : Look.missing(scheme), id: "vaccin-tile-todo")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { editing = DoseEdit(dose: nil) } label: { Label("Lägg till dos", systemImage: "plus").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("vaccin-add")
        if wide {
            HStack(alignment: .center, spacing: 8) { tiles; add.frame(width: 190) }
        } else {
            VStack(spacing: 8) { tiles; add }
        }
    }

    // MARK: Kommande

    @ViewBuilder private var upcomingCard: some View {
        let up = VaccineRules.upcoming(store.data, person: store.personFilter, facts: facts)
        VaccinCard(module: m, symbol: "calendar", title: "Kommande") {
            if up.isEmpty {
                Text("Inget planerat. Lägg till en dos du planerar, så visas den här.").font(.subheadline).foregroundStyle(.secondary)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .accessibilityIdentifier("vaccin-upcoming-empty")
            } else {
                VStack(spacing: 0) {
                    ForEach(up) { u in
                        ForEach(u.planned) { p in
                            line {
                                DoseLine(wide: wide, day: p.day,
                                         main: Text(rowTitle(u.personID, u.disease)).fontWeight(.semibold) + Text(" · \(p.doseLabel.isEmpty ? "Dos" : p.doseLabel)"),
                                         caption: "", third: { MarkLabel(mark: .planned) },
                                         last: { SmallButton(word: "Ändra", module: m) { editing = DoseEdit(dose: p) } })
                            }
                        }
                        ForEach(u.suggestions) { s in
                            line {
                                DoseLine(wide: wide, day: s.from,
                                         main: Text(rowTitle(u.personID, u.disease)).fontWeight(.semibold) + Text(" · \(s.label)\(s.to.map { " (till \(Day.shown($0)))" } ?? "")"),
                                         caption: "enligt \(s.ruleName) · uppdaterad \(s.source.pageDate)",
                                         third: { if s.lastDay < today { MarkLabel(mark: .overdue) } },
                                         last: { EmptyView() })
                            }
                        }
                        if u.plannedDiffers {
                            Text("Din planerade dag och regelns dag skiljer sig. Båda visas.").font(.footnote).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.bottom, 6)
                        }
                    }
                }
            }
        }
    }

    // MARK: Att göra klart

    @ViewBuilder private var finishingCard: some View {
        let list = todo
        if !list.isEmpty {
            VaccinCard(module: m, symbol: "pencil", title: "Att göra klart · \(list.count)", trailing: "saknar produkt eller dosnummer") {
                VStack(spacing: 0) {
                    ForEach(allFinishing ? list : Array(list.prefix(3))) { d in
                        line {
                            DoseLine(wide: wide, day: d.day,
                                     main: Text(personPrefix(d) + diseaseNames(d)).fontWeight(.semibold) + Text(" · \(seriesText(d))"),
                                     caption: "",
                                     third: { MissingChip(dose: d) },
                                     last: { SmallButton(word: "Fyll i", module: m) { editing = DoseEdit(dose: d) }.accessibilityIdentifier("dose-fill-\(d.id)") })
                        }
                        .accessibilityIdentifier("dose-row-\(d.id)")
                    }
                    if list.count > 3 {
                        MoreButton(word: allFinishing ? "Visa färre" : "Visa alla \(list.count)", open: allFinishing) { allFinishing.toggle() }
                            .accessibilityIdentifier("vaccin-finishing-more")
                    }
                }
            }
        }
    }

    // MARK: Vaccinationskort — one card per disease

    @ViewBuilder private var diseaseCards: some View {
        let given = mine.filter(\.given)
        if given.isEmpty {
            Text("Lägg till din första dos. Det tar ungefär 15 sekunder.").font(.subheadline).foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(people) { p in
                    let own = given.filter { $0.meta.personID == p.id }
                    ForEach(groupKeys(own), id: \.self) { key in diseaseCard(person: p, key: key, doses: own.filter { $0.diseases.contains(key) }) }
                    let unknown = own.filter(\.diseases.isEmpty)
                    if !unknown.isEmpty { diseaseCard(person: p, key: "", doses: unknown) }
                }
            }
        }
    }

    @ViewBuilder private func diseaseCard(person p: Person, key: String, doses: [VaccineDose]) -> some View {
        let id = p.id + "|" + key
        let sorted = doses.sorted { $0.day > $1.day }
        let series = VaccineRules.series(store.data, person: p.id, disease: key)
        let chip = key.isEmpty ? "\(doses.count) dos\(doses.count == 1 ? "" : "er")" : (series.total > 0 ? "\(series.given) av \(series.total) doser" : "\(series.given) dos\(series.given == 1 ? "" : "er")")
        let name = (store.showsBoth ? "\(first(p.name)) · " : "") + (key.isEmpty ? "Okänt vaccin" : short(key))
        VStack(alignment: .leading, spacing: 0) {
            // Heading: name, how far the series is, and the one line about protection and the next dose (opens the details).
            AdaptiveStack(wide: wide) {
                HStack(spacing: 8) {
                    Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                    Text(chip).font(.footnote).padding(.horizontal, 8).padding(.vertical, 1)
                        .background(m.ink(scheme).opacity(0.14), in: Capsule()).foregroundStyle(m.ink(scheme))
                }
                if wide { Spacer(minLength: 8) }
                if !key.isEmpty {
                    Button { toggle(&openDetail, id) } label: {
                        HStack(spacing: 4) {
                            Text(statusLine(person: p.id, key: key)).font(.footnote).multilineTextAlignment(wide ? .trailing : .leading)
                            Image(systemName: openDetail.contains(id) ? "chevron.down" : "chevron.right").font(.caption2)
                        }
                        .foregroundStyle(.secondary).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Visar skydd, nästa dos och källor")
                    .accessibilityIdentifier("vaccin-protection")
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            if openDetail.contains(id) {
                ProtectionRow(personID: p.id, disease: key, showName: false)
                    .padding(.horizontal, 12).padding(.bottom, 8)
            }
            Divider()
            if wide {
                HStack(spacing: 10) {
                    Text("Datum").frame(width: DoseLine<EmptyView, EmptyView>.dayWidth, alignment: .leading)
                    Text("Dos · produkt").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Plats").frame(width: DoseLine<EmptyView, EmptyView>.thirdWidth, alignment: .leading)
                    Text("Papper").frame(width: DoseLine<EmptyView, EmptyView>.lastWidth, alignment: .leading)
                }
                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4)
                .accessibilityHidden(true)
                Divider()
            }
            ForEach(openOlder.contains(id) ? sorted : Array(sorted.prefix(3))) { d in
                line { cardRow(d) }
                    .accessibilityIdentifier("dose-row-\(d.id)")
                    .contextMenu {
                        Button("Ändra") { editing = DoseEdit(dose: d) }
                        Button("Ta bort", role: .destructive) { store.remove(d.id, in: \.doses, undoWord: "Dosen") }
                    }
            }
            if sorted.count > 3 {
                let rest = sorted.count - 3
                MoreButton(word: openOlder.contains(id) ? "Visa färre" : "\(rest) äldre dos\(rest == 1 ? "" : "er")", open: openOlder.contains(id)) { toggle(&openOlder, id) }
            }
        }
        .vaccinCardLook()
    }

    private func cardRow(_ d: VaccineDose) -> some View {
        let missing = VaccineRules.needsFinishing(d)
        let extra = [d.batch.isEmpty ? "" : "batchnummer \(d.batch)", d.vaccinator.isEmpty ? "" : "vaccinatör \(d.vaccinator)",
                     d.meta.provenance == .typed ? "" : d.meta.provenance.mark.word].filter { !$0.isEmpty }.joined(separator: " · ")
        return DoseLine(wide: wide, day: d.day,
                        main: Text(seriesText(d)) + Text(d.product.isEmpty ? "" : " · \(d.product)"),
                        caption: extra,
                        chip: missing ? AnyView(MissingChip(dose: d)) : nil,
                        third: { Text(d.place.isEmpty ? "—" : d.place).font(.footnote).foregroundStyle(.secondary).lineLimit(2) },
                        last: {
                            HStack(spacing: 6) {
                                if d.paperIDs.isEmpty { if wide { Text("—").font(.footnote).foregroundStyle(.secondary) } } else { PaperCount(paperIDs: d.paperIDs) }
                                if d.meta.provenance == .documentUnconfirmed {
                                    Button("Bekräfta") { store.confirm(d.id, in: \.doses) }
                                        .font(.footnote.weight(.semibold)).buttonStyle(.borderless)
                                        .accessibilityIdentifier("dose-confirm-\(d.id)")
                                }
                            }
                        })
            .contentShape(Rectangle())
            .onTapGesture { editing = DoseEdit(dose: d) }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Öppnar dosen")
    }

    /// "skyddad till 2031-05-07 · nästa: påfyllnadsdos 2031-05-07" — one line; the details open under it.
    private func statusLine(person: String, key: String) -> String {
        let protection = VaccineRules.protection(store.data, person: person, disease: key, facts: facts).text
        let next: String
        switch VaccineRules.next(store.data, person: person, disease: key, facts: facts) {
        case .none: next = ""
        case let .suggestions(list): next = list.first.map { "nästa: \($0.label.lowercased()) \(Day.shown($0.from))" } ?? ""
        case .ask: next = "nästa dos: \(vaccinAskWord)"
        case .complete: next = "serien är klar"
        case .noReminder: next = ""
        case .info: next = "säsongsdos: se detaljer"
        }
        let s = [protection, next].filter { !$0.isEmpty }.joined(separator: " · ")
        return s.isEmpty ? "Skydd och källor" : s.prefix(1).uppercased() + s.dropFirst()
    }

    private func groupKeys(_ doses: [VaccineDose]) -> [String] {
        let keys = Set(doses.flatMap(\.diseases))
        return facts.diseases.map(\.key).filter { keys.contains($0) } + keys.subtracting(facts.diseases.map(\.key)).sorted()
    }

    // MARK: Inför resa

    @ViewBuilder private var travelCard: some View {
        VaccinCard(module: m, symbol: "airplane", title: "Inför resa") {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(people) { p in
                    let keys = VaccineRules.diseasesWithDoses(store.data, person: p.id, facts: facts)
                    VStack(alignment: .leading, spacing: 1) {
                        if store.showsBoth { Text(first(p.name)).font(.subheadline.weight(.semibold)) }
                        if keys.isEmpty { Text("Inga doser inlagda.").font(.footnote).foregroundStyle(.secondary) }
                        ForEach(keys, id: \.self) { k in
                            (Text(short(k)).fontWeight(.semibold) + Text("  \(VaccineRules.protection(store.data, person: p.id, disease: k, facts: facts).text)")).font(.footnote)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(facts.travel.line).font(.footnote).accessibilityIdentifier("vaccin-travel")
                if let url = URL(string: facts.travel.source.url) {
                    Link(destination: url) { Label("1177: Checklista inför resan", systemImage: "arrow.up.right.square") }
                        .font(.subheadline)
                    Text("\(facts.travel.source.name) · uppdaterad \(facts.travel.source.pageDate)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
        }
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

    // MARK: Small helpers

    private func line<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        VStack(spacing: 0) { content().padding(.horizontal, 12).padding(.vertical, 6); Divider() }
    }
    private func toggle(_ set: inout Set<String>, _ id: String) { if set.contains(id) { set.remove(id) } else { set.insert(id) } }
    private func first(_ name: String) -> String { name.components(separatedBy: " ").first ?? name }
    private func short(_ key: String) -> String { facts.diseaseName(key).components(separatedBy: " (").first ?? key }
    private func rowTitle(_ personID: String, _ key: String) -> String {
        store.showsBoth ? "\(store.name(of: personID)) · \(short(key))" : short(key)
    }
    private func personPrefix(_ d: VaccineDose) -> String { store.showsBoth ? "\(first(store.name(of: d.meta.personID))) · " : "" }
    private func diseaseNames(_ d: VaccineDose) -> String { d.diseases.isEmpty ? "Okänt vaccin" : d.diseases.map(short).joined(separator: " + ") }
    private func seriesText(_ d: VaccineDose) -> String {
        let label = d.doseLabel.isEmpty ? (d.doseNumber > 0 ? "Dos \(d.doseNumber)" : "Dos") : d.doseLabel
        return d.seriesTotal > 0 && d.doseNumber > 0 ? "\(label) av \(d.seriesTotal)" : label
    }
}

struct DoseEdit: Identifiable {
    let dose: VaccineDose?
    var id: String { dose?.id ?? "new" }
}
struct CardTarget: Identifiable { let id: String }

// MARK: - The pieces of the page

extension Look {
    /// Amber: "something is missing here — fill it in". Its only meaning in the app.
    static func missing(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? Guide.missingNightHex : Guide.missingDayHex) }
}

extension View {
    func vaccinCardLook() -> some View {
        self.background(.background.secondary, in: RoundedRectangle(cornerRadius: Look.corner))
            .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(Color.primary.opacity(0.10)))
            .clipShape(RoundedRectangle(cornerRadius: Look.corner))
    }
}

/// A card with a heading in the part's colour.
struct VaccinCard<Content: View>: View {
    let module: Module
    let symbol: String
    let title: String
    var trailing: String = ""
    var titleID: String = ""
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Group {
                    if symbol.isEmpty { Text(verbatim: title).accessibilityIdentifier(titleID) } else { Label(title, systemImage: symbol) }
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(module.ink(scheme))
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !trailing.isEmpty { Text(trailing).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            Divider()
            content()
        }
        .vaccinCardLook()
    }
}

/// A big number with its words right beside it.
struct VaccinTile: View {
    let value: String
    let word: String
    var tint: Color = .primary
    let id: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.title2.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(tint).accessibilityIdentifier(id)
            Text(word).font(.footnote).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity, alignment: .topLeading)
        .vaccinCardLook()
        .accessibilityElement(children: .combine)
    }
}

/// Side by side when wide, stacked when narrow.
struct AdaptiveStack<Content: View>: View {
    let wide: Bool
    @ViewBuilder var content: () -> Content
    var body: some View {
        if wide { HStack(alignment: .firstTextBaseline, spacing: 8, content: content) } else { VStack(alignment: .leading, spacing: 2, content: content) }
    }
}

/// One dose line: date · what · a third column · a last column. Wide: four columns. Narrow: two lines.
struct DoseLine<Third: View, Last: View>: View {
    static var dayWidth: CGFloat { 92 }
    static var thirdWidth: CGFloat { 170 }
    static var lastWidth: CGFloat { 96 }
    let wide: Bool
    let day: String
    /// Shown in place of the day when set (a period, "Används nu").
    var dateText: String? = nil
    var lead: AnyView? = nil
    let main: Text
    var caption: String = ""
    var chip: AnyView? = nil
    var dw: CGFloat = 92
    var tw: CGFloat = 170
    var lw: CGFloat = 96
    @ViewBuilder var third: () -> Third
    @ViewBuilder var last: () -> Last
    private var date: some View { Text(verbatim: dateText ?? (day.isEmpty ? "Utan datum" : Day.shown(day))).font(.subheadline.weight(.semibold)).monospacedDigit() }
    private var what: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 6) { if let lead { lead }; main.font(.subheadline).multilineTextAlignment(.leading); if let chip { chip } }
            if !caption.isEmpty { Text(caption).font(.footnote).foregroundStyle(.secondary) }
        }
    }
    var body: some View {
        if wide {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                date.frame(width: dw, alignment: .leading)
                what.frame(maxWidth: .infinity, alignment: .leading)
                third().frame(width: tw, alignment: .leading)
                last().frame(width: lw, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { date; Spacer(minLength: 4); last() }
                what
                third()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Amber chip: what is missing on a dose.
struct MissingChip: View {
    let dose: VaccineDose
    @Environment(\.colorScheme) private var scheme
    private var word: String {
        let noProduct = dose.product.trimmingCharacters(in: .whitespaces).isEmpty
        let noNumber = dose.doseNumber == 0 && dose.doseLabel.trimmingCharacters(in: .whitespaces).isEmpty
        return noProduct && noNumber ? "Produkt och dosnummer saknas" : noProduct ? "Produkt saknas" : "Dosnummer saknas"
    }
    var body: some View {
        Text(word).font(.footnote).lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 1)
            .foregroundStyle(Look.missing(scheme))
            .background(Look.missing(scheme).opacity(0.15), in: Capsule())
            .accessibilityIdentifier("chip-missing")
    }
}

/// A small outlined button in the part's colour ("Fyll i", "Ändra").
struct SmallButton: View {
    let word: String
    let module: Module
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            Text(word).font(.footnote.weight(.semibold)).foregroundStyle(module.ink(scheme))
                .padding(.horizontal, 10).padding(.vertical, 3)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(module.ink(scheme)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// "Visa alla 12" / "2 äldre doser" — opens the rest of a list in place.
struct MoreButton: View {
    let word: String
    let open: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) { Text(word); Image(systemName: open ? "chevron.up" : "chevron.down").font(.caption2) }
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 7).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The paperclip with the number of papers; one tap opens the original (a menu when there are several).
struct PaperCount: View {
    let paperIDs: [String]
    var word: String? = nil
    @EnvironmentObject private var store: Store
    @State private var url: URL?
    private func show(_ id: String) {
        guard let paper = store.data.paper(id) else { return }
        _ = store.papers.read(paper)
        url = store.papers.url(of: paper)
    }
    private var label: some View { Label(word ?? "\(paperIDs.count)", systemImage: Mark.original.symbol).font(.footnote).labelStyle(.titleAndIcon) }
    var body: some View {
        Group {
            if paperIDs.count == 1 {
                Button { show(paperIDs[0]) } label: { label }.buttonStyle(.borderless)
            } else {
                Menu {
                    ForEach(Array(paperIDs.enumerated()), id: \.offset) { i, id in
                        Button(store.data.paper(id)?.title.isEmpty == false ? store.data.paper(id)!.title : "Original \(i + 1)") { show(id) }
                    }
                } label: { label }
                .menuStyle(.borderlessButton).fixedSize()
            }
        }
        .quickLookPreview($url)
        .accessibilityLabel("Öppna originalet, \(paperIDs.count) papper")
        .accessibilityIdentifier("paper-link")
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

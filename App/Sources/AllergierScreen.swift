import SwiftUI
import HealthCore

/// Allergier (0.9): tiles, the two buttons, the emergency-card box, one card per type of hypersensitivity, the adrenaline pen,
/// what no longer applies, sources. 🚨 The app records what was said: it never infers, widens, compares with medicines or judges.
/// No red or amber for an allergy itself — red is only a pen's printed date that has passed, amber only "Ej ifyllt".
struct AllergierScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: AllergierPageSheet?
    @State private var width: CGFloat = 700
    private let m = Modules.module("allergier")
    @ScaledMetric(relativeTo: .subheadline) private var reactionWidth: CGFloat = 170
    @ScaledMetric(relativeTo: .subheadline) private var certaintyWidth: CGFloat = 170
    @ScaledMetric(relativeTo: .subheadline) private var cardWidth: CGFloat = 120

    private var filter: String { store.personFilter }
    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    /// The main column is narrower when the side column sits beside it.
    private var wide: Bool { (width - (macWide ? 314 : 0)) >= 560 && !typeSize.isAccessibilitySize }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func who(_ id: String) -> String { store.showsBoth ? store.name(of: id) : "" }
    private func titled(_ t: String, _ p: Person) -> String { store.showsBoth ? t + " · " + store.name(of: p.id) : t }

    var body: some View {
        let today = Day.today
        let active = AllergiRules.active(store.data, person: filter)
        let ended = AllergiRules.ended(store.data, person: filter)
        let pens = AllergiRules.pens(store.data, person: filter)
        let onCard = AllergiRules.onCard(store.data, person: filter)
        let missing = shownPeople.map { AllergiRules.notFilledCount(AllergiRules.card(store.data, person: $0.id)) }.reduce(0, +)
        let empty = active.isEmpty && ended.isEmpty && pens.isEmpty
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(count: active.count, onCard: onCard.count, missing: missing)
                MacColumns {
                    if !macWide { ForEach(shownPeople) { cardBox($0) } }
                    if empty { emptyCard }
                    ForEach(shownPeople) { p in
                        ForEach(AllergiRules.byType(store.data, person: p.id), id: \.type.key) { typeCard($0, person: p) }
                    }
                    if !macWide { penCard(pens, today: today) }
                    if !ended.isEmpty { endedCard(ended) }
                    if !macWide { PollenCard(); sourcesCard }
                } side: {
                    if macWide {
                        ForEach(shownPeople) { cardBox($0) }
                        penCard(pens, today: today)
                        PollenCard()
                        sourcesCard
                    }
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Allergier")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("allergier-screen")
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: AllergierPageSheet) -> some View {
        switch s {
        case .form(let e, let p): AllergiForm(existing: e, personID: p)
        case .pen(let e, let p): AllergiPenForm(existing: e, personID: p)
        case .plan(let p): AllergiPlanSheet(personID: p)
        case .cardEdit(let p): AllergiCardEditForm(personID: p)
        case .card(let p): NodkortView(personID: p)
        case .guide(let p): MedicalIDGuide(personID: p)
        }
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(count: Int, onCard: Int, missing: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(count)", word: "överkänsligheter", id: "allergier-tile-count")
            VaccinTile(value: "\(onCard)", word: "på nödkortet", id: "allergier-tile-card")
            // Amber means only "something is missing" — and only when something is.
            VaccinTile(value: "\(missing)", word: "ej ifyllt på nödkortet", tint: missing > 0 ? Look.missing(scheme) : .primary, id: "allergier-tile-missing")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .form(existing: nil, person: store.personForNew) } label: { topLabel("Lägg till överkänslighet", "plus") }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("allergier-add")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; showCard } }
            else { HStack(spacing: 8) { add; showCard }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    /// Outlined twin of the main button: one person opens the card at once, two people get a menu.
    @ViewBuilder private var showCard: some View {
        let label = topLabel("Visa nödkortet", "cross.case").foregroundStyle(m.ink(scheme))
            .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
            .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        if store.showsBoth {
            Menu {
                ForEach(store.data.livePeople) { p in Button(store.name(of: p.id)) { sheet = .card(person: p.id) } }
            } label: { label }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).accessibilityIdentifier("allergier-card")
        } else {
            Button { sheet = .card(person: store.activePersonID) } label: { label }
                .buttonStyle(.plain).accessibilityIdentifier("allergier-card")
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Nödkort box

    private func cardBox(_ p: Person) -> some View {
        let c = AllergiRules.card(store.data, person: p.id)
        let state = AllergiRules.medicalIDState(store.data, person: p.id)
        let idLine = AllergiRules.medicalIDLine(state)
        return VaccinCard(module: m, symbol: "cross.case", title: "Nödkort · " + store.name(of: p.id), titleID: "allergier-cardbox-\(p.id)") {
            VStack(alignment: .leading, spacing: 4) {
                // A short reading of the card: the name of each thing with its value right beside it. The whole card is one click away.
                ForEach(Array(boxRows(c).enumerated()), id: \.offset) { _, r in
                    (Text(verbatim: r.0 + "  ").font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                     + Text(verbatim: r.1.isEmpty ? EmergencyCard.notFilled : r.1).font(.subheadline).foregroundStyle(r.1.isEmpty ? .secondary : .primary))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(p.cardOpen ? "Öppnas utan att låsa upp appen" : "Öppnas bara när appen är upplåst").font(.footnote).foregroundStyle(.secondary)
                switch state {
                case .inLine: MarkLabel(mark: .done, word: idLine)
                case .changed: MarkLabel(mark: .due, word: idLine)
                case .never:
                    if c.isBlank { Text(verbatim: idLine).font(.footnote).foregroundStyle(.secondary) } else { MarkLabel(mark: .due, word: idLine) }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { cardButtons(p) }
                    VStack(alignment: .leading, spacing: 6) { cardButtons(p) }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
        }
    }

    private func boxRows(_ c: EmergencyCard) -> [(String, String)] {
        var allergies = c.allergies.map { ($0.anaphylaxis ? "Anafylaxi: " : "") + $0.substance }
        if c.noKnownDrugAllergies { allergies.append(EmergencyCard.noDrugAllergies) }
        var rows: [(String, String)] = [("Överkänslighet", allergies.joined(separator: ", "))]
        if !c.pens.isEmpty { rows.append(("Adrenalinpenna", "Ja" + (c.hasPlan ? " · åtgärdsplan finns" : ""))) }
        rows.append(("Tillstånd", c.conditions))
        if !c.thinners.isEmpty { rows.append((AllergiRules.thinnerHeading, c.thinners.map(\.text).joined(separator: ", "))) }
        rows.append(("Läkemedel", (c.thinners + c.otherMedicines).isEmpty ? "" : c.otherMedicines.isEmpty ? "inga fler" : c.otherMedicines.map(\.text).joined(separator: ", ")))
        rows.append(("Implantat", c.implants))
        rows.append(("Nödkontakter", c.contacts.map(\.name).joined(separator: ", ")))
        return rows
    }

    @ViewBuilder private func cardButtons(_ p: Person) -> some View {
        SmallButton(word: "Ändra nödkortet", module: m, symbol: "pencil") { sheet = .cardEdit(person: p.id) }
            .accessibilityIdentifier(store.showsBoth ? "allergier-card-edit-\(p.id)" : "allergier-card-edit")
        SmallButton(word: "Medicinskt ID", module: m, symbol: "heart.text.square") { sheet = .guide(person: p.id) }
            .accessibilityIdentifier(store.showsBoth ? "allergier-medicalid-\(p.id)" : "allergier-medicalid")
        SmallButton(word: "Visa", module: m, symbol: "eye") { sheet = .card(person: p.id) }
            .accessibilityIdentifier(store.showsBoth ? "allergier-card-show-\(p.id)" : "allergier-card-show")
    }

    // MARK: Empty page

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Lägg till din första överkänslighet").font(.headline)
            Text("Allergi, intolerans och biverkning hålls isär. Det viktigaste hamnar på nödkortet.").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
        .accessibilityIdentifier("allergier-empty")
    }

    // MARK: One card per type

    private func typeCard(_ g: (type: AllergyType, items: [Allergy]), person p: Person) -> some View {
        VaccinCard(module: m, symbol: "allergens", title: titled("\(g.type.plural) · \(g.items.count)", p), trailing: g.type.about, titleID: "allergier-type-\(g.type.key)") {
            VStack(spacing: 0) {
                if wide {
                    HStack(spacing: 10) {
                        Text("Ämne").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Reaktion").frame(width: reactionWidth, alignment: .leading)
                        Text("Visshet").frame(width: certaintyWidth, alignment: .leading)
                        Text("Nödkort").frame(width: cardWidth, alignment: .leading)
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                ForEach(g.items) { row($0) }
            }
        }
    }

    private func reactionView(_ a: Allergy) -> some View {
        let r = AllergiRules.reactionText(a)
        return Group {
            if r.isEmpty { Text(verbatim: "—") }
            else if a.anaphylaxis {
                // Bold, not red: the word is care's, the app only shows it.
                let rest = String(r.dropFirst("Anafylaxi".count))
                Text("\(Text(verbatim: "Anafylaxi").bold())\(Text(verbatim: rest))")
            } else { Text(verbatim: r) }
        }
        .font(.subheadline).multilineTextAlignment(.leading)
    }

    private func row(_ a: Allergy) -> some View {
        let cat = AllergyCategory.of(a.category)
        let by = who(a.meta.personID)
        let titleBlock = VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: AllergiRules.title(a)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
            HStack(spacing: 6) {
                Label(cat.word, systemImage: cat.symbol)
                if !by.isEmpty { Text(verbatim: "· " + by) }
            }
            .font(.footnote).foregroundStyle(.secondary).labelStyle(.titleAndIcon)
        }
        let onCard = Group { if a.onCard { MarkLabel(mark: .onCard) } else { Text(verbatim: "—").font(.subheadline) } }
        return CardLine {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Button { sheet = .form(existing: a, person: a.meta.personID) } label: {
                    Group {
                        if wide {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                titleBlock.frame(maxWidth: .infinity, alignment: .leading)
                                reactionView(a).frame(width: reactionWidth, alignment: .leading)
                                Text(verbatim: AllergiRules.certaintyLine(a)).font(.subheadline).frame(width: certaintyWidth, alignment: .leading)
                                onCard.frame(width: cardWidth, alignment: .leading)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                titleBlock
                                if !a.reaction.isEmpty || a.anaphylaxis { reactionView(a) }
                                Text(verbatim: AllergiRules.certaintyLine(a)).font(.footnote).foregroundStyle(.secondary)
                                if a.onCard { onCard }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("allergier-row-\(a.id)")
                .contextMenu { Button("Ändra") { sheet = .form(existing: a, person: a.meta.personID) } }
                if !a.paperIDs.isEmpty { PaperCount(paperIDs: a.paperIDs) }
            }
        }
    }

    // MARK: Adrenalinpenna

    private func penCard(_ pens: [RescuePen], today: String) -> some View {
        VaccinCard(module: m, symbol: "syringe", title: "Adrenalinpenna · \(pens.count)", titleID: "allergier-pens") {
            VStack(alignment: .leading, spacing: 0) {
                if pens.isEmpty {
                    Text("Ingen adrenalinpenna inskriven.").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 8)
                }
                ForEach(pens) { penRow($0, today: today) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { penButtons }
                    VStack(alignment: .leading, spacing: 6) { penButtons }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                ForEach(shownPeople.filter(hasPlan)) { planBlock($0) }
            }
        }
    }

    private func hasPlan(_ p: Person) -> Bool {
        !RichNote.plain(p.allergyPlan).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !p.allergyPlanPaperIDs.isEmpty
    }

    @ViewBuilder private var penButtons: some View {
        SmallButton(word: "Lägg till penna", module: m, symbol: "plus") { sheet = .pen(existing: nil, person: store.personForNew) }
            .accessibilityIdentifier("allergier-add-pen")
        ForEach(shownPeople) { p in
            SmallButton(word: store.showsBoth ? "Läkarens plan · " + store.name(of: p.id) : "Läkarens plan", module: m, symbol: "doc.text") { sheet = .plan(person: p.id) }
                .accessibilityIdentifier(store.showsBoth ? "allergier-plan-\(p.id)" : "allergier-plan")
        }
    }

    private func penRow(_ pen: RescuePen, today: String) -> some View {
        let status = AllergiRules.status(pen, today: today)
        let expiry = AllergiRules.expiryText(pen, today: today)
        let name = Text(verbatim: AllergiRules.penLine(pen)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
        let statusView = Group {
            switch status {
            case .expired: MarkLabel(mark: .overdue, word: expiry)
            case .soon: MarkLabel(mark: .due, word: expiry)
            case .unknown: MissingChip(word: expiry)
            case .good: Text(verbatim: expiry).font(.footnote).foregroundStyle(.secondary)
            }
        }
        return CardLine {
            Button { sheet = .pen(existing: pen, person: pen.meta.personID) } label: {
                ViewThatFits(in: .horizontal) {
                    // The date stands right beside the name, never far right.
                    HStack(alignment: .firstTextBaseline, spacing: 8) { name; statusView; Spacer(minLength: 0) }
                    VStack(alignment: .leading, spacing: 2) { name; statusView }
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("allergier-pen-\(pen.id)")
        }
    }

    private func planBlock(_ p: Person) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            Text(store.showsBoth ? "Läkarens plan, avskriven från pappret · " + store.name(of: p.id) : "Läkarens plan, avskriven från pappret")
                .font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
            if !RichNote.plain(p.allergyPlan).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                RichNoteView(text: p.allergyPlan, module: m, context: "Allergier · Läkarens plan") { new in
                    var q = p; q.allergyPlan = new; store.put(q, in: \.people)
                }
            }
            if !p.allergyPlanPaperIDs.isEmpty { PaperCount(paperIDs: p.allergyPlanPaperIDs) }
        }
        .padding(.horizontal, 12).padding(.bottom, 8)
        .accessibilityIdentifier("allergier-plan-text-\(p.id)")
    }

    // MARK: Tidigare

    private func endedCard(_ list: [Allergy]) -> some View {
        VaccinCard(module: m, symbol: "clock.arrow.circlepath", title: "Tidigare, gäller inte längre · \(list.count)", titleID: "allergier-ended") {
            VStack(spacing: 0) {
                ForEach(list) { a in
                    CardLine {
                        Button { sheet = .form(existing: a, person: a.meta.personID) } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: AllergiRules.title(a)).font(.subheadline.weight(.semibold))
                                let line = [who(a.meta.personID), AllergyType.of(a.type).word, "sedan " + Day.shown(a.endedDay), a.endedWhy.trimmingCharacters(in: .whitespaces)]
                                    .filter { !$0.isEmpty }.joined(separator: " · ")
                                Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("allergier-ended-\(a.id)")
                        .contextMenu { Button("Ändra") { sheet = .form(existing: a, person: a.meta.personID) } }
                    }
                }
            }
        }
    }

    // MARK: Källor

    private var sourcesCard: some View {
        VaccinCard(module: m, symbol: "book.pages", title: "Källor och hjälp", titleID: "allergier-sources") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(AllergiRules.sources) { s in
                    CardLine {
                        VStack(alignment: .leading, spacing: 1) {
                            if let url = URL(string: s.url) {
                                Link(destination: url) { Text(verbatim: s.name).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading) }
                                    .tint(m.ink(scheme)).accessibilityIdentifier("allergier-source-\(s.key)")
                            } else { Text(verbatim: s.name).font(.subheadline.weight(.semibold)) }
                            let line = [s.what, s.checked.isEmpty ? "" : "kontrollerad " + s.checked].filter { !$0.isEmpty }.joined(separator: " · ")
                            if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Vården har sin egen uppmärksamhetssignal i journalen. Det här är din egen anteckning.")
                    Text("Appen jämför aldrig en överkänslighet med dina läkemedel. Fråga vården eller apoteket.")
                }
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum AllergierPageSheet: Identifiable {
    case form(existing: Allergy?, person: String)
    case pen(existing: RescuePen?, person: String)
    case plan(person: String)
    case cardEdit(person: String)
    case card(person: String)
    case guide(person: String)
    var id: String {
        switch self {
        case .form(let e, let p): return "form-\(e?.id ?? "new")-\(p)"
        case .pen(let e, let p): return "pen-\(e?.id ?? "new")-\(p)"
        case .plan(let p): return "plan-\(p)"
        case .cardEdit(let p): return "cardEdit-\(p)"
        case .card(let p): return "card-\(p)"
        case .guide(let p): return "guide-\(p)"
        }
    }
}

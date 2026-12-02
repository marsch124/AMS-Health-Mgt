import SwiftUI
import HealthCore

/// Kostnader (0.10): every cost the app knows in one place, and the two high-cost protections — ungefär.
/// 🚨 The app only adds up what is written down; the region counts what really applies. Never "you will get back", never a promise of a frikort.
struct KostnaderScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: KostnaderSheet?
    @State private var width: CGFloat = 700
    @State private var chosen: Set<String> = []
    @State private var showAll = false
    @State private var dropping = false
    @ObservedObject private var inbox = KvittoInbox.shared
    private let m = Modules.module("kostnader")
    private let facts = KostnaderFacts.shared
    private let shownAtFirst = 12
    @ScaledMetric(relativeTo: .subheadline) private var typeWidth: CGFloat = 112
    @ScaledMetric(relativeTo: .subheadline) private var countsWidth: CGFloat = 92
    @ScaledMetric(relativeTo: .subheadline) private var amountWidth: CGFloat = 84
    @ScaledMetric(relativeTo: .subheadline) private var paperWidth: CGFloat = 40
    @ScaledMetric(relativeTo: .subheadline) private var yearColumn: CGFloat = 72

    private var filter: String { store.personFilter }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func who(_ id: String) -> String { store.showsBoth ? store.name(of: id) : "" }

    var body: some View {
        let today = Day.today
        let items = KostnaderRules.items(store.data, person: filter, today: today)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(items, today: today)
                MacColumns {
                    if items.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Inga kostnader ännu").font(.headline)
                            Text("Skriv in ett apoteksköp eller en kostnad. Kostnader för besök kommer hit när du skrivit ett belopp på besöket.").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                        .accessibilityIdentifier("kostnader-empty")
                    }
                    if !macWide { ceilingCards(today: today) }
                    if !items.isEmpty {
                        yearsCard(KostnaderRules.years(items))
                        allCard(items)
                    }
                    if !macWide { factsCard }
                } side: {
                    if macWide { ceilingCards(today: today); factsCard }
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Kostnader")
        .sheet(item: $sheet) { sheetView($0) }
        // 0.11: a receipt dropped on the page is "Läs kvitto"; one opened into the app from Mail arrives through the inbox.
        .onDrop(of: [.fileURL, .pdf, .image], isTargeted: $dropping) { providers in
            Task { let files = await KvittoFiles.read(providers: providers); if !files.isEmpty { sheet = .kvitto(KvittoBatch(files: files)) } }
            return true
        }
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: Look.corner).stroke(m.ink(scheme), style: StrokeStyle(lineWidth: 3, dash: [8]))
                    .overlay(Label("Släpp kvittot för att läsa det", systemImage: Mark.fromReceipt.symbol).font(.headline).foregroundStyle(m.ink(scheme)))
                    .padding(8).allowsHitTesting(false)
            }
        }
        .onAppear { ImportEngine.shared.attach(store); if let b = inbox.take() { sheet = .kvitto(b) } }
        .onChange(of: inbox.pending?.id) { _, _ in if let b = inbox.take() { sheet = .kvitto(b) } }
        .accessibilityIdentifier("kostnader-screen")
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: KostnaderSheet) -> some View {
        let visitModule = Modules.module("tidslinje")
        switch s {
        case .payment(let existing, let person, let kind): PaymentForm(existing: existing, personID: person, newKind: kind)
        case .visit(let id):
            TidslinjeDetailView(entryID: id, module: visitModule) { e in
                sheet = nil
                Task { try? await Task.sleep(nanoseconds: 400_000_000); sheet = .editVisit(e) }
            }
        case .editVisit(let e): TidslinjeEditView(entry: e, module: visitModule).visaSheetFrame()
        case .reimbursement: ReimbursementView()
        case .kvitto(let b): KvittoReview(batch: b)
        }
    }

    // MARK: Tiles and buttons

    private func left(_ kind: CeilingKind, today: String) -> String {
        if store.showsBoth {
            return shownPeople.map { Sv.text(KostnaderRules.left(KostnaderRules.items(store.data, person: $0.id, today: today), kind: kind, today: today).rounded(), decimals: 0) }.joined(separator: " · ")
        }
        return Sv.text(KostnaderRules.left(KostnaderRules.items(store.data, person: filter, today: today), kind: kind, today: today).rounded(), decimals: 0)
    }

    @ViewBuilder private func topRow(_ items: [CostItem], today: String) -> some View {
        let last12 = KostnaderRules.total(KostnaderRules.last12Months(items, today: today))
        let tiles = ArendeTileRow {
            VaccinTile(value: Sv.text(last12.rounded(), decimals: 0), word: "kr senaste 12 månaderna", id: "kostnader-tile-12m")
            VaccinTile(value: left(.vard, today: today), word: "kvar till frikort, vård", id: "kostnader-tile-vard")
            VaccinTile(value: left(.lakemedel, today: today), word: "kvar till frikort, läkemedel", id: "kostnader-tile-lakemedel")
        }
        .fixedSize(horizontal: false, vertical: true)
        let newPayment = Button { sheet = .payment(existing: nil, person: "", kind: "apotek") } label: {
            Label("Nytt apoteksköp", systemImage: "plus").lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(MainButtonStyle(module: m))
        .keyboardShortcut("n", modifiers: .command)
        .accessibilityIdentifier("kostnader-new-payment")
        let readReceipt = KvittoPickButton(module: m, id: "kostnader-read-receipt", style: .outlined) { files in
            sheet = .kvitto(KvittoBatch(files: files.map { KvittoFile(bytes: $0.bytes, ext: $0.ext) }))
        }.frame(minHeight: 44)
        // "Ny kostnad" (a cost that is not a pharmacy purchase) is the small button under the two main ones.
        let newCost = SmallButton(word: "Ny kostnad", module: m, symbol: "plus.circle") { sheet = .payment(existing: nil, person: "", kind: "annat") }
            .frame(minHeight: 44).accessibilityIdentifier("kostnader-new-cost")
        VStack(spacing: 8) {
            tiles
            ArendeTwinButtons { newPayment } b: { readReceipt }.fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                newCost
                SmallButton(word: "Kvitton för ersättning", module: m, symbol: "doc.richtext") { sheet = .reimbursement }.accessibilityIdentifier("kostnader-reimbursement")
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Ceilings

    @ViewBuilder private func ceilingCards(today: String) -> some View {
        ceilingCard(.vard, symbol: "stethoscope", factKey: "vard", today: today)
        ceilingCard(.lakemedel, symbol: "pills", factKey: "lakemedel", today: today)
    }

    private func ceilingCard(_ kind: CeilingKind, symbol: String, factKey: String, today: String) -> some View {
        VaccinCard(module: m, symbol: symbol, title: kind.title + " — " + KostnaderRules.approx, titleID: "kostnader-ceiling-\(kind.rawValue)") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(shownPeople) { p in
                    let items = KostnaderRules.items(store.data, person: p.id, today: today)
                    let period = KostnaderRules.current(items, kind: kind, today: today)
                    CardLine {
                        VStack(alignment: .leading, spacing: 4) {
                            if store.showsBoth { Text(verbatim: store.name(of: p.id)).font(.footnote).foregroundStyle(.secondary) }
                            Text(verbatim: KostnaderRules.ceilingLine(items, kind: kind, today: today)).font(.subheadline)
                                .accessibilityIdentifier("kostnader-ceiling-line-\(kind.rawValue)-\(p.id)")
                            if let period {
                                bar(period.progress)
                                Text(verbatim: periodDays(period, today: today)).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                CardLine {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(KostnaderRules.regionCounts).font(.footnote).foregroundStyle(.secondary)
                        if let f = facts.fact(factKey), let url = URL(string: f.url) {
                            PartLink(destination: url) { Label(f.sourceName, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading) }
                                .font(.footnote).tint(m.ink(scheme)).frame(minHeight: 32).accessibilityIdentifier("kostnader-source-\(kind.rawValue)")
                        }
                    }
                }
            }
        }
    }

    private func bar(_ progress: Double) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.10))
                Capsule().fill(m.ink(scheme)).frame(width: max(6, g.size.width * progress))
            }
        }
        .frame(height: 6).accessibilityHidden(true)
    }

    /// "Perioden har 212 dagar kvar" / "Perioden slutar idag" / "Frikort i 150 dagar till".
    private func periodDays(_ p: CeilingPeriod, today: String) -> String {
        let n = max(0, SeriesDay.number(p.end).map { e in SeriesDay.number(today).map { e - $0 } ?? 0 } ?? 0)
        let word = n == 0 ? "Perioden slutar idag" : n == 1 ? "1 dag kvar av perioden" : "\(n) dagar kvar av perioden"
        return word
    }

    // MARK: Year by year

    private func yearsCard(_ years: [CostYear]) -> some View {
        let cats = CostCategory.all.filter { c in years.contains { $0.byCategory.contains { $0.category == c } } }
        // Columns per category only where the main column has room for them (Mac, wide window).
        let columns = macWide && !cats.isEmpty && (width - 32 - 312 - 24) >= 230 + CGFloat(cats.count) * (yearColumn + 8)
        return VaccinCard(module: m, symbol: "calendar", title: "År för år", titleID: "kostnader-years") {
            VStack(spacing: 0) {
                if columns {
                    HStack(spacing: 8) {
                        Text("").frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(cats) { c in Text(c.word).lineLimit(1).minimumScaleFactor(0.7).frame(width: yearColumn, alignment: .trailing) }
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                ForEach(years, id: \.year) { y in
                    CardLine {
                        if columns {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: y.heading).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                                ForEach(cats) { c in
                                    let a = y.byCategory.first { $0.category == c }?.amount
                                    Text(verbatim: a.map { Sv.kronor($0) } ?? "—").font(.footnote).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).frame(width: yearColumn, alignment: .trailing)
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: y.heading).font(.subheadline)
                                Text(verbatim: y.byCategory.map { $0.category.word + " " + Sv.kronor($0.amount) }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityIdentifier("kostnader-year-\(y.year)")
                }
            }
        }
    }

    // MARK: All costs

    private func allCard(_ all: [CostItem]) -> some View {
        let cats = CostCategory.all.filter { c in all.contains { $0.category == c } }
        let list = KostnaderRules.filter(all, categories: chosen)
        return VaccinCard(module: m, symbol: "list.bullet", title: "Alla kostnader · \(list.count)", titleID: "kostnader-all") {
            VStack(spacing: 0) {
                if cats.count > 1 {
                    ChipFlow(spacing: 6) { ForEach(cats) { chip($0) } }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 6)
                    Divider()
                }
                if wide {
                    HStack(spacing: 10) {
                        DayText(day: "0000-00-00").hidden().overlay(alignment: .leading) { Text("Datum") }
                        Text("Vad").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Typ").frame(width: typeWidth, alignment: .leading)
                        Text("Räknas").frame(width: countsWidth, alignment: .leading)
                        Text("Belopp").frame(width: amountWidth, alignment: .trailing)
                        Text("").frame(width: paperWidth)
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                if list.isEmpty { CardLine { Text("Inga kostnader av den typen.").font(.subheadline).foregroundStyle(.secondary) } }
                ForEach(showAll ? list : Array(list.prefix(shownAtFirst)), id: \.id) { row($0) }
                if list.count > shownAtFirst {
                    MoreButton(word: showAll ? "Visa färre" : "Visa alla \(list.count)", open: showAll) { showAll.toggle() }.accessibilityIdentifier("kostnader-all-more")
                }
            }
        }
    }

    private func chip(_ c: CostCategory) -> some View {
        let on = chosen.contains(c.key)
        return Button { if on { chosen.remove(c.key) } else { chosen.insert(c.key) } } label: {
            Label(c.word, systemImage: on ? "checkmark" : c.symbol).font(.footnote.weight(.semibold)).lineLimit(1)
                .foregroundStyle(on ? Color.white : m.ink(scheme))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(on ? m.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(m.ink(scheme)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain).fixedSize().accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("kostnader-chip-\(c.key)")
    }

    private func open(_ i: CostItem) {
        switch i.source {
        case .visit: sheet = .visit(i.recordID)
        case .payment: if let p = store.data.payments.first(where: { $0.id == i.recordID && !$0.isRemoved }) { sheet = .payment(existing: p, person: p.meta.personID, kind: p.kind) }
        case .dose: break
        }
    }

    private func row(_ i: CostItem) -> some View {
        let caption = [who(i.personID), i.who].filter { !$0.isEmpty }.joined(separator: " · ")
        let counts: AnyView = i.counter != nil ? AnyView(MarkLabel(mark: .counts)) : AnyView(Text("—").font(.subheadline))
        let content = Group {
            if wide {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    DayText(day: i.day)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: i.title).font(.subheadline).multilineTextAlignment(.leading)
                        if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Label(i.category.word, systemImage: i.category.symbol).font(.footnote).frame(width: typeWidth, alignment: .leading)
                    counts.frame(width: countsWidth, alignment: .leading)
                    Text(verbatim: Self.kr(i.amount)).font(.subheadline).monospacedDigit().frame(width: amountWidth, alignment: .trailing)
                    Group { if i.paperCount > 0 { Label("\(i.paperCount)", systemImage: Mark.original.symbol).font(.footnote) } else { Text(" ") } }.frame(width: paperWidth, alignment: .trailing)
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        DayText(day: i.day)
                        Spacer(minLength: 4)
                        Text(verbatim: Self.kr(i.amount)).font(.subheadline.weight(.semibold)).monospacedDigit()
                    }
                    Text(verbatim: i.title).font(.subheadline).multilineTextAlignment(.leading)
                    if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
                    HStack(spacing: 10) {
                        Label(i.category.word, systemImage: i.category.symbol).font(.footnote).foregroundStyle(.secondary)
                        if i.counter != nil { MarkLabel(mark: .counts) }
                        if i.paperCount > 0 { Label("\(i.paperCount)", systemImage: Mark.original.symbol).font(.footnote) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        return CardLine {
            if i.source == .dose {
                content.accessibilityIdentifier("kostnader-row-\(i.recordID)")
            } else {
                Button { open(i) } label: { content.contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityIdentifier("kostnader-row-\(i.recordID)")
                    .contextMenu {
                        if i.source == .payment {
                            Button("Ändra") { open(i) }
                            Button("Ta bort", role: .destructive) { store.remove(i.recordID, in: \.payments, undoWord: "Köpet") }
                        }
                    }
            }
        }
    }

    // MARK: How the protections work

    private var factsCard: some View {
        VaccinCard(module: m, symbol: "book.pages", title: "Så fungerar skydden", titleID: "kostnader-facts") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(facts.facts) { f in
                    CardLine {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(f.title).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                            Text(f.text).font(.subheadline)
                            if let url = URL(string: f.url) {
                                PartLink(destination: url) { Label(f.sourceName, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading) }
                                    .font(.subheadline).tint(m.ink(scheme)).frame(minHeight: 32).accessibilityIdentifier("kostnader-fact-\(f.key)")
                            }
                            Text(f.sourceLine).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                CardLine {
                    Text(facts.checked.isEmpty ? KostnaderRules.regionCounts : "Kontrollerat \(facts.checked). " + KostnaderRules.regionCounts).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    /// "189,50 kr" when the amount has öre, else "1 200 kr".
    static func kr(_ v: Double) -> String { v == v.rounded() ? Sv.kronor(v) : Sv.text(v, decimals: 2) + " kr" }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum KostnaderSheet: Identifiable {
    case payment(existing: Payment?, person: String, kind: String)
    case visit(String)
    case editVisit(TimelineEntry)
    case reimbursement
    /// 0.11: receipts being read (picked, dropped or opened into the app).
    case kvitto(KvittoBatch)
    var id: String {
        switch self {
        case .payment(let e, let p, let k): return "payment-\(e?.id ?? "new")-\(p)-\(k)"
        case .visit(let i): return "visit-\(i)"
        case .editVisit(let e): return "edit-\(e.id)"
        case .reimbursement: return "reimbursement"
        case .kvitto(let b): return "kvitto-\(b.id)"
        }
    }
}

import SwiftUI
import HealthCore

/// Läkemedel: ONE list for prescription medicines, pharmacy medicines, herbal products and supplements.
/// Tiles and the main button, then cards: "Idag" (what is due and what was done), "Används nu", "Recept", "Används inte nu",
/// "Källor och hjälp". 🚨 The app informs: it never says a medicine is safe, never checks clashes, never suggests starting or stopping.
struct LakemedelScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: MedicineEdit?
    /// The item open beside the list on the wide Mac (0.7.2).
    @State private var macPicked: AnyHashable?
    @State private var skipping: SkipTarget?
    @State private var showAllStopped = false
    @State private var width: CGFloat = 700
    private let m = Modules.module("lakemedel")
    private let facts = LakemedelFacts.shared
    private static let shownAtFirst = 15
    private static let columnWidth: CGFloat = 200

    private var today: String { Day.today }
    private var filter: String { store.personFilter }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func medicine(_ id: String) -> Medicine? { store.data.medicines.first { $0.id == id && !$0.isRemoved } }

    var body: some View {
        let inUse = LakemedelRules.inUse(store.data, person: filter)
        let stopped = LakemedelRules.stopped(store.data, person: filter)
        MacSplit(picked: $macPicked, hint: "Klicka på ett läkemedel till vänster. Här visas då dos, tider, recept och historik.",
                 available: (inUse + stopped).map { AnyHashable(LakemedelRoute(medicineID: $0.id)) }) {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(inUse)
                if let problem = store.medicineReminderProblem { Text(problem).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("lakemedel-reminder-problem") }
                if inUse.isEmpty && stopped.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lägg till ditt första läkemedel").font(.headline)
                        Text("Läkemedel, receptfria medel, växtbaserade produkter och kosttillskott — allt i en lista.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                    .accessibilityIdentifier("lakemedel-empty")
                } else {
                    todayCard
                    if !inUse.isEmpty { inUseCard(inUse) }
                    receptCard
                    if !stopped.isEmpty { stoppedCard(stopped) }
                }
                sourcesCard
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        } detail: { picked in
            if let r = picked.base as? LakemedelRoute { LakemedelDetailView(medicineID: r.medicineID).partColoured("lakemedel") }
        }
        .navigationTitle("Läkemedel")
        .navigationDestination(for: LakemedelRoute.self) { LakemedelDetailView(medicineID: $0.medicineID).partColoured("lakemedel") }
        .sheet(item: $editing) { LakemedelForm(existing: $0.medicine) }
        .sheet(item: $skipping) { t in
            if let med = medicine(t.medicineID) { LakemedelSkipSheet(medicine: med, slot: t.slot, day: t.day) }
        }
        .accessibilityIdentifier("lakemedel-screen")
    }

    // MARK: Tiles and the main button

    @ViewBuilder private func topRow(_ inUse: [Medicine]) -> some View {
        let left = LakemedelRules.leftToday(store.data, person: filter, today: today)
        let soon = LakemedelRules.prescriptionsSoon(store.data, person: filter, today: today).count
        // Neutral colour: nothing here is "missing", so no amber, and nothing is overdue, so no red.
        let tiles = TileBand {
            VaccinTile(value: "\(inUse.count)", word: "används nu", id: "lakemedel-tile-inuse")
            VaccinTile(value: "\(left)", word: "kvar att ta idag", id: "lakemedel-tile-left")
            VaccinTile(value: "\(soon)", word: "recept går ut snart", id: "lakemedel-tile-rx")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { editing = MedicineEdit(medicine: nil) } label: { Label("Lägg till läkemedel", systemImage: "plus").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: m))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("lakemedel-add")
        if wide { HStack(spacing: 8) { tiles; add.frame(width: 220) } } else { VStack(spacing: 8) { tiles; add } }
    }

    // MARK: Idag

    @ViewBuilder private var todayCard: some View {
        let lines = LakemedelRules.dueToday(store.data, person: filter, today: today)
        let asNeeded = LakemedelRules.asNeededToday(store.data, person: filter, today: today)
        if !lines.isEmpty || !asNeeded.isEmpty {
            VaccinCard(module: m, symbol: "sun.max", title: "Idag", titleID: "lakemedel-today") {
                VStack(spacing: 0) {
                    ForEach(lines) { line in
                        if let med = medicine(line.medicineID) {
                            DueRow(line: line, medicine: med, wide: wide, module: m, showName: store.showsBoth ? store.name(of: line.personID) : "",
                                   tick: { status in tick(line, med, status) }, skip: { skipping = SkipTarget(line: line) }, undo: { store.remove(line.id, in: \.intakes) })
                        }
                    }
                    ForEach(asNeeded) { a in
                        if let med = medicine(a.medicineID) {
                            AsNeededRow(line: a, medicine: med, wide: wide, module: m, showName: store.showsBoth ? store.name(of: a.personID) : "",
                                        now: { tickNow(med) }, undoLast: { if let last = a.today.last { store.remove(last.id, in: \.intakes) } })
                        }
                    }
                }
            }
        }
    }

    private func tick(_ line: DueLine, _ med: Medicine, _ status: String) {
        store.put(LakemedelRules.makeIntake(medicine: med, slot: line.slot, day: line.day, status: status, by: store.operatorName), in: \.intakes)
    }
    /// Each press of "Tagit nu" is one intake with the time.
    private func tickNow(_ med: Medicine) {
        let now = Date()
        store.put(LakemedelRules.makeIntake(medicine: med, slot: LakemedelRules.asNeededSlot(at: now), day: Day.text(now), status: "tagit", now: now, by: store.operatorName), in: \.intakes)
    }

    // MARK: Används nu

    private func inUseCard(_ list: [Medicine]) -> some View {
        VaccinCard(module: m, symbol: "pills", title: "Används nu · \(list.count)", titleID: "lakemedel-inuse") {
            VStack(spacing: 0) {
                if wide {
                    HStack(spacing: 10) {
                        Text("Läkemedel").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Dos och tid").frame(width: Self.columnWidth, alignment: .leading)
                        Text("Sort och recept").frame(width: Self.columnWidth, alignment: .leading)
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                ForEach(list) { med in inUseRow(med) }
            }
        }
    }

    private func inUseRow(_ med: Medicine) -> some View {
        let moments = LakemedelRules.momentsText(med)
        let dose = med.dosage.trimmingCharacters(in: .whitespacesAndNewlines)
        let rx = LakemedelRules.prescriptionLine(med)
        let kind = MedicineKind.word(med.kind)
        let who = store.showsBoth ? store.name(of: med.meta.personID) : ""
        let nameBlock = PickLink(value: LakemedelRoute(medicineID: med.id)) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: LakemedelRules.title(med)).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme)).multilineTextAlignment(.leading)
                if !who.isEmpty { Text(verbatim: who).font(.footnote).foregroundStyle(.secondary) }
                if !med.reason.isEmpty { Text(verbatim: med.reason).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("lakemedel-row-\(med.id)")
        let doseBlock = VStack(alignment: .leading, spacing: 1) {
            if !dose.isEmpty { Text(verbatim: "Dos: " + dose).font(.subheadline) }
            if !moments.isEmpty { Text(verbatim: moments).font(.footnote).foregroundStyle(.secondary) }
        }
        let sortBlock = VStack(alignment: .leading, spacing: 1) {
            if !kind.isEmpty { Text(verbatim: kind).font(.subheadline) }
            if !rx.isEmpty { Text(verbatim: rx).font(.footnote).foregroundStyle(.secondary) }
        }
        return VStack(spacing: 0) {
            Group {
                if wide {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        nameBlock.frame(maxWidth: .infinity, alignment: .leading)
                        // An empty column still holds its width, so the others do not shift.
                        if dose.isEmpty && moments.isEmpty { Color.clear.frame(width: Self.columnWidth, height: 1) } else { doseBlock.frame(width: Self.columnWidth, alignment: .leading) }
                        if kind.isEmpty && rx.isEmpty { Color.clear.frame(width: Self.columnWidth, height: 1) } else { sortBlock.frame(width: Self.columnWidth, alignment: .leading) }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 3) { nameBlock; doseBlock; sortBlock }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            Divider()
        }
    }

    // MARK: Recept

    private var receptCard: some View {
        let f = facts.fact("recept1177")
        let g = facts.fact("giltighet")
        return VaccinCard(module: m, symbol: "doc.text", title: "Recept", titleID: "lakemedel-recept") {
            VStack(alignment: .leading, spacing: 0) {
                CardLine {
                    VStack(alignment: .leading, spacing: 4) {
                        if let f {
                            Text(f.text).font(.subheadline).foregroundStyle(.secondary)
                            if let url = URL(string: f.url) {
                                PartLink(destination: url) { Label(f.title, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading) }
                                    .font(.subheadline).tint(m.ink(scheme)).accessibilityIdentifier("lakemedel-1177-link")
                            }
                            Text(f.sourceLine).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if let g {
                    CardLine {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(g.text).font(.subheadline)
                            Text(g.sourceLine).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                ForEach(shownPeople) { p in
                    CardLine {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: (shownPeople.count > 1 ? (p.name.components(separatedBy: " ").first ?? p.name) + ": " : "")
                                 + "Jämförd med 1177 eller apoteket: " + (p.medicineListCheckedDay.isEmpty ? "aldrig" : Day.shown(p.medicineListCheckedDay)))
                                .font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityIdentifier("lakemedel-checked-text-\(p.id)")
                            SmallButton(word: "Jämfört idag", module: m, symbol: "checklist.checked") { var q = p; q.medicineListCheckedDay = Day.today; store.put(q, in: \.people) }
                                .accessibilityIdentifier("lakemedel-checked-\(p.id)")
                        }
                    }
                }
            }
        }
    }

    // MARK: Används inte nu

    private func stoppedCard(_ list: [Medicine]) -> some View {
        VaccinCard(module: m, symbol: "archivebox", title: "Används inte nu · \(list.count)", titleID: "lakemedel-stopped") {
            VStack(spacing: 0) {
                ForEach(showAllStopped ? list : Array(list.prefix(Self.shownAtFirst))) { med in
                    CardLine {
                        PickLink(value: LakemedelRoute(medicineID: med.id)) {
                            DoseLine(wide: wide, day: "", dateText: Visa.period(med.startDay, med.endDay).isEmpty ? "Utan datum" : Visa.period(med.startDay, med.endDay),
                                     main: Text(verbatim: LakemedelRules.title(med)), caption: store.showsBoth ? store.name(of: med.meta.personID) : "",
                                     dw: 190, tw: med.stopReason.isEmpty ? 0 : 220, lw: 0,
                                     third: { if !med.stopReason.isEmpty { Text(verbatim: med.stopReason).font(.footnote).foregroundStyle(.secondary) } }, last: { EmptyView() })
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("lakemedel-stopped-\(med.id)")
                    }
                }
                if list.count > Self.shownAtFirst {
                    MoreButton(word: showAllStopped ? "Visa färre" : "Visa alla \(list.count)", open: showAllStopped) { showAllStopped.toggle() }
                }
            }
        }
    }

    // MARK: Källor och hjälp

    private var sourcesCard: some View {
        VaccinCard(module: m, symbol: "book.pages", title: "Källor och hjälp", titleID: "lakemedel-sources") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(["fass", "janusmed", "gic", "tel1177", "lista"], id: \.self) { key in
                    if let f = facts.fact(key) { factLine(f) }
                }
            }
        }
    }

    private func factLine(_ f: LakemedelFact) -> some View {
        CardLine {
            VStack(alignment: .leading, spacing: 3) {
                if f.phone.isEmpty, let url = URL(string: f.url) {
                    PartLink(destination: url) { Label(f.title, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading) }
                        .font(.subheadline.weight(.semibold)).tint(m.ink(scheme)).accessibilityIdentifier("lakemedel-fact-\(f.key)")
                } else {
                    Text(f.title).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                }
                Text(f.text).font(.subheadline)
                if !f.note.isEmpty { Text(f.note).font(f.phone.isEmpty ? .subheadline.weight(.semibold) : .subheadline) }
                if !f.phone.isEmpty, let link = Visa.telephoneLink(f.phone), let url = URL(string: link) {
                    PartLink(destination: url) { Label("Ring \(f.phone)", systemImage: "phone") }
                        .font(.subheadline).tint(m.ink(scheme)).frame(minHeight: 32).accessibilityIdentifier("lakemedel-fact-\(f.key)")
                }
                Text(f.sourceLine).font(.caption).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .contain)
        }
    }
}

struct LakemedelRoute: Hashable { let medicineID: String }

struct MedicineEdit: Identifiable { let id = UUID(); let medicine: Medicine? }

struct SkipTarget: Identifiable {
    let medicineID: String, slot: String, day: String
    var id: String { Intake.id(medicine: medicineID, day: day, slot: slot) }
    init(line: DueLine) { medicineID = line.medicineID; slot = line.slot; day = line.day }
    init(medicineID: String, slot: String, day: String) { self.medicineID = medicineID; self.slot = slot; self.day = day }
}

// MARK: - One moment that is due

/// A button of the three side by side: same width, same height, a 44 pt hit area.
struct TickButton: View {
    let word: String
    let module: Module
    let id: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            Text(word).font(.footnote.weight(.semibold)).foregroundStyle(module.ink(scheme)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 34)
                .secondLook(module.ink(scheme), radius: 8)
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

struct DueRow: View {
    let line: DueLine
    let medicine: Medicine
    let wide: Bool
    let module: Module
    let showName: String
    let tick: (String) -> Void
    let skip: () -> Void
    let undo: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private var key: String { "\(medicine.id)-\(line.slot)" }

    private var momentText: some View { Text(verbatim: line.slot).font(.subheadline.weight(.semibold)).monospacedDigit() }
    private var what: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: LakemedelRules.title(medicine)).font(.subheadline).multilineTextAlignment(.leading).accessibilityIdentifier("lakemedel-due-\(key)")
            let caption = [showName, medicine.dosage.trimmingCharacters(in: .whitespaces)].filter { !$0.isEmpty }.joined(separator: " · ")
            if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
        }
    }
    @ViewBuilder private var controls: some View {
        switch line.state {
        case .open:
            buttons([("Tagit", "lakemedel-taken-\(key)", { tick("tagit") }), ("Senare", "lakemedel-later-\(key)", { tick("senare") }), ("Hoppa över", "lakemedel-skip-\(key)", skip)])
        case .later:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    MarkLabel(mark: .later, word: LakemedelRules.statusWord(line.intake ?? Intake()))
                    SmallButton(word: "Ångra", module: module, symbol: "arrow.uturn.backward", action: undo).accessibilityIdentifier("lakemedel-undo-\(key)")
                }
                buttons([("Tagit", "lakemedel-taken-\(key)", { tick("tagit") }), ("Hoppa över", "lakemedel-skip-\(key)", skip)])
            }
        case .taken, .skipped:
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                MarkLabel(mark: LakemedelRules.mark(forStatus: line.intake?.status ?? "tagit"), word: line.intake.map(LakemedelRules.statusWord) ?? "Klar")
                    .multilineTextAlignment(.leading)
                SmallButton(word: "Ångra", module: module, symbol: "arrow.uturn.backward", action: undo).accessibilityIdentifier("lakemedel-undo-\(key)")
            }
        }
    }
    private func buttons(_ items: [(String, String, () -> Void)]) -> some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 4) { ForEach(items.indices, id: \.self) { TickButton(word: items[$0].0, module: module, id: items[$0].1, action: items[$0].2) } }
            } else {
                HStack(spacing: 6) { ForEach(items.indices, id: \.self) { TickButton(word: items[$0].0, module: module, id: items[$0].1, action: items[$0].2) } }
            }
        }
    }
    var body: some View {
        CardLine {
            if wide {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    momentText.frame(width: 92, alignment: .leading)
                    what.frame(maxWidth: .infinity, alignment: .leading)
                    controls.frame(width: 270, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    AdaptiveRow(spacing: 10) { momentText; what }
                    controls
                }
            }
        }
    }
}

/// A medicine taken when needed: ONE button, each press is one intake with the time.
struct AsNeededRow: View {
    let line: AsNeededLine
    let medicine: Medicine
    let wide: Bool
    let module: Module
    let showName: String
    let now: () -> Void
    let undoLast: () -> Void
    private var takenText: String {
        line.today.isEmpty ? "" : "Idag: " + line.today.compactMap { i in i.slot.hasPrefix("vb-") ? LakemedelRules.momentWord(i.slot).replacingOccurrences(of: "Vid behov ", with: "") : nil }.joined(separator: " · ")
    }
    private var what: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: LakemedelRules.title(medicine)).font(.subheadline).multilineTextAlignment(.leading).accessibilityIdentifier("lakemedel-due-\(medicine.id)-vb")
            let caption = [showName, medicine.dosage.trimmingCharacters(in: .whitespaces)].filter { !$0.isEmpty }.joined(separator: " · ")
            if !caption.isEmpty { Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary) }
            if !takenText.isEmpty {
                HStack(spacing: 8) {
                    Text(verbatim: takenText).font(.footnote).foregroundStyle(.secondary)
                    SmallButton(word: "Ångra", module: module, symbol: "arrow.uturn.backward", action: undoLast).accessibilityIdentifier("lakemedel-undo-\(medicine.id)-vb")
                }
            }
        }
    }
    var body: some View {
        CardLine {
            if wide {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Vid behov").font(.subheadline.weight(.semibold)).frame(width: 92, alignment: .leading)
                    what.frame(maxWidth: .infinity, alignment: .leading)
                    TickButton(word: "Tagit nu", module: module, id: "lakemedel-now-\(medicine.id)", action: now).frame(width: 90)
                        .frame(width: 270, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) { Text("Vid behov").font(.subheadline.weight(.semibold)); what }
                    TickButton(word: "Tagit nu", module: module, id: "lakemedel-now-\(medicine.id)", action: now)
                }
            }
        }
    }
}

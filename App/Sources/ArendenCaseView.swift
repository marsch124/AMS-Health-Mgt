import SwiftUI
import Charts
import HealthCore

enum ArendeSheet: Identifiable {
    case edit, step, question, diary, link, newVisit
    case answer(String), detail(String), editVisit(TimelineEntry), after(TimelineEntry)
    var id: String {
        switch self {
        case .edit: return "edit"
        case .step: return "step"
        case .question: return "question"
        case .diary: return "diary"
        case .link: return "link"
        case .newVisit: return "newVisit"
        case .answer(let i): return "answer-" + i
        case .detail(let i): return "detail-" + i
        case .editVisit(let e): return "editVisit-" + e.id
        case .after(let e): return "after-" + e.id
        }
    }
}

/// One case folder: the head, next steps, questions, visits, medicines, own care, diary, papers and costs.
struct ArendenCaseView: View {
    let conditionID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    private let module = Modules.module("arenden")
    private let visitModule = Modules.module("tidslinje")
    @State private var sheet: ArendeSheet?
    @State private var width: CGFloat = 700
    @State private var open: Set<String> = []
    @State private var casePDF: URL?
    @State private var printProblem = false
    private static let shownAtFirst = 15

    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    private var today: String { Day.today }

    var body: some View {
        Group {
            if let c = ArendenRules.condition(conditionID, in: store.data) { page(c) }
            else { ContentUnavailableView("Ärendet finns inte längre", systemImage: module.symbol) }
        }
        .navigationTitle(ArendenRules.condition(conditionID, in: store.data)?.name ?? "Ärende")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(for: ArendePrepRoute.self) { ArendenPrepView(visitID: $0.visitID).partColoured("arenden") }
        .alert("Utskriften gick inte att göra", isPresented: $printProblem) { Button("Klar", role: .cancel) {} }
        .onDisappear { if let u = casePDF { try? FileManager.default.removeItem(at: u) } }
    }

    private func toggle(_ key: String) { if open.contains(key) { open.remove(key) } else { open.insert(key) } }
    private func visitTitle(_ e: TimelineEntry) -> String { e.title.isEmpty ? VisitKind.of(e.kind).word : e.title }

    private func page(_ c: Condition) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                headCard(c)
                stepsCard(c)
                questionsCard(c)
                visitsCard(c)
                medicinesCard(c)
                careCard(c)
                diaryCard(c)
                papersCard(c)
                costsCard(c)
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .sheet(item: $sheet) { sheetView($0, c) }
        .accessibilityIdentifier("arenden-case-\(c.id)")
    }

    @ViewBuilder private func sheetView(_ s: ArendeSheet, _ c: Condition) -> some View {
        switch s {
        case .edit: ArendeForm(condition: c, onRemoved: { dismiss() })
        case .step: ArendeStepForm(condition: c)
        case .question: ArendeQuestionForm(conditions: [c])
        case .answer(let id):
            if let n = store.data.caseNotes.first(where: { $0.id == id && !$0.isRemoved }) {
                ArendeAnswerForm(note: n, visits: ArendenRules.visits(of: c.id, in: store.data).filter { !ArendenRules.isFutureVisit($0) })
            }
        case .diary: ArendeDiaryForm(condition: c)
        case .link: ArendeLinkForm(condition: c)
        case .newVisit:
            TidslinjeEditView(entry: TimelineEntry(meta: Meta(personID: c.meta.personID, provenance: .typed), day: today, kind: "annat", status: "klar"), module: visitModule, preLinked: c.id).visaSheetFrame()
        case .editVisit(let e): TidslinjeEditView(entry: e, module: visitModule).visaSheetFrame()
        case .detail(let id):
            TidslinjeDetailView(entryID: id, module: visitModule) { e in
                sheet = nil
                Task { try? await Task.sleep(nanoseconds: 400_000_000); sheet = .editVisit(e) }
            }
        case .after(let e): ArendeAfterForm(visit: e)
        }
    }

    // MARK: Head

    private func headCard(_ c: Condition) -> some View {
        let period = Visa.period(c.startDay, c.endDay)
        return VaccinCard(module: module, symbol: "stethoscope", title: c.name, titleID: "arenden-head-title") {
            VStack(alignment: .leading, spacing: 6) {
                if !c.types.isEmpty { Text(c.types.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary) }
                factLine("Period", period.isEmpty ? "Utan datum" : (c.endDay.isEmpty ? "Pågår, " + period : period))
                if !c.status.isEmpty { factLine("Status", c.status) }
                Text(c.statedByDoctor ? "Angivet av läkare" : "Egen anteckning").font(.footnote.weight(.semibold)).accessibilityIdentifier("arenden-head-provenance")
                if !c.icd10.isEmpty {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ICD-10-SE, från dokument eller egen inskrift").font(.footnote).foregroundStyle(.secondary)
                        Text(verbatim: c.icd10).font(.subheadline).accessibilityIdentifier("arenden-head-icd")
                    }
                }
                if !c.text.isEmpty { RichNoteView(text: c.text, module: module, context: "Ärende · " + c.name) { new in var x = c; x.text = new; store.put(x, in: \.conditions) } }
                if !c.consequences.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Följder").font(.footnote).foregroundStyle(.secondary)
                        RichNoteView(text: c.consequences, module: module, context: "Ärende · " + c.name) { new in var x = c; x.consequences = new; store.put(x, in: \.conditions) }
                    }
                }
                if store.showsBoth { factLine("Person", store.name(of: c.meta.personID)) }
                ArendeTwinButtons {
                    ArendeOutlineButton(word: "Ändra", symbol: "pencil") { sheet = .edit }.accessibilityIdentifier("arenden-edit")
                } b: {
                    ArendeOutlineButton(word: c.endDay.isEmpty ? "Avsluta ärendet" : "Öppna igen", symbol: c.endDay.isEmpty ? "checkmark.circle" : "arrow.uturn.backward") { toggleClosed(c) }.accessibilityIdentifier("arenden-close")
                }
                .padding(.top, 4)
                // 0.10: the whole case on A4 — print, or share as PDF.
                ArendeTwinButtons {
                    ArendeOutlineButton(word: "Skriv ut ärendet", symbol: "printer") { printCase(c) }.accessibilityIdentifier("arenden-print")
                } b: {
                    if let url = casePDF {
                        // Same look, width and height as its neighbour.
                        ShareLink(item: url) {
                            HStack(spacing: 4) {
                                Image(systemName: "square.and.arrow.up").font(.footnote.weight(.semibold))
                                Text("Dela som PDF").font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(module.ink(scheme))
                            .padding(.horizontal, 10).padding(.vertical, 3).frame(maxWidth: .infinity, minHeight: 34)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(module.ink(scheme)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).frame(minHeight: 44).accessibilityIdentifier("arenden-share")
                    }
                }
                .task(id: c) { casePDF = Summary.caseFolder(store.data, condition: c.id, today: today).flatMap { SummaryPDF.file(for: $0) } }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
        }
    }

    private func printCase(_ c: Condition) {
        guard let s = Summary.caseFolder(store.data, condition: c.id, today: today), let data = SummaryPDF.data(for: s),
              SummaryPDF.print(data, jobName: s.fileTitle) else { printProblem = true; return }
    }

    private func toggleClosed(_ c: Condition) {
        var x = c
        x.endDay = c.endDay.isEmpty ? today : ""
        store.put(x, in: \.conditions)
    }

    private func factLine(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(name).font(.footnote).foregroundStyle(.secondary)
            Text(value).font(.subheadline)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Steps

    private func stepsCard(_ c: Condition) -> some View {
        let open = ArendenRules.openSteps(of: c.id, in: store.data)
        let done = ArendenRules.doneSteps(of: c.id, in: store.data)
        return VaccinCard(module: module, symbol: "arrow.right.circle", title: "Nästa steg · \(open.count)", titleID: "arenden-card-steps") {
            VStack(spacing: 0) {
                if open.isEmpty { emptyLine("Inga steg just nu.") }
                ForEach(open) { n in
                    CardLine {
                        HStack(alignment: .center, spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: n.text).font(.subheadline)
                                if !n.dueDay.isEmpty {
                                    HStack(spacing: 6) {
                                        Text(verbatim: Day.shown(n.dueDay)).font(.footnote).foregroundStyle(.secondary)
                                        if n.dueDay < today { MarkLabel(mark: .overdue) }
                                    }
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            ArendeTick(note: n)
                        }
                    }
                    .contextMenu { Button(role: .destructive) { store.remove(n.id, in: \.caseNotes, undoWord: "Steget") } label: { Label("Ta bort", systemImage: "trash") } }
                }
                if !done.isEmpty {
                    MoreButton(word: self.open.contains("done") ? "Visa färre" : "Visa klara \(done.count)", open: self.open.contains("done")) { toggle("done") }
                        .accessibilityIdentifier("arenden-steps-done-more")
                    if self.open.contains("done") {
                        ForEach(done) { n in
                            CardLine {
                                HStack(spacing: 6) {
                                    MarkLabel(mark: .done)
                                    Text(verbatim: n.text).font(.subheadline).foregroundStyle(.secondary)
                                    Spacer(minLength: 0)
                                }
                            }
                            .contextMenu {
                                Button { var x = n; x.doneAt = nil; store.put(x, in: \.caseNotes) } label: { Label("Gör till steg igen", systemImage: "arrow.uturn.backward") }
                                Button(role: .destructive) { store.remove(n.id, in: \.caseNotes, undoWord: "Steget") } label: { Label("Ta bort", systemImage: "trash") }
                            }
                        }
                    }
                }
                addRow("Lägg till steg", id: "arenden-add-step") { sheet = .step }
            }
        }
    }

    // MARK: Questions

    private func questionsCard(_ c: Condition) -> some View {
        let openQ = ArendenRules.openQuestions(of: c.id, in: store.data)
        let answered = ArendenRules.answeredQuestions(of: c.id, in: store.data)
        return VaccinCard(module: module, symbol: "questionmark.bubble", title: "Frågor till nästa besök · \(openQ.count)", titleID: "arenden-card-questions") {
            VStack(spacing: 0) {
                if openQ.isEmpty { emptyLine("Inga frågor just nu.") }
                ForEach(openQ) { n in
                    CardLine {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: n.text).font(.subheadline)
                                Text(verbatim: "Skriven " + Day.shown(n.day)).font(.footnote).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            SmallButton(word: "Ställd", module: module, symbol: "checkmark.bubble") { sheet = .answer(n.id) }.frame(minHeight: 44).accessibilityIdentifier("arenden-asked-\(n.id)")
                        }
                    }
                    .contextMenu { Button(role: .destructive) { store.remove(n.id, in: \.caseNotes, undoWord: "Frågan") } label: { Label("Ta bort", systemImage: "trash") } }
                }
                if !answered.isEmpty {
                    MoreButton(word: open.contains("answered") ? "Visa färre" : "Visa besvarade \(answered.count)", open: open.contains("answered")) { toggle("answered") }
                        .accessibilityIdentifier("arenden-answered-more")
                    if open.contains("answered") {
                        ForEach(answered) { n in
                            CardLine {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(verbatim: n.text).font(.subheadline)
                                    if !n.answer.isEmpty { RichNoteView(text: n.answer, module: module, context: "Ärende · " + c.name) { new in var x = n; x.answer = new; store.put(x, in: \.caseNotes) } }
                                    if let v = store.data.timeline.first(where: { $0.id == n.visitID && !$0.isRemoved }) {
                                        Text(verbatim: "Ställd vid: \(visitTitle(v)), \(Day.shown(v.day))").font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .contextMenu { Button(role: .destructive) { store.remove(n.id, in: \.caseNotes, undoWord: "Frågan") } label: { Label("Ta bort", systemImage: "trash") } }
                        }
                    }
                }
                addRow("Lägg till fråga", id: "arenden-add-question") { sheet = .question }
            }
        }
    }

    // MARK: Visits

    private func visitsCard(_ c: Condition) -> some View {
        let visits = ArendenRules.visits(of: c.id, in: store.data)
        let shown = open.contains("visits") ? visits : Array(visits.prefix(Self.shownAtFirst))
        return VaccinCard(module: module, symbol: "calendar", title: "Besök · \(visits.count)", titleID: "arenden-card-visits") {
            VStack(spacing: 0) {
                if visits.isEmpty { emptyLine("Inga besök kopplade än.") }
                ForEach(shown) { e in visitRow(e) }
                if visits.count > Self.shownAtFirst {
                    MoreButton(word: open.contains("visits") ? "Visa färre" : "Visa alla \(visits.count)", open: open.contains("visits")) { toggle("visits") }
                }
                CardLine {
                    ArendeTwinButtons {
                        ArendeOutlineButton(word: "Lägg till besök", symbol: "plus") { sheet = .newVisit }.accessibilityIdentifier("arenden-add-visit")
                    } b: {
                        ArendeOutlineButton(word: "Koppla ett besök", symbol: "link") { sheet = .link }.accessibilityIdentifier("arenden-link-visit")
                    }
                }
            }
        }
    }

    private func visitRow(_ e: TimelineEntry) -> some View {
        let kind = VisitKind.of(e.kind)
        let papers = e.paperIDs.count + e.receiptIDs.count
        let future = ArendenRules.isFutureVisit(e)
        let afterMissing = !future && e.said.isEmpty && e.next.isEmpty && !["vaccination", "blodprov", "fystest"].contains(e.kind)
        var captions: [String] = []
        if !e.contact.isEmpty { captions.append(e.contact) }
        if !e.said.isEmpty { captions.append("Läkaren sa: \(RichNote.plain(e.said))") }
        if !e.next.isEmpty { captions.append("Sen: \(RichNote.plain(e.next))") }
        return VStack(spacing: 0) {
            Button { sheet = .detail(e.id) } label: {
                DoseLine(wide: wide, day: e.day,
                         lead: AnyView(Image(systemName: kind.symbol).font(.footnote).foregroundStyle(module.ink(scheme)).frame(width: 20).accessibilityHidden(true)),
                         main: Text(visitTitle(e)), caption: captions.joined(separator: "\n"), tw: 140, lw: 60,
                         third: {
                             if future { MarkLabel(mark: .planned, word: VisaStatus.word(e.status)) }
                             else if let cost = e.cost { Text(verbatim: "Kostnad \(Sv.kronor(cost))").font(.subheadline).monospacedDigit() }
                             else if wide { Text("—").font(.footnote).foregroundStyle(.secondary) }
                         },
                         last: {
                             if papers > 0 { Label("\(papers)", systemImage: Mark.original.symbol).font(.footnote).foregroundStyle(.secondary).labelStyle(.titleAndIcon).accessibilityLabel("\(papers) original") }
                             else if wide { Text("—").font(.footnote).foregroundStyle(.secondary) }
                         })
                    .padding(.horizontal, 12).padding(.vertical, 6).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("arenden-visit-\(e.id)")
            .contextMenu {
                Button { sheet = .editVisit(e) } label: { Label("Ändra besök", systemImage: "pencil") }
                Button { var x = e; x.conditionIDs.removeAll { $0 == conditionID }; store.put(x, in: \.timeline) } label: { Label("Ta bort från ärendet", systemImage: "link.badge.minus") }
            }
            if future || afterMissing {
                HStack(spacing: 8) {
                    if future { NavigationLink(value: ArendePrepRoute(visitID: e.id)) { ArendeSmallLinkLabel(word: "Inför besöket") }.buttonStyle(.plain).frame(minHeight: 44).accessibilityIdentifier("arenden-prep-\(e.id)") }
                    if afterMissing { SmallButton(word: "Vad sa läkaren?", module: module, symbol: "text.bubble") { sheet = .after(e) }.frame(minHeight: 44).accessibilityIdentifier("arenden-after-\(e.id)") }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.bottom, 4)
            }
            Divider()
        }
    }

    // MARK: Medicines and own care (read only)

    @ViewBuilder private func medicinesCard(_ c: Condition) -> some View {
        let meds = ArendenRules.medicines(of: c.id, in: store.data)
        if !meds.isEmpty {
            VaccinCard(module: module, symbol: "pills", title: "Läkemedel · \(meds.count)", titleID: "arenden-card-medicines") {
                VStack(spacing: 0) {
                    ForEach(meds) { m in
                        let period = Visa.period(m.startDay, m.endDay)
                        CardLine {
                            DoseLine(wide: wide, day: "", dateText: m.inUse ? "Används nu" : (period.isEmpty ? "Används inte nu" : period),
                                     main: Text(m.name), dw: 190, tw: 200, lw: 0,
                                     third: { Text(m.dosage.isEmpty ? (wide ? "—" : "") : m.dosage).font(.footnote).foregroundStyle(.secondary) },
                                     last: { EmptyView() })
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("arenden-medicine-\(m.id)")
                    }
                    Text("Ändras under Läkemedel.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6)
                }
            }
        }
    }

    @ViewBuilder private func careCard(_ c: Condition) -> some View {
        let care = ArendenRules.ownCare(of: c.id, in: store.data)
        if !care.isEmpty {
            VaccinCard(module: module, symbol: "heart", title: "Egenvård · \(care.count)", titleID: "arenden-card-care") {
                VStack(spacing: 0) {
                    ForEach(care) { o in
                        let extra = (o.types + o.dosage).joined(separator: ", ")
                        CardLine {
                            DoseLine(wide: wide, day: o.day, main: Text(o.title), dw: 92, tw: 220, lw: 0,
                                     third: { Text(extra.isEmpty ? (wide ? "—" : "") : extra).font(.footnote).foregroundStyle(.secondary) },
                                     last: { EmptyView() })
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("arenden-owncare-\(o.id)")
                    }
                }
            }
        }
    }

    // MARK: Diary

    private func diaryCard(_ c: Condition) -> some View {
        let diary = ArendenRules.notes(of: c.id, kind: "dagbok", in: store.data)
        let shown = open.contains("diary") ? diary : Array(diary.prefix(Self.shownAtFirst))
        let summary = ArendenRules.diarySummary(diary)
        return VaccinCard(module: module, symbol: "book.closed", title: "Dagbok · \(diary.count)", titleID: "arenden-card-diary") {
            VStack(spacing: 0) {
                if let summary {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(summary).font(.subheadline).accessibilityIdentifier("arenden-diary-summary")
                        ArendeDiaryChart(lines: ArendenRules.levelled(diary), summary: summary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
                    Divider()
                }
                if diary.isEmpty { emptyLine("Skriv hur det varit, när du vill. Siffran 0–10 är valfri.") }
                ForEach(shown) { n in
                    CardLine {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: Day.shown(n.day)).font(.subheadline.weight(.semibold)).monospacedDigit().frame(width: 92, alignment: .leading)
                            Text(verbatim: n.level.map { "\($0) av 10" } ?? "—").font(.subheadline).monospacedDigit().frame(width: 62, alignment: .leading)
                            Group {
                                if n.text.isEmpty { Text(verbatim: "—").font(.subheadline) }
                                else { RichNoteView(text: n.text, module: module, context: "Ärende · " + c.name + " · dagbok " + n.day) { new in var x = n; x.text = new; store.put(x, in: \.caseNotes) } }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("arenden-diary-\(n.id)")
                    .contextMenu { Button(role: .destructive) { store.remove(n.id, in: \.caseNotes, undoWord: "Dagboksraden") } label: { Label("Ta bort", systemImage: "trash") } }
                }
                if diary.count > Self.shownAtFirst {
                    MoreButton(word: open.contains("diary") ? "Visa färre" : "Visa alla \(diary.count)", open: open.contains("diary")) { toggle("diary") }
                }
                addRow("Skriv i dagboken", id: "arenden-add-diary") { sheet = .diary }
            }
        }
    }

    // MARK: Papers and costs

    @ViewBuilder private func papersCard(_ c: Condition) -> some View {
        let ids = ArendenRules.paperIDs(of: c.id, in: store.data)
        if !ids.isEmpty {
            VaccinCard(module: module, symbol: "doc", title: "Dokument · \(ids.count)", titleID: "arenden-card-papers") {
                VStack(spacing: 0) {
                    ForEach(ids, id: \.self) { id in
                        if let p = store.data.paper(id) {
                            CardLine {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: p.title.isEmpty ? "Dokument" : p.title).font(.subheadline)
                                        if !p.day.isEmpty { Text(verbatim: Day.shown(p.day)).font(.footnote).foregroundStyle(.secondary) }
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                    PaperLink(paperID: id)
                                }
                            }
                            .accessibilityIdentifier("arenden-paper-\(id)")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func costsCard(_ c: Condition) -> some View {
        let visits = ArendenRules.visits(of: c.id, in: store.data)
        if ArendenRules.costs(of: visits).count > 0 {
            VaccinCard(module: module, symbol: "creditcard", title: "Kostnader", titleID: "arenden-card-costs") {
                Text(verbatim: ArendenRules.costText(of: visits)).font(.subheadline).monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
                    .accessibilityIdentifier("arenden-costs")
            }
        }
    }

    // MARK: Small pieces

    private func emptyLine(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func addRow(_ word: String, id: String, action: @escaping () -> Void) -> some View {
        HStack { SmallButton(word: word, module: module, symbol: "plus.circle", action: action).frame(minHeight: 44).accessibilityIdentifier(id); Spacer(minLength: 0) }
            .padding(.horizontal, 12).padding(.vertical, 2)
    }
}

/// The diary levels as dots on a true time axis (no line between them): the person's own numbers against their own past.
struct ArendeDiaryChart: View {
    let lines: [CaseNote]
    let summary: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let m = Modules.module("arenden")
        let points: [(id: String, day: Date, level: Int)] = lines.compactMap { n in
            guard let level = n.level, let d = Day.date(n.day) else { return nil }
            return (n.id, d, level)
        }
        Chart {
            ForEach(points, id: \.id) { p in
                PointMark(x: .value("Dag", p.day), y: .value("Nivå", p.level)).foregroundStyle(m.ink(scheme)).symbolSize(40)
            }
        }
        .chartYScale(domain: 0...10)
        .chartYAxis { AxisMarks(values: [0, 5, 10]) }
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated).day(), collisionResolution: .greedy) } }
        .environment(\.locale, Locale(identifier: "sv_SE"))
        .frame(height: 140)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityIdentifier("arenden-diary-chart")
    }
}

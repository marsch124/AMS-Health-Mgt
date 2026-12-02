import SwiftUI
import HealthCore

/// "Kvitton för ersättning" (0.11): the costs of one person in a time span, with their receipts, as one A4 PDF
/// for an insurer or a friskvårdsbidrag. Nothing is stored; the PDF is made on the spot and can be shared or printed.
struct ReimbursementView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kostnader")

    @State private var person = ""
    @State private var fromDate = Date()
    @State private var toDate = Date()
    @State private var loaded = false
    @State private var chosen: Set<String> = []
    @State private var pdf: URL?
    @State private var pdfData: Data?
    @State private var problem = ""

    private var from: String { Day.text(fromDate) }
    private var to: String { Day.text(toDate) }
    private var spanOK: Bool { from <= to }
    private var personName: String { store.data.person(person)?.name ?? store.name(of: person) }

    private var allInSpan: [CostItem] {
        spanOK ? ReimbursementRules.items(store.data, person: person, from: from, to: to, categories: []) : []
    }
    private var items: [CostItem] { KostnaderRules.filter(allInSpan, categories: chosen).sorted { ($0.day, $0.id) < ($1.day, $1.id) } }
    private var missing: Set<String> { Set(ReimbursementRules.missingReceipts(items, in: store.data).map(\.id)) }

    var body: some View {
        NavigationStack {
            Form {
                if store.data.livePeople.count > 1 {
                    Picker("Person", selection: $person) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }
                        .accessibilityIdentifier("reimbursement-person")
                }
                Section("Tid") {
                    AllergiCalendarDay(label: "Från", date: $fromDate, fieldID: "reimbursement-from", module: m)
                    AllergiCalendarDay(label: "Till", date: $toDate, fieldID: "reimbursement-to", module: m)
                    if !spanOK { Text("Från-dagen ligger efter Till-dagen.").font(.footnote).foregroundStyle(.secondary) }
                }
                let cats = CostCategory.all.filter { c in allInSpan.contains { $0.category == c } }
                if cats.count > 1 {
                    Section("Typ") {
                        ChipFlow(spacing: 6) { ForEach(cats) { chip($0) } }
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 2)
                        Text("Utan val tas alla typer med.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    if items.isEmpty {
                        Text("Inga kostnader i den tiden.").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("reimbursement-empty")
                    }
                    ForEach(items) { row($0) }
                } header: {
                    Text(verbatim: ReimbursementRules.heading(items, from: from, to: to))
                } footer: {
                    if !missing.isEmpty { Text("\(missing.count) utan kvitto. Lägg till kvittot på kostnaden, så följer det med nästa gång.") }
                }
                Section {
                    Button { make() } label: {
                        Label("Skapa PDF", systemImage: "doc.richtext").frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(MainButtonStyle(module: m)).disabled(items.isEmpty)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    .accessibilityIdentifier("reimbursement-make")
                    if let pdf, let pdfData {
                        HStack {
                            ShareLink(item: pdf) { Label("Dela som PDF", systemImage: "square.and.arrow.up") }
                                .accessibilityIdentifier("reimbursement-share")
                            Spacer()
                            Button { _ = SummaryPDF.print(pdfData, jobName: "Kvitton för ersättning \(personName) \(from)") } label: { Label("Skriv ut", systemImage: "printer") }
                                .accessibilityIdentifier("reimbursement-print")
                        }
                        .frame(minHeight: 44)
                    }
                    if !problem.isEmpty { Text(verbatim: problem).font(.footnote).foregroundStyle(.secondary) }
                } footer: {
                    Text("PDF:en får listan först och varje kvitto på en egen sida. Rader utan kvitto står med ”Kvitto saknas”.")
                }
            }
            .formStyle(.grouped).navigationTitle("Kvitton för ersättning")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("reimbursement-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.saveKey().accessibilityIdentifier("reimbursement-done") }
            }
            .onAppear(perform: load)
            .onChange(of: person) { _, _ in reset() }
            .onChange(of: fromDate) { _, _ in reset() }
            .onChange(of: toDate) { _, _ in reset() }
            .onChange(of: chosen) { _, _ in reset() }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 680)
        .accessibilityIdentifier("reimbursement-sheet")
    }

    private func row(_ i: CostItem) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                DayText(day: i.day)
                Text(verbatim: i.title).font(.subheadline).lineLimit(2).multilineTextAlignment(.leading)
            }
            HStack(spacing: 8) {
                Text(verbatim: KostnaderScreen.kr(i.amount)).font(.subheadline.weight(.semibold)).monospacedDigit()
                Label(i.category.word, systemImage: i.category.symbol).font(.footnote).foregroundStyle(.secondary)
                if missing.contains(i.id) { MissingChip(word: "Kvitto saknas") }
                else { Label("\(ReimbursementRules.paperIDs(of: i, in: store.data).count)", systemImage: Mark.original.symbol).font(.footnote) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reimbursement-row-\(i.recordID)")
    }

    /// A finger needs 44 pt; a pointer does not, and two rows of chips stay close together on the Mac.
    #if os(macOS)
    private let chipHeight: CGFloat = 26
    #else
    private let chipHeight: CGFloat = 44
    #endif
    private func chip(_ c: CostCategory) -> some View {
        let on = chosen.contains(c.key)
        return Button { if on { chosen.remove(c.key) } else { chosen.insert(c.key) } } label: {
            Label(c.word, systemImage: on ? "checkmark" : c.symbol).labelStyle(.titleAndIcon).font(.footnote.weight(.semibold)).lineLimit(1)
                .foregroundStyle(on ? Color.white : m.ink(scheme))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(on ? m.fill : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(m.ink(scheme)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain).fixedSize().frame(minHeight: chipHeight).accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("reimbursement-chip-\(c.key)")
    }

    private func load() {
        guard !loaded else { return }
        person = store.personFilter.isEmpty ? store.personForNew : store.personFilter
        let year = String(Day.today.prefix(4))
        fromDate = Day.date(year + "-01-01") ?? Date()
        toDate = Day.date(Day.today) ?? Date()
        loaded = true
    }

    /// Any change of the choice makes an earlier PDF out of date.
    private func reset() {
        if let pdf { try? FileManager.default.removeItem(at: pdf) }
        pdf = nil; pdfData = nil; problem = ""
    }

    private func make() {
        reset()
        let data = store.data
        let papers = store.papers
        let bytes: (String) -> Data? = { id in data.papers.first { $0.id == id && !$0.isRemoved }.flatMap { papers.read($0) } }
        guard let d = ReimbursementPDF.make(person: personName, items: items, from: from, to: to, data: data, receiptBytes: bytes),
              let url = ReimbursementPDF.file(d, person: personName, from: from, to: to) else {
            problem = "PDF:en kunde inte göras. Inget är ändrat."; return
        }
        pdfData = d; pdf = url
    }
}

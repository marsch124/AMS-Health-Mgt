import SwiftUI
import HealthCore

/// "Inför besöket": the visit, the person's own questions, and what changed since the last visit.
struct ArendenPrepView: View {
    let visitID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("arenden")
    @State private var adding = false

    var body: some View {
        Group {
            if let v = store.data.timeline.first(where: { $0.id == visitID && !$0.isRemoved }) { page(v) }
            else { ContentUnavailableView("Besöket finns inte längre", systemImage: module.symbol) }
        }
        .navigationTitle("Inför besöket")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func page(_ v: TimelineEntry) -> some View {
        let cases = v.conditionIDs.compactMap { ArendenRules.condition($0, in: store.data) }
        let change = ArendenRules.changedSinceLastVisit(for: v, in: store.data)
        let kind = VisitKind.of(v.kind)
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VaccinCard(module: module, symbol: kind.symbol, title: v.title.isEmpty ? kind.word : v.title, titleID: "arenden-prep-title") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: Day.shown(v.day)).font(.subheadline.weight(.semibold)).monospacedDigit()
                        if !v.contact.isEmpty { Text(v.contact).font(.subheadline) }
                        if ArendenRules.isFutureVisit(v) { MarkLabel(mark: .planned, word: VisaStatus.word(v.status)) }
                        if !cases.isEmpty { Text(verbatim: cases.map(\.name).joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
                }
                questionsCard(cases)
                VaccinCard(module: module, symbol: "clock.arrow.circlepath", title: "Ändrat sedan förra besöket", titleID: "arenden-prep-changed") {
                    VStack(spacing: 0) {
                        if change.isEmpty {
                            Text(change.emptyText).font(.subheadline).accessibilityIdentifier("arenden-prep-nothing")
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
                        } else {
                            ForEach(change.lines) { l in
                                CardLine {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(l.name).font(.subheadline.weight(.semibold))
                                        Text(verbatim: l.figure).font(.subheadline)
                                        Spacer(minLength: 0)
                                    }
                                }
                                .accessibilityElement(children: .combine).accessibilityIdentifier("arenden-prep-change-\(l.id)")
                            }
                            Text(verbatim: "Sedan \(change.sinceVisit ? "förra besöket" : "ärendet började")\(change.sinceDay.isEmpty ? "" : " (\(Day.shown(change.sinceDay)))").")
                                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6)
                        }
                    }
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .pictureScroll()
        .sheet(isPresented: $adding) { ArendeQuestionForm(conditions: cases) }
        .accessibilityIdentifier("arenden-prep-screen")
    }

    private func questionsCard(_ cases: [Condition]) -> some View {
        let all = cases.flatMap { c in ArendenRules.openQuestions(of: c.id, in: store.data).map { (c, $0) } }
        return VaccinCard(module: module, symbol: "questionmark.bubble", title: "Dina frågor · \(all.count)", titleID: "arenden-prep-questions") {
            VStack(spacing: 0) {
                if all.isEmpty { Text("Inga frågor än.").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8) }
                ForEach(all, id: \.1.id) { c, n in
                    CardLine {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: n.text).font(.subheadline)
                            if cases.count > 1 { Text(verbatim: c.name).font(.footnote).foregroundStyle(.secondary) }
                        }
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("arenden-prep-question-\(n.id)")
                }
                if !cases.isEmpty {
                    HStack { SmallButton(word: "Lägg till fråga", module: module, symbol: "plus.bubble") { adding = true }.frame(minHeight: 44).accessibilityIdentifier("arenden-prep-add-question"); Spacer(minLength: 0) }
                        .padding(.horizontal, 12).padding(.vertical, 2)
                }
            }
        }
    }
}

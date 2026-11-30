import SwiftUI
import HealthCore

/// One trend in full: the sentence, the chart (every measuring method its own named line), the source under the chart, and the
/// values with where each came from. Typed values can be changed or removed (with undo); device values come from the device.
struct TrendDetailView: View {
    let card: Trend.Card
    let personID: String
    @EnvironmentObject private var store: Store
    @ObservedObject private var hub = EnheterHub.shared
    @Environment(\.colorScheme) private var scheme
    @State private var adding = false
    @State private var editing: HealthMeasurement?
    @State private var showAll: Set<String> = []
    private let module = Modules.module("livslangd")

    private var lines: [TrendLine] { hub.lines(card, person: personID, data: store.data) }
    private var sentence: String {
        Trend.primary(lines).flatMap { Trend.summary(card: card, line: $0, today: Day.today) } ?? "Inga värden än."
    }
    private var canType: Bool { card == .weight || card == .bloodPressure }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if store.showsBoth || store.data.livePeople.count > 1 { Text(store.name(of: personID)).font(.footnote.weight(.semibold)).foregroundStyle(.secondary) }
                Text(sentence).font(.headline).accessibilityIdentifier("trend-detail-summary")
                if lines.contains(where: { !$0.points.isEmpty }) {
                    TrendChart(card: card, lines: lines.filter { !$0.points.isEmpty }, summary: sentence)
                    sources
                } else {
                    Text(canType ? "Lägg till din första mätning, eller koppla en enhet i Inställningar › Enheter." : "Koppla Garmin eller Apple Hälsa i Inställningar › Enheter.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Text(card.methodNote).font(.footnote).foregroundStyle(.secondary)
                ForEach(lines.filter { !$0.points.isEmpty }) { line in values(line) }
                if canType {
                    Button { adding = true } label: { Label("Lägg till mätning", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(module: module)).padding(.top, 6).accessibilityIdentifier("trend-detail-add")
                }
            }
            .padding(.horizontal, Look.side).padding(.bottom, 12)
        }
        .pictureScroll()
        .navigationTitle(card.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $adding) { EnheterMeasureForm(card: card, editing: nil, person: personID) }
        .sheet(item: $editing) { EnheterMeasureForm(card: card, editing: $0, person: personID) }
    }

    /// The source named under the chart, one line per method.
    private var sources: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(lines.filter { !$0.points.isEmpty }) { line in
                if line.isDevice {
                    let fetched = hub.held(person: personID, kind: card.kinds[0], source: line.source)?.fetchedAt
                    Text("Källa: \(line.name)\(fetched.map { ", hämtad " + Day.text($0) } ?? "")").font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("Källa: \(line.name)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if lines.contains(where: { $0.points.contains { $0.weekly } }) {
                Text("De större, svagare prickarna är veckomedianer för tiden före det senaste året.").font(.footnote).foregroundStyle(.secondary)
            }
        }.accessibilityIdentifier("trend-sources")
    }

    private func values(_ line: TrendLine) -> some View {
        let all = line.points.sorted { ($0.day, $0.time) > ($1.day, $1.time) }
        let shown = showAll.contains(line.id) ? all : Array(all.prefix(30))
        return VStack(alignment: .leading, spacing: 0) {
            PartHeading(text: line.name, module: module)
            ForEach(shown) { p in row(p, line) }
            if all.count > shown.count {
                Button("Visa alla \(all.count) värden") { showAll.insert(line.id) }.font(.footnote).frame(minHeight: 44)
            }
        }.accessibilityIdentifier("trend-values-\(line.id)")
    }

    @ViewBuilder private func row(_ p: TrendPoint, _ line: TrendLine) -> some View {
        let f = card == .bloodPressure ? "\(Trend.figure(p.value, decimals: 0))/\(Trend.figure(p.value2 ?? 0, decimals: 0)) mmHg" : "\(Trend.figure(p.value, decimals: card.decimals)) \(card.unit)"
        let when = p.time.isEmpty ? p.day : "\(p.day) \(p.time)"
        let record = store.data.measurements.first { $0.id == p.recordID }
        let mark: Mark = line.isDevice ? .device : (record?.meta.provenance.mark ?? .typed)
        let origin = line.isDevice ? line.source : (record?.meta.origin.isEmpty == false ? record!.meta.origin : "Skrivet av mig")
        let content = HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "\(f)\(p.weekly ? " (veckomedian)" : "")").font(.subheadline)
                Text(verbatim: when).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 0) {
                MarkLabel(mark: mark)
                Text(origin).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4).frame(minHeight: 44).contentShape(Rectangle())
        if let record {
            Button { editing = record } label: { content }.buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: "\(card.name) \(f), \(when), \(mark.word), \(origin). Tryck för att ändra."))
                .accessibilityIdentifier("trend-value-typed")
        } else {
            content.accessibilityElement(children: .combine)
                .accessibilityLabel(Text(verbatim: "\(card.name) \(f), \(when), \(mark.word), \(origin)"))
                .accessibilityIdentifier("trend-value-device")
        }
        Divider()
    }
}

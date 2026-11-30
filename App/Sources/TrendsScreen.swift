import SwiftUI
import HealthCore

/// "Kondition och kropp" — five cards (Vilopuls, VO2max, HRV, Vikt, Blodtryck), each with ONE sentence against the person's own
/// past and a small chart. Livslängd's colour. With "Vi två" shown every card has one row per person, never compared in words.
struct TrendsScreen: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var hub = EnheterHub.shared
    @Environment(\.colorScheme) private var scheme
    @State private var adding = false
    private let module = Modules.module("livslangd")

    var people: [Person] { store.showsBoth ? store.data.livePeople : [store.activePerson].compactMap { $0 } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Look.gap) {
                Text("Dina värden mot dina egna tidigare. Appen jämför aldrig med andra och säger inte om ett värde är bra eller dåligt.")
                    .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("trends-intro")
                ForEach(Trend.Card.allCases) { card in TrendCard(card: card, people: people) }
                Button { adding = true } label: { Label("Lägg till mätning", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(module: module)).padding(.top, 6)
                    .keyboardShortcut("n", modifiers: .command)
                    .accessibilityIdentifier("trend-add")
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 12)
        }
        .pictureScroll()
        .navigationTitle("Kondition och kropp")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(for: TrendTarget.self) { TrendDetailView(card: $0.card, personID: $0.person) }
        .sheet(isPresented: $adding) { EnheterMeasureForm(card: nil, editing: nil) }
        .task { hub.attach(store); hub.reload() }
    }
}

struct TrendTarget: Hashable { let card: Trend.Card; let person: String }

/// One card: the heading, then one row per shown person.
struct TrendCard: View {
    let card: Trend.Card
    let people: [Person]
    @EnvironmentObject private var store: Store
    @ObservedObject private var hub = EnheterHub.shared
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("livslangd")

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: card.symbol).foregroundStyle(module.ink(scheme)).frame(minWidth: 24)
                Text(card.name).font(.headline).foregroundStyle(module.ink(scheme))
                Spacer(minLength: 0)
            }.accessibilityAddTraits(.isHeader)
            ForEach(people) { p in
                let lines = hub.lines(card, person: p.id, data: store.data)
                let primary = Trend.primary(lines)
                let sentence = primary.flatMap { Trend.summary(card: card, line: $0, today: Day.today) }
                NavigationLink(value: TrendTarget(card: card, person: p.id)) {
                    VStack(alignment: .leading, spacing: 2) {
                        if store.showsBoth { Text(store.name(of: p.id)).font(.footnote.weight(.semibold)).foregroundStyle(.secondary) }
                        if let sentence, let primary {
                            Text(sentence).font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.leading)
                                .accessibilityIdentifier("trend-summary-\(card.rawValue)")
                            Text(primary.name).font(.footnote).foregroundStyle(.secondary)
                            TrendChart(card: card, lines: [primary], compact: true, summary: sentence)
                        } else {
                            Text(emptyText(person: p.id)).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                .accessibilityIdentifier("trend-empty-\(card.rawValue)")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trend-row-\(card.rawValue)-\(p.id)")
                .accessibilityLabel(Text(verbatim: "\(card.name)\(store.showsBoth ? ", " + store.name(of: p.id) : ""). \(sentence ?? emptyText(person: p.id))"))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: Look.corner))
        .accessibilityIdentifier("trend-card-\(card.rawValue)")
    }

    private func emptyText(person: String) -> String {
        switch card {
        case .weight, .bloodPressure: return "Lägg till din första mätning, eller koppla en enhet i Inställningar › Enheter."
        default: return "Inga värden än. Koppla Garmin eller Apple Hälsa i Inställningar › Enheter."
        }
    }
}

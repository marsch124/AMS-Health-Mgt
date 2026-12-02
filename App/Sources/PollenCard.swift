import SwiftUI
import HealthCore

/// "Pollen i Norrköping" — the published forecast, unchanged, with its source. A level is a published word beside its dots.
struct PollenCard: View {
    @StateObject private var client = PollenClient()
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("allergier")
    private static let sampleOnly = ProcessInfo.processInfo.arguments.contains("-sample") || RunMode.pictureLook != nil

    private var shown: PollenState {
        if Self.sampleOnly {
            return .season([PollenLine(name: "Björk", level: 5, levelName: "Höga"), PollenLine(name: "Gräs", level: 1, levelName: "Låga")],
                           "Under prognosperioden väntar vi höga halter av björkpollen och låga halter av gräspollen.")
        }
        return client.state
    }

    var body: some View {
        VaccinCard(module: module, symbol: "leaf", title: PollenRules.heading, titleID: "allergier-pollen-title") {
            VStack(alignment: .leading, spacing: 6) {
                switch shown {
                case .season(let lines, let text):
                    ForEach(lines, id: \.name) { l in
                        HStack(spacing: 8) {
                            Text("\(l.name) · \(l.levelName)").font(.body)
                            dots(l.level)
                        }
                    }
                    if !text.isEmpty { Text(verbatim: text).font(.footnote).accessibilityIdentifier("allergier-pollen") }
                    else { Text(verbatim: "").accessibilityIdentifier("allergier-pollen") }
                case .outOfSeason(let text):
                    Text(verbatim: text.isEmpty ? PollenRules.noTextOutOfSeason : text).font(.footnote).accessibilityIdentifier("allergier-pollen")
                case .nothing:
                    Text(PollenRules.noAnswer).font(.body).accessibilityIdentifier("allergier-pollen")
                }
                Text(sourceLine).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("allergier-pollen-source")
                PartLink(destination: PollenRules.publicPage) { Text(verbatim: "pollenrapporten.se") }.font(.caption).accessibilityIdentifier("allergier-pollen-link")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 8)
        }
        .task { await client.load() }
    }

    private var sourceLine: String {
        let when = Self.sampleOnly ? "2026-05-02 08:00" : client.fetched.map { PollenRules.fetchedWord($0) }
        return "Källa: \(PollenRules.attribution)" + (when.map { " · hämtad \($0)" } ?? "")
    }

    /// Seven neutral dots filled to the level, in the part colour; the word always stands beside it.
    private func dots(_ level: Int) -> some View {
        HStack(spacing: 3) {
            ForEach(1...PollenRules.maxLevel, id: \.self) { i in
                Circle().fill(i <= level ? module.ink(scheme) : Color.secondary.opacity(0.25)).frame(width: 7, height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

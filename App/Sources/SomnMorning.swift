import SwiftUI
import HealthCore

/// 1.5.2: the nights the separate app "Morgonrutinen" writes, read from `Morning-nights/nights.json` inside the papers folder the person
/// picked. READ ONLY — this app never writes, moves or deletes it. No folder picked, no file, a bad file: nothing is shown and no error.
enum MorningNightsReader {
    @MainActor static func load(papers: PapersFolder) async -> MorningNightsFile {
        var url: URL?
        #if DEBUG
        if let p = RunMode.value("morningFile") { url = URL(fileURLWithPath: p) }
        #endif
        if url == nil, let chosen = papers.chosen { url = chosen.appendingPathComponent("Morning-nights").appendingPathComponent("nights.json") }
        guard let url else { return MorningNightsFile() }
        return await Task.detached(priority: .utility) {
            let fm = FileManager.default
            if !fm.fileExists(atPath: url.path) {
                // iCloud's stand-in: ask for the file; it shows the next time the page opens.
                try? fm.startDownloadingUbiquitousItem(at: url)
                return MorningNightsFile()
            }
            var out: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in out = try? Data(contentsOf: u) }
            return out.map { MorningNights.parse($0) } ?? MorningNightsFile()
        }.value
    }
}

/// The card "Från Morgonrutinen": the last 14 nights as the Morning app wrote them — day, how it felt in quiet words, bed and wake time,
/// and the dream words folded away. Its own list: never merged with Garmin's nights. No score and no colour for any night.
struct MorningNightsCard: View {
    let file: MorningNightsFile
    let today: String
    private let m = Modules.module("somn")
    @State private var open: Set<String> = []

    var body: some View {
        let nights = MorningNights.choose(file.nights, today: today)
        VaccinCard(module: m, symbol: "sunrise", title: MorningNights.heading, titleID: "somn-morningnights") {
            VStack(alignment: .leading, spacing: 0) {
                if file.newerFormat {
                    Text(verbatim: MorningNights.newerLine).font(.subheadline).foregroundStyle(.secondary).padding(12).accessibilityIdentifier("somn-morningnights-newer")
                }
                ForEach(nights) { n in
                    CardLine { row(n) }
                }
                if !nights.isEmpty {
                    Text("Så som du skrev dem i Morgonrutinen. Garmins siffror står för sig i korten ovanför.").font(.footnote).foregroundStyle(.secondary).padding(12)
                }
            }
        }
        .accessibilityIdentifier("somn-morningnights-card")
    }

    private func row(_ n: MorningNight) -> some View {
        let feel = MorningNights.feel(n.quality)
        let facts = [MorningNights.timesLine(n), MorningNights.detailLine(n)].filter { !$0.isEmpty }
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: Day.shown(n.day)).font(.subheadline.weight(.semibold))
                if !feel.isEmpty { Text(verbatim: feel).font(.subheadline) }
                Spacer(minLength: 0)
            }
            ForEach(facts, id: \.self) { Text(verbatim: $0).font(.footnote).foregroundStyle(.secondary).monospacedDigit() }
            if !n.dreams.isEmpty {
                DisclosureGroup(isExpanded: Binding(get: { open.contains(n.day) }, set: { if $0 { open.insert(n.day) } else { open.remove(n.day) } })) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(n.dreams.enumerated()), id: \.offset) { _, t in Text(verbatim: t).font(.footnote).frame(maxWidth: .infinity, alignment: .leading) }
                    }.padding(.top, 2)
                } label: {
                    Text(n.dreams.count == 1 ? "Dröm" : "Drömmar (\(n.dreams.count))").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                }
                .accessibilityIdentifier("somn-morningnights-dream-\(n.day)")
            } else if n.noDream {
                Text("Mindes ingen dröm").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
    @Environment(\.colorScheme) private var scheme
}

import SwiftUI
import HealthCore

/// Blood values over the years. Replaces the stub of the "blod" lane. Keeps the name `BlodScreen` and takes no arguments.
/// The app never judges a value: outside the LAB'S OWN range gets a small shape and the words "över referens" /
/// "under referens", in the part's own calm colour.
struct BlodScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mode: Mode = .latest
    @State private var adding = false
    /// The item open beside the list on the wide Mac (0.7.2).
    @State private var macPicked: AnyHashable?
    private let module = Modules.module("livslangd")

    enum Mode: String, CaseIterable, Identifiable {
        case latest = "Senaste provet", all = "Alla värden"
        var id: String { rawValue }
    }

    private var labs: [LabValue] { store.data.labs(for: store.personFilter) }
    /// The values the list shows, top to bottom, for "Öppna det första direkt".
    private var macChoices: [AnyHashable] {
        let shown: [[LabValue]] = mode == .latest ? LabAnalysis.latestDraws(labs).map(\.values) : [labs]
        return shown.flatMap { LabAnalysis.grouped($0).flatMap(\.values) }.map { AnyHashable(BlodRoute(valueID: $0.id)) }
    }

    var body: some View {
        MacSplit(picked: $macPicked, hint: "Klicka på ett blodvärde till vänster. Här visas då värdet över åren och referensen.",
                 available: macChoices) {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Look.gap) {
                if labs.isEmpty {
                    ContentUnavailableView {
                        Label("Lägg till ditt första blodvärde", systemImage: module.symbol)
                    } description: {
                        Text("Skriv in ett värde från ett labbsvar, eller ta in labbsvaret som dokument. Då ser du hur varje värde har förändrats över åren.")
                    }.foregroundStyle(module.ink(scheme))
                } else {
                    Text(headline).font(.body).accessibilityIdentifier("blod-headline")
                    if typeSize.isAccessibilitySize {
                        // A menu was cut off at the largest text size: two plain buttons stack instead.
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Mode.allCases) { md in
                                Button { mode = md } label: { Label(md.rawValue, systemImage: mode == md ? "checkmark.circle.fill" : "circle").frame(maxWidth: .infinity, alignment: .leading) }
                                    .buttonStyle(.bordered).tint(module.ink(scheme)).frame(minHeight: 44)
                            }
                        }.accessibilityIdentifier("blod-mode")
                    } else {
                        Picker("Visa", selection: $mode) { ForEach(Mode.allCases) { Text($0.rawValue).tag($0) } }
                            .adaptiveSegmented().accessibilityIdentifier("blod-mode")
                    }
                    if mode == .latest { latest } else { everything }
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 8)
                }
            }
            .padding(.horizontal, Look.side).padding(.bottom, 12)
        }
        .pictureScroll()
        } detail: { picked in
            if let r = picked.base as? BlodRoute { BlodDetailView(valueID: r.valueID) }
        }
        .navigationTitle("Blodvärden")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(for: BlodRoute.self) { BlodDetailView(valueID: $0.valueID).partColoured("livslangd") }
        .safeAreaInset(edge: .bottom) {
            Button { adding = true } label: { Label("Lägg till värde", systemImage: "plus") }
                .buttonStyle(MainButtonStyle(module: module))
                .keyboardShortcut("n", modifiers: .command)
                .padding(.horizontal, Look.side).padding(.vertical, 8).background(.bar)
                .accessibilityIdentifier("blod-add")
        }
        .sheet(isPresented: $adding) { BlodEditView(existing: nil) }
        .accessibilityIdentifier("blod-screen")
    }

    // MARK: The sentence on top

    private var headline: String {
        if mode == .all {
            let draws = LabAnalysis.draws(labs)
            return "\(labs.count) värden från \(draws.count) prov, \(labs.filter(\.isOutside).count) utanför labbets intervall"
        }
        let d = LabAnalysis.latestDraws(labs)
        if d.count == 1 { return d[0].sentence }
        return d.map { "\(store.name(of: $0.personID)): \(String($0.sentence.prefix(1)).lowercased() + String($0.sentence.dropFirst()))" }.joined(separator: "\n")
    }

    // MARK: Latest draw(s)

    @ViewBuilder private var latest: some View {
        let draws = LabAnalysis.latestDraws(labs)
        ForEach(draws) { draw in
            if store.showsBoth { PartHeading(text: "\(store.name(of: draw.personID)) · \(draw.day)", module: module).font(.headline) }
            groups(draw.values, showDay: false)
        }
    }

    @ViewBuilder private var everything: some View {
        groups(labs, showDay: true)
    }

    @ViewBuilder private func groups(_ values: [LabValue], showDay: Bool) -> some View {
        ForEach(LabAnalysis.grouped(values), id: \.group) { g in
            PartHeading(text: g.group, module: module)
            ForEach(g.values) { v in
                PickLink(value: BlodRoute(valueID: v.id)) {
                    BlodRow(value: v, previous: LabAnalysis.previous(of: v, in: store.data.labs), showDay: showDay, person: store.showsBoth ? store.name(of: v.meta.personID) : "")
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
    }
}

struct BlodRoute: Hashable { let valueID: String }

// MARK: - One row

struct BlodRow: View {
    let value: LabValue
    let previous: LabValue?
    var showDay = false
    var person = ""
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("livslangd")

    private var trend: LabTrend? { LabNames.isSingleMeasure(value.key) ? nil : LabAnalysis.trend(value, previous: previous) }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.analysis).font(.body.weight(.semibold))
            // The value stands directly beside its name's line, with the lab's range as printed.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { figure; range }
                VStack(alignment: .leading, spacing: 2) { figure; range }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { marks }
                VStack(alignment: .leading, spacing: 2) { marks }
            }
            if showDay || !person.isEmpty {
                Text([person, showDay ? value.sampleDay : ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LabSpeech.row(value, trend: trend) + (showDay ? ", \(value.sampleDay)" : ""))
        .accessibilityHint("Öppnar värdet")
        .accessibilityIdentifier("blod-row-\(value.key.isEmpty ? value.analysis : value.key)")
    }

    private var figure: some View {
        Text(verbatim: "\(value.printed)\(value.unit.isEmpty ? "" : " " + value.unit)").font(.body.weight(.bold)).foregroundStyle(module.ink(scheme))
    }
    @ViewBuilder private var range: some View {
        if !value.rangePrinted.isEmpty { Text(verbatim: "labbets intervall \(value.rangePrinted)").font(.footnote).foregroundStyle(.secondary) }
    }
    @ViewBuilder private var marks: some View {
        BlodPositionMark(value: value)
        MarkLabel(mark: value.meta.provenance.mark)
        if let trend { MarkLabel(mark: trend.mark, word: trend.word) }
    }
}

/// The position against the lab's own range: a dot inside, a diamond outside with "över/under referens". Never red, never amber.
struct BlodPositionMark: View {
    let value: LabValue
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        switch value.position {
        case .within:
            Label(value.positionWord, systemImage: Mark.withinRange.symbol).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("mark-withinRange")
        case .over, .under:
            Label(value.positionWord, systemImage: Mark.outsideRange.symbol).font(.footnote.weight(.semibold))
                .foregroundStyle(Modules.module("livslangd").ink(scheme)).accessibilityIdentifier("mark-outsideRange")
        case .unknown:
            Text(value.rangePrinted.isEmpty ? "inget intervall angivet" : "kan inte jämföras med intervallet").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// HOOK: training in the 72 hours before the draw. The lead wires `BlodHooks.trainingLine` from the training lane
/// (one plain sentence, "3 pass, 5 h 10 min, det längsta 2 h 05 min", or nil). With no data this shows nothing at all.
enum BlodHooks {
    static var trainingLine: (_ personID: String, _ sampleDay: String) -> String? = { _, _ in nil }
}
struct BlodTrainingBefore: View {
    let personID: String
    let sampleDay: String
    var body: some View {
        if let line = BlodHooks.trainingLine(personID, sampleDay), !line.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Label("Träning före provet", systemImage: "figure.run").font(.footnote.weight(.semibold))
                Text(line).font(.footnote).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine).accessibilityIdentifier("blod-training")
        }
    }
}

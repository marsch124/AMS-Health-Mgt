import SwiftUI
import Charts
import HealthCore

/// "Visa för behandlaren": one calm screen a person shows their therapist — the pain line and the last five treatments.
/// Facts as written, nothing judged or advised.
struct KroppsvardTherapistView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kroppsvard")

    init(personID: String) { self.personID = personID }

    var body: some View {
        let view = KroppsvardRules.therapistView(store.data, person: personID)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // In the page, not the toolbar: a Mac sheet does not show a primary toolbar item.
                        SmallButton(word: "Skriv ut", module: m, symbol: "printer") { printPage(view) }
                            .accessibilityIdentifier("kroppsvard-therapist-print")
                    }
                    VaccinCard(module: m, symbol: "waveform.path.ecg", title: "Smärta senaste 12 månaderna") {
                        VStack(alignment: .leading, spacing: 6) {
                            if view.points.isEmpty {
                                Text("Ingen smärta inskriven senaste 12 månaderna.").font(.subheadline).foregroundStyle(.secondary)
                            } else { chart(view.points) }
                            Text("0–10, som personen själv känner det").font(.footnote).foregroundStyle(.secondary)
                        }
                        .padding(12)
                    }
                    VaccinCard(module: m, symbol: "figure.stand", title: "Senaste fem behandlingarna") {
                        VStack(spacing: 0) {
                            if view.lastFive.isEmpty {
                                Text("Inga behandlingar inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12)
                            }
                            ForEach(view.lastFive) { row($0) }
                        }
                    }
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Visa för behandlaren")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(Modules.module("kroppsvard").ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("kroppsvard-therapist-done") }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 480, minHeight: 560)
        .accessibilityIdentifier("kroppsvard-therapist")
        #if DEBUG
        // Check of the printed page without a print panel: "-therapistPDF:/path/file.pdf" writes the page there.
        .onAppear {
            if let path = RunMode.value("therapistPDF"),
               let pdf = TherapistPDF.make(data: KroppsvardRules.therapistView(store.data, person: personID), person: store.name(of: personID)) {
                try? pdf.write(to: URL(fileURLWithPath: path))
            }
        }
        #endif
    }

    /// One A4 page, then the system print panel (it also offers "Spara som PDF").
    private func printPage(_ view: KroppsvardTherapistData) {
        let name = store.data.person(personID)?.name ?? store.name(of: personID)
        guard let pdf = TherapistPDF.make(data: view, person: name) else { return }
        _ = TherapistPDF.print(pdf, jobName: "Kroppsvård — för behandlaren \(name) \(Day.today)")
    }

    private func row(_ v: TimelineEntry) -> some View {
        let kind = VisitKind.of(v.kind)
        let line = [v.bodyZones.isEmpty ? "" : BodyZone.words(v.bodyZones), KroppsvardRules.painText(v),
                    NextDay.word(v.nextDay).isEmpty ? "" : "Dagen efter: " + NextDay.word(v.nextDay)].filter { !$0.isEmpty }.joined(separator: " · ")
        return CardLine {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    DayText(day: v.day)
                    Label(kind.word, systemImage: kind.symbol).font(.subheadline.weight(.semibold))
                }
                if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("kroppsvard-therapist-row-\(v.id)")
        }
    }

    /// 0–10 fixed, a true day axis, the same calm style as the zone chart.
    private func chart(_ points: [PainPoint]) -> some View {
        let dated = points.compactMap { pt in Day.date(pt.day).map { (pt, $0) } }
        return Chart {
            ForEach(dated, id: \.0.id) { pt, date in
                LineMark(x: .value("Dag", date, unit: .day), y: .value("Smärta", pt.pain)).foregroundStyle(m.ink(scheme)).interpolationMethod(.linear)
                PointMark(x: .value("Dag", date, unit: .day), y: .value("Smärta", pt.pain)).foregroundStyle(m.ink(scheme))
                    .accessibilityLabel(Text(verbatim: "\(pt.day), \(pt.pain) av 10" + (pt.sourceWord.isEmpty ? "" : ", " + pt.sourceWord)))
            }
        }
        .chartYScale(domain: 0...10)
        .chartYAxis { AxisMarks(values: [0, 5, 10]) }
        .frame(height: 180)
        .accessibilityIdentifier("kroppsvard-therapist-chart")
    }
}

import SwiftUI
import Charts
import Accessibility
import HealthCore

extension String {
    /// "målvärde enligt din läkare" → "Målvärde enligt din läkare".
    var capitalFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// One value: the sentence, the chart over time per unit, every result, "Bekräfta" and "Forskning".
struct BlodDetailView: View {
    let valueID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var editing: LabValue?
    @State private var research = false
    private let module = Modules.module("livslangd")

    private var value: LabValue? { store.data.labs.first { $0.id == valueID && !$0.isRemoved } }

    var body: some View {
        ScrollView {
            if let v = value {
                content(v)
                    .padding(.horizontal, Look.side).padding(.bottom, 16)
                    // Opening a value outside the range is what takes it off the Today strip.
                    .task(id: v.id) { if v.seenAt == nil && v.isOutside { var s = v; s.seenAt = Date(); store.put(s, in: \.labs, action: "sedd") } }
            } else {
                ContentUnavailableView("Värdet finns inte längre", systemImage: module.symbol)
            }
        }
        .navigationTitle(value?.analysis ?? "Blodvärde")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $editing) { BlodEditView(existing: $0) }
        .sheet(isPresented: $research) { if let v = value { BlodResearchSheet(value: v) } }
        .accessibilityIdentifier("blod-detail")
    }

    @ViewBuilder private func content(_ v: LabValue) -> some View {
        let all = store.data.labs
        let previous = LabAnalysis.previous(of: v, in: all)
        let series = LabAnalysis.series(all, key: v.seriesKey, person: v.meta.personID)
        let sentence = LabAnalysis.summary(v, previous: previous)
        VStack(alignment: .leading, spacing: 10) {
            Text(sentence).font(.body).accessibilityIdentifier("blod-summary")
            BlodPositionMark(value: v)
            if let t = store.data.person(v.meta.personID)?.doctorTargets[v.key], !t.isEmpty, LabNames.needsDoctorTarget(v.key) {
                Text(verbatim: "\(LabNames.doctorTargetWord.capitalFirst): \(t)").font(.footnote).foregroundStyle(.secondary)
            }
            BlodTrainingBefore(personID: v.meta.personID, sampleDay: v.sampleDay)
            HStack(spacing: 12) {
                if v.meta.provenance == .documentUnconfirmed {
                    Button { store.confirm(v.id, in: \.labs) } label: { Label("Bekräfta", systemImage: Mark.confirmed.symbol) }
                        .buttonStyle(.bordered).tint(module.ink(scheme)).frame(minHeight: 44).accessibilityIdentifier("blod-confirm")
                }
                Button { research = true } label: { Label("Forskning", systemImage: Mark.research.symbol) }
                    .buttonStyle(.bordered).tint(module.ink(scheme)).frame(minHeight: 44).accessibilityIdentifier("blod-research")
            }
            if LabNames.isSingleMeasure(v.key) {
                Text("Lp(a) mäts oftast en gång i livet och står kvar i den enhet labbet skrev. Därför visas inget diagram över tid.").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(series) { s in
                if series.count > 1 { PartHeading(text: "Enhet: \(s.unit)", module: module) }
                if !LabNames.isSingleMeasure(v.key) { BlodChart(series: s, summary: sentence) }
                if !s.notDrawn.isEmpty {
                    Text("\(s.notDrawn.count) värde\(s.notDrawn.count == 1 ? "" : "n") anges med < eller > och ritas inte som punkt. De står i listan.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if series.count > 1 { Text("En annan enhet ritas som en egen serie. Appen räknar aldrig om mellan enheter.").font(.footnote).foregroundStyle(.secondary) }
            PartHeading(text: "Alla resultat", module: module)
            ForEach(series) { s in
                ForEach(s.values.reversed()) { r in BlodResultRow(result: r, isThis: r.id == v.id) { editing = r } }
            }
        }
    }
}

// MARK: - The chart

/// Every real measurement is a DOT on a true time axis; the lab's own range is a pale band drawn per point
/// (it differs between labs and years); no smooth curve; one measuring method per chart.
struct BlodChart: View {
    let series: LabSeries
    let summary: String
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("livslangd")

    struct Dot: Identifiable { let id: String; let date: Date; let y: Double; let outside: Bool }
    struct Band: Identifiable { let id: String; let from: Date; let to: Date; let low: Double; let high: Double }

    private var dots: [Dot] {
        series.dots.compactMap { v in Day.date(v.sampleDay).map { Dot(id: v.id, date: $0, y: v.number ?? 0, outside: v.isOutside) } }
    }
    private func yDomain() -> ClosedRange<Double> {
        var vals = dots.map(\.y)
        for v in series.dots { if let l = v.rangeLow { vals.append(l) }; if let h = v.rangeHigh { vals.append(h) } }
        guard let lo = vals.min(), let hi = vals.max() else { return 0...1 }
        let pad = max((hi - lo) * 0.12, abs(hi) * 0.02, 0.1)
        return (lo - pad)...(hi + pad)
    }
    /// One band per point, from halfway to the neighbours (or 45 days) on each side. An open end runs to the edge of the chart.
    private func bands(_ domain: ClosedRange<Double>) -> [Band] {
        let pts = series.dots.compactMap { v in Day.date(v.sampleDay).map { (v, $0) } }
        let day: TimeInterval = 86_400
        return pts.enumerated().compactMap { i, p in
            let (v, d) = p
            guard v.rangeLow != nil || v.rangeHigh != nil else { return nil }
            let from = i == 0 ? d.addingTimeInterval(-45 * day) : Date(timeIntervalSince1970: (pts[i - 1].1.timeIntervalSince1970 + d.timeIntervalSince1970) / 2)
            let to = i == pts.count - 1 ? d.addingTimeInterval(45 * day) : Date(timeIntervalSince1970: (pts[i + 1].1.timeIntervalSince1970 + d.timeIntervalSince1970) / 2)
            return Band(id: v.id, from: from, to: to, low: v.rangeLow ?? domain.lowerBound, high: v.rangeHigh ?? domain.upperBound)
        }
    }

    var body: some View {
        let domain = yDomain()
        Chart {
            ForEach(bands(domain)) { b in
                RectangleMark(xStart: .value("Från", b.from), xEnd: .value("Till", b.to), yStart: .value("Lägst", b.low), yEnd: .value("Högst", b.high))
                    .foregroundStyle(module.ink(scheme).opacity(0.14))
            }
            ForEach(dots) { d in
                PointMark(x: .value("Dag", d.date), y: .value("Värde", d.y))
                    .symbol(d.outside ? .diamond : .circle).symbolSize(70)
                    .foregroundStyle(module.ink(scheme))
            }
        }
        .chartYScale(domain: domain)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.year().month(.abbreviated)) } }
        .environment(\.locale, Locale(identifier: "sv_SE"))
        .frame(height: 200)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityChartDescriptor(BlodAudioGraph(series: series))
        .accessibilityIdentifier("blod-chart")
    }
}

/// Apple's audio graph: the real measurements in time order.
struct BlodAudioGraph: AXChartDescriptorRepresentable {
    let series: LabSeries
    func makeChartDescriptor() -> AXChartDescriptor {
        let pts = series.dots.compactMap { v in Day.date(v.sampleDay).map { ($0.timeIntervalSince1970, v.number ?? 0) } }
        let xs = pts.map(\.0), ys = pts.map(\.1)
        let x0 = xs.min() ?? 0, y0 = ys.min() ?? 0
        let x = AXNumericDataAxisDescriptor(title: "Dag", range: x0...max(xs.max() ?? 1, x0 + 1), gridlinePositions: []) { Day.text(Date(timeIntervalSince1970: $0)) }
        let y = AXNumericDataAxisDescriptor(title: series.unit.isEmpty ? "Värde" : series.unit, range: y0...max(ys.max() ?? 1, y0 + 0.001), gridlinePositions: []) { Sv.text($0) }
        let s = AXDataSeriesDescriptor(name: series.values.first?.analysis ?? "Värde", isContinuous: false, dataPoints: pts.map { AXDataPoint(x: $0.0, y: $0.1) })
        return AXChartDescriptor(title: series.values.first?.analysis ?? "Blodvärde", summary: nil, xAxis: x, yAxis: y, additionalAxes: [], series: [s])
    }
    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {}
}

// MARK: - One result under the chart

struct BlodResultRow: View {
    let result: LabValue
    let isThis: Bool
    var edit: () -> Void
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("livslangd")

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: result.sampleDay + (result.sampleTime.isEmpty ? "" : " " + result.sampleTime)).font(.body.weight(isThis ? .bold : .regular))
                Text(verbatim: "\(result.printed)\(result.unit.isEmpty ? "" : " " + result.unit)").font(.body.weight(.bold)).foregroundStyle(module.ink(scheme))
            }
            if !result.rangePrinted.isEmpty { Text(verbatim: "Labbets intervall \(result.rangePrinted)").font(.footnote).foregroundStyle(.secondary) }
            if !result.lab.isEmpty { Text(verbatim: result.lab).font(.footnote).foregroundStyle(.secondary) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { marks }
                VStack(alignment: .leading, spacing: 2) { marks }
            }
            if let src = result.meta.source, src.hasSpot { CutOutView(source: src) }
            Button("Ändra", action: edit).font(.footnote).frame(minHeight: 44, alignment: .leading).accessibilityIdentifier("blod-edit-\(result.id)")
            Divider()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var marks: some View {
        BlodPositionMark(value: result)
        MarkLabel(mark: result.meta.provenance.mark)
        if let p = result.meta.source?.paperID, !p.isEmpty { PaperLink(paperID: p) }
    }
}

// MARK: - "Forskning": hidden until asked for

struct BlodResearchSheet: View {
    let value: LabValue
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var target = ""
    private let module = Modules.module("livslangd")

    private var person: Person? { store.data.person(value.meta.personID) }
    private var canHaveTarget: Bool { LabNames.needsDoctorTarget(value.key) && person != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    MarkLabel(mark: .research)
                    let ranges = LabNames.researchRanges(for: value.key)
                    if ranges.isEmpty { Text(LabNames.noResearchText).font(.body).accessibilityIdentifier("blod-no-research") }
                    ForEach(ranges) { r in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: "\(r.label): \(r.low.map { Sv.text($0) } ?? "") – \(r.high.map { Sv.text($0) } ?? "") \(r.unit)").font(.body.weight(.semibold))
                            Text(verbatim: "\(r.body), klass \(r.recommendationClass), evidensnivå \(r.evidenceLevel)").font(.footnote)
                            Text(verbatim: "\(Mark.source.word): \(r.source) · kontrollerad \(r.checked)").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    if canHaveTarget {
                        PartHeading(text: LabNames.doctorTargetWord.capitalFirst, module: module)
                        Text("Målet beror på en riskklass som en läkare bestämmer. Skriv in det din läkare har sagt, om du vill ha det här.").font(.footnote).foregroundStyle(.secondary)
                        TextField("till exempel under 2,6 mmol/L", text: $target).multilineTextAlignment(.leading).textFieldStyle(.roundedBorder).frame(minHeight: 44).accessibilityIdentifier("blod-doctor-target").macTypingRow("till exempel under 2,6 mmol/L")
                    }
                    Text("Forskningsförslag är inte råd. Ett värde utanför labbets intervall säger inte vad du ska göra. Ta det med din läkare.").font(.footnote).foregroundStyle(.secondary)
                }
                .padding(Look.side)
            }
            .navigationTitle("Forskning")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Spara") { save() }.saveKey().disabled(!canHaveTarget) }
            }
        }
        .onAppear { target = person?.doctorTargets[value.key] ?? "" }
        .frame(minWidth: 360, minHeight: 360)
        .accessibilityIdentifier("blod-research-sheet")
    }

    private func save() {
        if var p = person {
            let t = target.trimmingCharacters(in: .whitespaces)
            if t.isEmpty { p.doctorTargets[value.key] = nil } else { p.doctorTargets[value.key] = t }
            store.put(p, in: \.people)
        }
        dismiss()
    }
}

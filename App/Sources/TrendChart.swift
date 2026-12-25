import SwiftUI
import Charts
import HealthCore

/// Dots on a TRUE time axis (three values in ten years are three dots, never a smooth curve). Each line is one measuring
/// method with its own colour AND its own shape, so colour is never the only cue. Blood pressure draws upper and lower together
/// as a short bar between two dots. Weekly medians (device values older than a year) are the larger, hollow dots.
struct TrendChart: View {
    let card: Trend.Card
    let lines: [TrendLine]
    var compact = false
    let summary: String
    @Environment(\.colorScheme) private var scheme

    static func date(_ day: String) -> Date { Date(timeIntervalSince1970: Double(SeriesDay.number(day) ?? 0) * 86400 + 43200) }

    private var module: Module { Modules.module("livslangd") }
    private var names: [String] { lines.map(\.name) }
    private var colours: [Color] {
        // The part's colour first, then the paint box (sky, ochre, indigo, brown) — never pink or red, and never the
        // box's plum or violet: they sit too near Livslängd's own plum to tell two lines apart.
        let all: [Color] = [module.ink(scheme)] + [4, 7, 6, 8].map { CardHue.box[$0].ink(scheme) }
        return names.indices.map { all[$0 % all.count] }
    }
    private var shapes: [BasicChartSymbolShape] {
        let all: [BasicChartSymbolShape] = [.circle, .square, .diamond, .triangle, .cross]
        return names.indices.map { all[$0 % all.count] }
    }

    var body: some View {
        Chart {
            ForEach(lines) { line in
                ForEach(line.points) { p in
                    if let low = p.value2 {
                        RuleMark(x: .value("Dag", Self.date(p.day)), yStart: .value("Undre", low), yEnd: .value("Övre", p.value))
                            .foregroundStyle(by: .value("Källa", line.name)).lineStyle(StrokeStyle(lineWidth: compact ? 1 : 1.5)).opacity(0.6)
                        PointMark(x: .value("Dag", Self.date(p.day)), y: .value("Undre", low))
                            .foregroundStyle(by: .value("Källa", line.name)).symbol(by: .value("Källa", line.name)).symbolSize(compact ? 12 : 24)
                    }
                    PointMark(x: .value("Dag", Self.date(p.day)), y: .value(card.name, p.value))
                        .foregroundStyle(by: .value("Källa", line.name)).symbol(by: .value("Källa", line.name))
                        .symbolSize(p.weekly ? (compact ? 22 : 48) : (compact ? 12 : 24))
                        .opacity(p.weekly ? 0.55 : 1)
                }
            }
        }
        .chartForegroundStyleScale(domain: names, range: colours)
        .chartSymbolScale(domain: names, range: shapes)
        .chartYScale(domain: .automatic(includesZero: false))
        // Three labels, not "automatic": on a phone the last one ("sep. 2026") was cut to "sep.…" at the right edge.
        .chartXAxis { if !compact { AxisMarks(values: .automatic(desiredCount: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated).year(), collisionResolution: .greedy) } } }
        .chartYAxis(compact ? .hidden : .automatic)
        .chartLegend(compact || lines.count < 2 ? .hidden : .visible)
        .environment(\.locale, Locale(identifier: "sv_SE"))
        .frame(height: compact ? 56 : 240)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        .accessibilityIdentifier(compact ? "trend-spark-\(card.rawValue)" : "trend-chart-\(card.rawValue)")
    }
}

extension Trend.Card {
    /// An SF Symbol for the card.
    var symbol: String {
        switch self {
        case .restingPulse: return "heart.fill"
        case .vo2max: return "lungs.fill"
        case .hrv: return "waveform.path.ecg"
        case .weight: return "scalemass.fill"
        case .bloodPressure: return "gauge.with.dots.needle.67percent"
        }
    }
}

/// Foundation also has a `Measurement`; this part always means the health record.
typealias HealthMeasurement = HealthCore.Measurement

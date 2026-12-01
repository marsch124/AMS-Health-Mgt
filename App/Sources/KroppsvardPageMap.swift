import SwiftUI
import Charts
import HealthCore

/// The card "Kroppskarta" of ONE person: the map and, under it, the history of the zone that was tapped.
/// (The map draws its own legend; the page adds none.)
struct KroppsvardPageMapCard: View {
    let person: Person
    let title: String
    let open: (KroppsvardPageSheet) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: String?
    private let m = Modules.module("kroppsvard")

    init(person: Person, title: String, open: @escaping (KroppsvardPageSheet) -> Void) {
        self.person = person; self.title = title; self.open = open
        // For screen tests and pictures: "-zone:landrygg" starts with that zone picked.
        var start: String?
        if RunMode.isUITest, let z = RunMode.value("zone"), BodyZone.of(z) != nil { start = z }
        _selected = State(initialValue: start)
    }

    var body: some View {
        let map = KroppsvardRules.map(store.data, person: person.id)
        VaccinCard(module: m, symbol: "figure.stand", title: title, trailing: KroppsvardRules.mapLine(map), titleID: "kroppsvard-map-title") {
            Group {
                #if os(macOS)
                // The Mac (his "Mac first"): the map on the left, the picked place's history beside it — no scrolling to see both.
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        KroppskartaView(shades: map, selected: $selected)
                        hint
                    }
                    .frame(width: 360)
                    VStack(alignment: .leading, spacing: 6) {
                        if let key = selected, BodyZone.of(key) != nil { zoneBlock(key, divider: false) }
                        else {
                            Text("Inget ställe valt").font(.headline).foregroundStyle(.secondary)
                            Text("Klicka på ett ställe på kroppen till vänster. Här visas då smärtan över tid, behandlingarna och anteckningarna för just det stället.")
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                #else
                VStack(alignment: .leading, spacing: 8) {
                    KroppskartaView(shades: map, selected: $selected)
                    hint
                    if let key = selected, BodyZone.of(key) != nil { zoneBlock(key) }
                }
                #endif
            }
            .padding(12)
        }
    }

    private var hint: some View {
        Text("Tryck på ett ställe för att se dess historik.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kroppsvard-map-hint")
    }

    private func zoneBlock(_ key: String, divider: Bool = true) -> some View {
        let d = store.data, p = person.id
        let treatments = KroppsvardRules.treatments(zone: key, d, person: p)
        let notes = KroppsvardRules.painNotes(d, person: p).filter { $0.zone == key }
        let points = KroppsvardRules.points(zone: key, d, person: p)
        return VStack(alignment: .leading, spacing: 6) {
            if divider { Divider() }
            AdaptiveRow(spacing: 8) {
                Text(verbatim: BodyZone.word(key)).font(.headline).foregroundStyle(m.ink(scheme)).accessibilityIdentifier("kroppsvard-zone-title")
                Text(verbatim: KroppsvardRules.zoneLine(zone: key, d, person: p)).font(.footnote).foregroundStyle(.secondary)
            }
            if points.isEmpty && treatments.isEmpty && notes.isEmpty {
                Text("Inget inskrivet för det här stället.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                if points.isEmpty { Text("Ingen smärta inskriven för det här stället.").font(.subheadline).foregroundStyle(.secondary) } else { chart(points) }
                ForEach(treatments) { v in
                    Button { open(.visit(v.id)) } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                DayText(day: v.day)
                                Text(verbatim: v.title.isEmpty ? VisitKind.of(v.kind).word : v.title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                            }
                            let line = [KroppsvardRules.painText(v), NextDay.word(v.nextDay)].filter { !$0.isEmpty }.joined(separator: " · ")
                            if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-zone-visit-\(v.id)")
                }
                ForEach(notes) { n in
                    Button { open(.pain(person: p, zone: key, existing: n)) } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                DayText(day: n.day)
                                Text(verbatim: "\(n.pain) av 10").font(.subheadline.weight(.semibold))
                            }
                            if !n.note.isEmpty { Text(verbatim: RichNote.plain(n.note)).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-zone-pain-\(n.id)")
                }
            }
            twinButtons(key)
        }
    }

    /// 0–10 fixed, a true day axis; a treatment's before and after are two points on the same day.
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
        // At least two months wide, so one day never stretches into hours on the axis.
        .chartXScale(domain: xDomain(dated.map(\.1)))
        .chartYAxis { AxisMarks(values: [0, 5, 10]) }
        .frame(height: 140)
        .accessibilityIdentifier("kroppsvard-zone-chart")
    }

    private func xDomain(_ dates: [Date]) -> ClosedRange<Date> {
        let first = dates.min() ?? Date(), last = dates.max() ?? Date()
        let month: TimeInterval = 30 * 86_400
        guard last.timeIntervalSince(first) < 2 * month else { return first...last }
        let mid = first.addingTimeInterval(last.timeIntervalSince(first) / 2)
        return mid.addingTimeInterval(-month)...mid.addingTimeInterval(month)
    }

    /// Same width, same height: the stack is as tall as the taller button and each button fills it.
    @ViewBuilder private func twinButtons(_ key: String) -> some View {
        let pain = Button { open(.pain(person: person.id, zone: key, existing: nil)) } label: {
            Label("Skriv in smärta här", systemImage: "waveform.path.ecg").font(.subheadline.weight(.semibold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).frame(maxHeight: .infinity)
        }
        .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("kroppsvard-zone-pain")
        let add = Button { open(.treatment(existing: nil, person: person.id, zones: [key])) } label: {
            Label("Lägg till behandling här", systemImage: "plus").font(.subheadline.weight(.semibold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).padding(.horizontal, 6).foregroundStyle(m.ink(scheme))
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-zone-add")
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) { pain; add }
        } else {
            HStack(spacing: 8) { pain.frame(maxWidth: .infinity); add.frame(maxWidth: .infinity) }.fixedSize(horizontal: false, vertical: true)
        }
    }
}

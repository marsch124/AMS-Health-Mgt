import SwiftUI
import HealthCore

/// The card "Tandkarta" of ONE person: the chart and, under it, the history of the tooth that was tapped.
struct TandvardPageChartCard: View {
    let person: Person
    let title: String
    let open: (TandvardPageSheet) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: Int?
    private let m = Modules.module("tandvard")

    init(person: Person, title: String, open: @escaping (TandvardPageSheet) -> Void) {
        self.person = person; self.title = title; self.open = open
        // For screen tests and pictures: "-tooth:36" starts with that tooth picked.
        var start: Int?
        if RunMode.isUITest, let t = RunMode.value("tooth").flatMap({ Int($0) }), TandvardRules.isTooth(t) { start = t }
        _selected = State(initialValue: start)
    }

    var body: some View {
        let chart = TandvardRules.chart(store.data, person: person.id)
        VaccinCard(module: m, symbol: "mouth", title: title, trailing: TandvardRules.chartLine(chart), titleID: "tandvard-chart-title") {
            VStack(alignment: .leading, spacing: 8) {
                TandkartaView(teeth: chart, selected: $selected)
                Text("Tryck på en tand för att se dess historik.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("tandvard-chart-hint")
                if let fdi = selected, let info = chart.first(where: { $0.fdi == fdi }) { toothBlock(info) }
            }
            .padding(12)
        }
    }

    private func toothBlock(_ info: ToothInfo) -> some View {
        let fdi = info.fdi
        let works = TandvardRules.works(for: fdi, store.data, person: person.id)
        let record = TandvardRules.toothRecord(fdi, store.data, person: person.id)
        let note = record?.note.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return VStack(alignment: .leading, spacing: 6) {
            Divider()
            AdaptiveRow(spacing: 8) {
                Text("Tand \(fdi)").font(.headline).foregroundStyle(m.ink(scheme)).accessibilityIdentifier("tandvard-tooth-title")
                Text(verbatim: TandvardRules.place(fdi) + " · " + TandvardRules.sort(fdi) + " · " + TandvardRules.events(info.count)).font(.footnote).foregroundStyle(.secondary)
            }
            if !info.state.isEmpty { Text(ToothState.word(info.state)).font(.subheadline.weight(.semibold)) }
            if !note.isEmpty { RichNoteView(text: note, module: m, context: "Tand \(fdi)").font(.subheadline).foregroundStyle(.secondary) }
            if works.isEmpty {
                Text("Inget inskrivet för den här tanden.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(works) { w in
                    Button { open(.work(existing: w, person: person.id, teeth: [], visit: "")) } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: Day.shown(w.day)).font(.subheadline).monospacedDigit().lineLimit(1).fixedSize()
                                Text(verbatim: TandvardRules.titleText(w)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                            }
                            let detail = TandvardRules.detailText(w)
                            if !detail.isEmpty { Text(verbatim: detail).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("tandvard-tooth-work-\(w.id)")
                }
            }
            twinButtons(fdi)
        }
    }

    /// Same width, same height: the stack is as tall as the taller button and each button fills it.
    @ViewBuilder private func twinButtons(_ fdi: Int) -> some View {
        let add = Button { open(.work(existing: nil, person: person.id, teeth: [fdi], visit: "")) } label: {
            Text("Lägg till åtgärd på tand \(fdi)").font(.subheadline.weight(.semibold)).multilineTextAlignment(.center).frame(maxHeight: .infinity)
        }
        .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("tandvard-tooth-add")
        let edit = Button { open(.tooth(person: person.id, fdi: fdi)) } label: {
            Text("Ändra tanden").font(.subheadline.weight(.semibold)).multilineTextAlignment(.center).foregroundStyle(m.ink(scheme))
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("tandvard-tooth-edit")
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) { add; edit }
        } else {
            HStack(spacing: 8) { add.frame(maxWidth: .infinity); edit.frame(maxWidth: .infinity) }.fixedSize(horizontal: false, vertical: true)
        }
    }
}

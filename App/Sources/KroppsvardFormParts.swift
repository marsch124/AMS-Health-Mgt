import SwiftUI
import HealthCore
#if os(iOS)
import UIKit
#else
import AppKit
#endif

// Pieces the Kroppsvård sheets share (0.7, "kroppform" lane): the day row with Apple's calendar, the 0–10 row,
// the zone picker under a small body map, and a picture thumbnail.

func kfTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

enum KroppsvardFormDays {
    /// Days are Swedish calendar days everywhere in the app; the picker must count the same way.
    static let stockholm = TimeZone(identifier: "Europe/Stockholm") ?? .current
    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = stockholm; c.locale = Locale(identifier: "sv_SE"); return c }
}

/// "Dag" shown as 2026-12-01; a tap opens Apple's calendar right under the row (the way Tandvård's form does it).
/// An old record whose day is only a month or a year keeps it as text (a date picker would invent a day).
struct KroppsvardDayRow: View {
    let label: String
    @Binding var date: Date
    @Binding var partial: String
    let fieldID: String
    /// The part whose colour the calendar toggle takes (Kroppsvård, Sinne …).
    var m: Module = Modules.module("kroppsvard")
    @State private var open = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if partial.isEmpty {
            LabeledContent(label) {
                Button { withAnimation { open.toggle() } } label: {
                    Text(verbatim: Day.text(date)).monospacedDigit()
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain).foregroundStyle(open ? m.ink(scheme) : Color.primary)
                .accessibilityIdentifier(fieldID)
            }
            if open {
                DatePicker(label, selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden()
                    .environment(\.locale, Locale(identifier: "sv_SE")).environment(\.timeZone, KroppsvardFormDays.stockholm).environment(\.calendar, KroppsvardFormDays.calendar)
                    .accessibilityIdentifier(fieldID + "-calendar")
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                TypingRow(label) {
                    TextField("", text: $partial, prompt: Text("ÅÅÅÅ-MM-DD")).multilineTextAlignment(.leading).autocorrectionDisabled()
                        .accessibilityIdentifier(fieldID)
                }
                if !Day.isValid(kfTrim(partial)) { Text("Skriv ÅÅÅÅ-MM-DD.").font(.footnote).foregroundStyle(.secondary) }
            }
        }
    }
    static func isOK(partial: String) -> Bool { partial.isEmpty || Day.isValid(kfTrim(partial)) }
    static func load(_ day: String, date: inout Date, partial: inout String) {
        if Day.isExact(day), let d = Day.date(day) { date = d; partial = "" } else if !day.isEmpty { partial = day }
    }
}

/// 0–10 as the person feels it: a slider with the number beside it.
struct KroppsvardPainRow: View {
    let label: String
    @Binding var value: Int
    let fieldID: String
    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 10) {
                Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }), in: 0...10, step: 1)
                    .frame(minWidth: 120, maxWidth: 220)
                    .accessibilityLabel(label).accessibilityValue("\(value) av 10")
                    .accessibilityIdentifier(fieldID)
                Text(verbatim: String(value)).font(.headline).monospacedDigit().frame(minWidth: 26, alignment: .trailing)
            }
        }
    }
}

/// A pain figure that may stay empty: a switch "Skriv in", then the slider.
struct KroppsvardOptionalPainRow: View {
    let label: String
    @Binding var on: Bool
    @Binding var value: Int
    let fieldID: String
    var body: some View {
        Toggle(label, isOn: $on.animation()).accessibilityIdentifier(fieldID + "-on")
        if on { KroppsvardPainRow(label: "Hur ont", value: $value, fieldID: fieldID) }
    }
}

/// The small body map with the chosen places as words under it.
struct KroppsvardZonePicker: View {
    let personID: String
    @Binding var zones: Set<String>
    let fieldID: String
    @EnvironmentObject private var store: Store
    private var ordered: [String] { BodyZone.all.map(\.key).filter { zones.contains($0) } + zones.filter { BodyZone.of($0) == nil }.sorted() }
    var body: some View {
        KroppskartaView(shades: [:], selected: .constant(nil), picked: $zones, compact: true)
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: ordered.isEmpty ? "Inget ställe valt" : BodyZone.words(ordered)).font(.subheadline.weight(.semibold))
                .foregroundStyle(ordered.isEmpty ? .secondary : .primary)
                .accessibilityIdentifier(fieldID + "-read")
            Spacer()
            if !zones.isEmpty { Button("Rensa") { zones = [] }.buttonStyle(.borderless).accessibilityIdentifier(fieldID + "-clear") }
        }
    }
}

/// The image of a paper as a small square (a PDF shows a page symbol).
struct KroppsvardThumb: View {
    let paperID: String
    var size: CGFloat = 56
    @EnvironmentObject private var store: Store
    @State private var image: Image?
    var body: some View {
        Group {
            if let image { image.resizable().scaledToFill() }
            else { Image(systemName: "doc").foregroundStyle(.secondary) }
        }
        .frame(width: size, height: size).background(Color.primary.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: paperID) {
            guard let p = store.data.paper(paperID), let bytes = store.papers.read(p) else { return }
            #if os(iOS)
            if let i = UIImage(data: bytes) { image = Image(uiImage: i) }
            #else
            if let i = NSImage(data: bytes) { image = Image(nsImage: i) }
            #endif
        }
        .accessibilityHidden(true)
    }
}

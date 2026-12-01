import SwiftUI
import HealthCore

/// The tooth chart of ONE person (0.6, the owner's pick "Bågar"): two arches, as if looking into the mouth, drawn
/// the way the DENTIST sees the person — the person's right side is on the left. Each tooth is a button with its
/// FDI number; a tap picks it (a second tap lets go) and the page shows its history under the chart.
/// A drawing, not an icon: three looks only — plain (there, nothing written), tinted (has history), dashed (not there).
struct TandkartaView: View {
    /// All 32 teeth of one person, from `TandvardRules.chart`.
    let teeth: [ToothInfo]
    /// The tooth the person tapped (nil = none). A second tap on the same tooth clears it.
    @Binding var selected: Int?
    /// The form's way of using the chart (0.6.1): a tap adds a tooth to this set, a second tap takes it away.
    /// nil = the page's way (one tooth, `selected`).
    var picked: Binding<Set<Int>>? = nil
    /// Smaller and without the legend — inside a form.
    var compact = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let m = Modules.module("tandvard")

    // The drawing is laid out on a 370 × 385 sheet and scaled to the width it gets (at most 430 pt wide).
    private static let sheet = CGSize(width: 370, height: 385)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let s = geo.size.width / Self.sheet.width
                ZStack {
                    label("Överkäke", x: 185, y: 118, s)
                    label("Underkäke", x: 185, y: 268, s)
                    label("Höger", x: 185 - 46, y: 193, s)
                    label("Vänster", x: 185 + 46, y: 193, s)
                    Path { p in p.move(to: CGPoint(x: 185 * s, y: 178 * s)); p.addLine(to: CGPoint(x: 185 * s, y: 208 * s)) }
                        .stroke(Color.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    ForEach(teeth) { t in
                        if let spot = Self.spot(t.fdi) { tooth(t, spot, s) }
                    }
                }
            }
            .aspectRatio(Self.sheet.width / Self.sheet.height, contentMode: .fit)
            .frame(maxWidth: compact ? 330 : 430)
            .frame(maxWidth: .infinity)
            if !compact { legend }
            Text("Kartan visas som tandläkaren ser dig: din högra sida står till vänster.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("tandkarta-sides")
        }
    }

    private func label(_ text: String, x: CGFloat, y: CGFloat, _ s: CGFloat) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).dynamicTypeSize(...DynamicTypeSize.xLarge)
            .position(x: x * s, y: y * s).accessibilityHidden(true)
    }

    /// Where a tooth stands on the sheet, how it is turned, and how wide it is (back teeth are wider).
    private struct Spot { let x: CGFloat, y: CGFloat, turn: Double, width: CGFloat }
    private static func spot(_ fdi: Int) -> Spot? {
        let upper = TandvardRules.upper.firstIndex(of: fdi), lower = TandvardRules.lower.firstIndex(of: fdi)
        guard let i = upper ?? lower else { return nil }
        let up = upper != nil
        let cx = 185.0, rx = 140.0, ry = 150.0, cy = up ? 170.0 : 215.0, sign = up ? -1.0 : 1.0
        let t = Double.pi * (Double(i) + 0.5) / 16          // 0 … π, from the left of the sheet to the right
        let place = fdi % 10
        let width: CGFloat = place >= 6 ? 32 : place >= 4 ? 27 : place == 3 ? 25 : 24
        return Spot(x: cx - rx * cos(t), y: cy + sign * ry * sin(t), turn: atan2(sign * ry * cos(t), rx * sin(t)) * 180 / .pi, width: width)
    }

    private func tooth(_ t: ToothInfo, _ spot: Spot, _ s: CGFloat) -> some View {
        let picked = self.picked?.wrappedValue.contains(t.fdi) ?? (selected == t.fdi)
        let ink = m.ink(scheme)
        let shape = RoundedRectangle(cornerRadius: 9 * s, style: .continuous)
        return Button {
            let change = {
                if let set = self.picked {
                    if picked { set.wrappedValue.remove(t.fdi) } else { set.wrappedValue.insert(t.fdi) }
                } else {
                    selected = picked ? nil : t.fdi
                }
            }
            if reduceMotion { change() } else { withAnimation(.snappy(duration: 0.18)) { change() } }
        } label: {
            ZStack {
                Group {
                    if picked {
                        shape.fill(m.fill)
                    } else if t.isGone {
                        shape.strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1.3, dash: [3, 3]))
                    } else if t.hasHistory {
                        shape.fill(ink.opacity(scheme == .dark ? 0.28 : 0.16)).overlay(shape.strokeBorder(ink, lineWidth: 1.6))
                    } else {
                        shape.fill(Color.primary.opacity(scheme == .dark ? 0.10 : 0.03)).overlay(shape.strokeBorder(Color.secondary.opacity(0.5), lineWidth: 1.2))
                    }
                }
                .frame(width: spot.width * s, height: 30 * s)
                .rotationEffect(.degrees(spot.turn))
                Text(verbatim: String(t.fdi)).font(.caption.weight(.semibold)).monospacedDigit()
                    .dynamicTypeSize(...DynamicTypeSize.large).minimumScaleFactor(0.7).lineLimit(1)
                    .foregroundStyle(picked ? Color.white : t.isGone ? Color.secondary : t.hasHistory ? ink : Color.primary)
            }
            // The tooth is about 30 pt; the place a finger may land is 44 pt deep across the arch.
            .frame(width: max(spot.width * s, 30), height: 44)
            .contentShape(Rectangle().rotation(.degrees(spot.turn)))
            .scaleEffect(picked && !reduceMotion ? 1.12 : 1)
        }
        .buttonStyle(.plain)
        .position(x: spot.x * s, y: spot.y * s)
        .zIndex(picked ? 1 : 0)
        .accessibilityLabel(TandvardRules.spoken(t))
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("tandkarta-tooth-\(t.fdi)")
    }

    /// What the three looks mean, in words, right under the chart.
    private var legend: some View {
        let ink = m.ink(scheme)
        let box = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return AdaptiveRow(spacing: 14) {
            key(Mark.toothHistory.word) { box.fill(ink.opacity(scheme == .dark ? 0.28 : 0.16)).overlay(box.strokeBorder(ink, lineWidth: 1.4)) }
            key(Mark.toothGone.word) { box.strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2.5])) }
            key("Vald tand") { box.fill(m.fill) }
        }
    }
    private func key<S: View>(_ word: String, @ViewBuilder _ swatch: () -> S) -> some View {
        HStack(spacing: 5) {
            swatch().frame(width: 15, height: 15).accessibilityHidden(true)
            Text(word).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

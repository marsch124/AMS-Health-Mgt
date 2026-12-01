import SwiftUI
import HealthCore

/// The body map of ONE person (0.7, the owner's pick "Zoner"): the front and the back side by side, cut into the
/// named zones of `BodyZone.all`. Each zone is a button coloured by the latest pain written for it (`ZoneShade`):
/// light, middle or full orange for 1–3, 4–6 and 7–10 within a year, grey for "Har historik", plain when nothing is
/// written. The picked zone gets a thick outline. A zone seen from both sides (a shoulder, a knee) is one zone.
/// The front shows the person facing you (their right side on your left); the back shows their back (right on the right).
struct KroppskartaView: View {
    /// `KroppsvardRules.map(data, person:)`.
    let shades: [String: ZoneShade]
    /// The page's way: one zone; a second tap lets go.
    @Binding var selected: String?
    /// The form's way: a tap adds a zone, a second tap takes it away. nil = the page's way.
    var picked: Binding<Set<String>>? = nil
    /// Smaller and without the legend — inside a form.
    var compact = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let m = Modules.module("kroppsvard")

    // Two figures of 100 × 220 on one sheet, a word above each and the sides under the feet.
    private static let sheet = CGSize(width: 236, height: 254)
    private static let frontX: CGFloat = 4, backX: CGFloat = 132, topY: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let s = geo.size.width / Self.sheet.width
                ZStack(alignment: .topLeading) {
                    caption("Framsida", x: Self.frontX + 50, y: 7, s)
                    caption("Baksida", x: Self.backX + 50, y: 7, s)
                    ForEach(BodyZone.all) { z in
                        if let r = z.front { zone(z, r, ox: Self.frontX, view: "framsida", s) }
                        if let r = z.back { zone(z, r, ox: Self.backX, view: "baksida", s) }
                    }
                    side("höger", x: Self.frontX + 16, s); side("vänster", x: Self.frontX + 84, s)
                    side("vänster", x: Self.backX + 16, s); side("höger", x: Self.backX + 84, s)
                }
            }
            .aspectRatio(Self.sheet.width / Self.sheet.height, contentMode: .fit)
            .frame(maxWidth: compact ? 300 : 440)
            .frame(maxWidth: .infinity)
            if !compact {
                legend
                Text("Framsidan visas som när någon står framför dig, baksidan som när du ser ryggen.")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("kroppskarta-sides")
            }
        }
    }

    private func caption(_ text: String, x: CGFloat, y: CGFloat, _ s: CGFloat) -> some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).dynamicTypeSize(...DynamicTypeSize.xLarge)
            .position(x: x * s, y: y * s).accessibilityHidden(true)
    }
    private func side(_ text: String, x: CGFloat, _ s: CGFloat) -> some View {
        Text(text).font(.caption2).foregroundStyle(.secondary).dynamicTypeSize(...DynamicTypeSize.large).lineLimit(1).fixedSize()
            .position(x: x * s, y: (Self.topY + 228) * s).accessibilityHidden(true)
    }

    private func isPicked(_ key: String) -> Bool { picked?.wrappedValue.contains(key) ?? (selected == key) }

    private func fill(_ shade: ZoneShade) -> Color {
        let ink = m.ink(scheme)
        switch shade {
        case .none: return Color.primary.opacity(scheme == .dark ? 0.07 : 0.03)
        case .history: return Color.secondary.opacity(scheme == .dark ? 0.62 : 0.42)
        case .low: return ink.opacity(scheme == .dark ? 0.32 : 0.22)
        case .mid: return ink.opacity(scheme == .dark ? 0.60 : 0.50)
        case .high: return ink.opacity(0.9)
        }
    }
    private func shadeWord(_ shade: ZoneShade) -> String {
        switch shade {
        case .none: return "inget inskrivet"
        case .history: return "har historik"
        case .low: return "senaste smärtan 1 till 3"
        case .mid: return "senaste smärtan 4 till 6"
        case .high: return "senaste smärtan 7 till 10"
        }
    }

    private func zone(_ z: BodyZone, _ r: ZoneRect, ox: CGFloat, view: String, _ s: CGFloat) -> some View {
        let shade = shades[z.key] ?? .none
        let on = isPicked(z.key)
        // The head is round; every other zone a soft rectangle. A hairline gap keeps neighbours apart.
        // Head and limbs are capsules, the trunk soft rectangles — so the figure reads as a body, not a grid.
        let trunk = ["brost", "mage", "skuldra", "brostrygg", "landrygg", "sate", "ljumske"].contains(z.key.split(separator: "-").first.map(String.init) ?? z.key)
        let corner = trunk ? min(7, min(r.w, r.h) / 2.2) : min(r.w, r.h) / 2
        let shape = RoundedRectangle(cornerRadius: corner * s, style: .continuous)
        let w = max(CGFloat(r.w) - 0.8, 1) * s, h = max(CGFloat(r.h) - 0.8, 1) * s
        return Button {
            let change = {
                if let set = self.picked {
                    if on { set.wrappedValue.remove(z.key) } else { set.wrappedValue.insert(z.key) }
                } else {
                    selected = on ? nil : z.key
                }
            }
            if reduceMotion { change() } else { withAnimation(.snappy(duration: 0.18)) { change() } }
        } label: {
            shape.fill(fill(shade))
                .overlay(shape.strokeBorder(on ? Color.primary : Color.secondary.opacity(shade == .none ? 0.35 : 0.2), lineWidth: on ? 2.4 : 0.7))
                .frame(width: w, height: h)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .position(x: (ox + CGFloat(r.midX)) * s, y: (Self.topY + CGFloat(r.y + r.h / 2)) * s)
        .zIndex(on ? 1 : 0)
        .help(z.fullWord)
        .accessibilityLabel("\(z.fullWord), \(view), \(shadeWord(shade))")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("zone-\(z.key)-\(view)")
    }

    /// What the looks mean, in words, right under the map.
    private var legend: some View {
        let box = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return AdaptiveRow(spacing: 14) {
            key("1–3") { box.fill(fill(.low)) }
            key("4–6") { box.fill(fill(.mid)) }
            key("7–10") { box.fill(fill(.high)) }
            key("Har historik") { box.fill(fill(.history)) }
            key("Valt ställe") { box.fill(fill(.none)).overlay(box.strokeBorder(Color.primary, lineWidth: 2)) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kroppskarta-legend")
    }
    private func key<S: View>(_ word: String, @ViewBuilder _ swatch: () -> S) -> some View {
        HStack(spacing: 5) {
            swatch().frame(width: 15, height: 15).accessibilityHidden(true)
            Text(word).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

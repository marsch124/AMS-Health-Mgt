import SwiftUI
import HealthCore

/// The body map of Hud (1.1): the same zones and the same drawing as `KroppskartaView`, front and back, but coloured
/// by marks and flare-ups instead of pain. A zone with marks gets the part colour as a tint with the NUMBER of marks
/// drawn on it; a zone with a flare-up going on gets a stronger fill; the picked zone gets a thick outline.
/// The front shows the person facing you (their right side on your left); the back shows their back.
struct HudKartaView: View {
    /// `HudRules.map(data, person:)`; empty in a form.
    var zones: [String: HudZone] = [:]
    /// The page's way (and the mark form's): one zone; a second tap lets go.
    @Binding var selected: String?
    /// "framsida" or "baksida": the side of the figure that was tapped last (the mark form stores it).
    var selectedView: Binding<String>? = nil
    /// The flare and sunburn forms' way: a tap adds a zone, a second tap takes it away. nil = the page's way.
    var picked: Binding<Set<String>>? = nil
    /// Smaller and without the legend — inside a form.
    var compact = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let m = Modules.module("hud")

    // Same sheet as KroppskartaView: two figures of 100 × 220, a word above each, the sides under the feet.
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
                    .accessibilityIdentifier("hud-map-sides")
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

    private func isPicked(_ key: String, view: String) -> Bool {
        if let picked { return picked.wrappedValue.contains(key) }
        guard selected == key else { return false }
        // A zone seen from both sides: only the side that was tapped gets the outline (when the caller tracks the side).
        if let v = selectedView, BodyZone.of(key)?.front != nil, BodyZone.of(key)?.back != nil { return v.wrappedValue == view }
        return true
    }

    private func fill(_ z: HudZone?) -> Color {
        let ink = m.ink(scheme)
        guard let z else { return Color.primary.opacity(scheme == .dark ? 0.07 : 0.03) }
        if z.flareNow { return ink.opacity(scheme == .dark ? 0.78 : 0.85) }
        if z.marks > 0 { return ink.opacity(scheme == .dark ? 0.34 : 0.24) }
        return Color.primary.opacity(scheme == .dark ? 0.07 : 0.03)
    }
    private func zoneWord(_ z: HudZone?) -> String {
        guard let z else { return "inget inskrivet" }
        var parts: [String] = []
        if z.marks > 0 { parts.append(z.marks == 1 ? "1 märke" : "\(z.marks) märken") }
        if z.flareNow { parts.append("besvär nu") }
        return parts.isEmpty ? "inget inskrivet" : parts.joined(separator: ", ")
    }

    private func zone(_ z: BodyZone, _ r: ZoneRect, ox: CGFloat, view: String, _ s: CGFloat) -> some View {
        let info = zones[z.key]
        let on = isPicked(z.key, view: view)
        let trunk = ["brost", "mage", "skuldra", "brostrygg", "landrygg", "sate", "ljumske"].contains(z.key.split(separator: "-").first.map(String.init) ?? z.key)
        let corner = trunk ? min(7, min(r.w, r.h) / 2.2) : min(r.w, r.h) / 2
        let shape = RoundedRectangle(cornerRadius: corner * s, style: .continuous)
        let w = max(CGFloat(r.w) - 0.8, 1) * s, h = max(CGFloat(r.h) - 0.8, 1) * s
        let hasInk = (info?.marks ?? 0) > 0 || info?.flareNow == true
        return Button {
            let change = {
                if let set = self.picked {
                    if set.wrappedValue.contains(z.key) { set.wrappedValue.remove(z.key) } else { set.wrappedValue.insert(z.key) }
                } else {
                    if on { selected = nil } else { selected = z.key; selectedView?.wrappedValue = view }
                }
            }
            if reduceMotion { change() } else { withAnimation(.snappy(duration: 0.18)) { change() } }
        } label: {
            shape.fill(fill(info))
                .overlay(shape.strokeBorder(on ? Color.primary : Color.secondary.opacity(hasInk ? 0.2 : 0.35), lineWidth: on ? 2.4 : 0.7))
                .overlay {
                    if let n = info?.marks, n > 0 {
                        Text(verbatim: String(n)).font(.caption2.weight(.bold)).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                            .dynamicTypeSize(...DynamicTypeSize.large)
                            .foregroundStyle(info?.flareNow == true ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                    }
                }
                .frame(width: w, height: h)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .position(x: (ox + CGFloat(r.midX)) * s, y: (Self.topY + CGFloat(r.y + r.h / 2)) * s)
        .zIndex(on ? 1 : 0)
        .help(z.fullWord)
        .accessibilityLabel("\(z.fullWord), \(view), \(zoneWord(info))")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("hudzone-\(z.key)-\(view)")
    }

    /// What the looks mean, in words, right under the map.
    private var legend: some View {
        let box = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return AdaptiveRow(spacing: 14) {
            key("Har märken (siffran = antal)") { box.fill(fill(HudZone(marks: 1))) }
            key("Besvär nu") { box.fill(fill(HudZone(marks: 0, flareNow: true))) }
            key("Valt ställe") { box.fill(fill(nil)).overlay(box.strokeBorder(Color.primary, lineWidth: 2)) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("hud-map-legend")
    }
    private func key<S: View>(_ word: String, @ViewBuilder _ swatch: () -> S) -> some View {
        HStack(spacing: 5) {
            swatch().frame(width: 15, height: 15).accessibilityHidden(true)
            Text(word).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The small map with the chosen places as words under it (forms). One zone (`one`) or several (`many`).
struct HudZonePicker: View {
    /// Several places (flare-up, sunburn): a set. Nil = one place (a mark): use `one` and `view`.
    var many: Binding<Set<String>>? = nil
    var one: Binding<String?>? = nil
    var view: Binding<String>? = nil
    let fieldID: String

    private var words: String {
        if let many {
            let ordered = BodyZone.all.map(\.key).filter { many.wrappedValue.contains($0) } + many.wrappedValue.filter { BodyZone.of($0) == nil }.sorted()
            return ordered.isEmpty ? "" : BodyZone.words(ordered)
        }
        if let z = one?.wrappedValue { return BodyZone.word(z) + (view.map { " · " + $0.wrappedValue } ?? "") }
        return ""
    }
    var body: some View {
        Group {
            if let many { HudKartaView(selected: .constant(nil), picked: many, compact: true) }
            else { HudKartaView(selected: one ?? .constant(nil), selectedView: view, compact: true) }
        }
        .accessibilityIdentifier(fieldID)
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: words.isEmpty ? "Inget ställe valt" : words).font(.subheadline.weight(.semibold))
                .foregroundStyle(words.isEmpty ? .secondary : .primary).accessibilityIdentifier(fieldID + "-read")
            Spacer()
            if !words.isEmpty {
                Button("Rensa") { many?.wrappedValue = []; one?.wrappedValue = nil }.buttonStyle(.borderless).accessibilityIdentifier(fieldID + "-clear")
            }
        }
    }
}

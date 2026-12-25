import SwiftUI
import HealthCore

// "Mac first" (0.7.2): every part uses the wide Mac window side by side, as Kroppsvård has since 0.7.
// - `MacSplit`: a part with a list and a detail page shows the list on the left and the chosen item on the right.
//   Rows use `PickLink` instead of `NavigationLink`: on the wide Mac it picks, everywhere else it opens a new page.
// - `MacColumns`: a part without detail pages puts its main list on the left and its smaller cards in a side column.
// The iPhone (and a narrow Mac window) keeps one column and ordinary pages.

private struct MacPickKey: EnvironmentKey { static let defaultValue: Binding<AnyHashable?>? = nil }
private struct SideColumnKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// True inside `MacColumns`' narrow side column: rows stack there instead of spreading into table columns.
    var inSideColumn: Bool {
        get { self[SideColumnKey.self] }
        set { self[SideColumnKey.self] = newValue }
    }
    /// Set by `MacSplit` when the detail opens beside the list.
    var macPick: Binding<AnyHashable?>? {
        get { self[MacPickKey.self] }
        set { self[MacPickKey.self] = newValue }
    }
}

/// A row that opens an item: beside the list on the wide Mac, as a new page elsewhere.
struct PickLink<Value: Hashable, Content: View>: View {
    let value: Value
    @ViewBuilder let label: () -> Content
    @Environment(\.macPick) private var pick
    @Environment(\.partInk) private var ink
    init(value: Value, @ViewBuilder label: @escaping () -> Content) { self.value = value; self.label = label }
    var body: some View {
        if let pick {
            let on = pick.wrappedValue == AnyHashable(value)
            // The picked row: a wash of the part's colour with a bar of it on the left; the others answer the pointer.
            Button { pick.wrappedValue = AnyHashable(value) } label: {
                label()
                    .background((ink ?? Color.primary).opacity(on ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(alignment: .leading) { if on { Capsule().fill(ink ?? Color.primary).frame(width: 3).padding(.vertical, 3) } }
                    .hoverWash()
                    .animation(Look.quick, value: on)
            }
        } else {
            NavigationLink(value: value, label: label)
        }
    }
}

/// List left, chosen item right (Mac, page at least `minWide` wide); the list alone elsewhere.
struct MacSplit<ListPart: View, Detail: View>: View {
    @Binding var picked: AnyHashable?
    /// Shown on the right while nothing is chosen, e.g. "Klicka på ett läkemedel till vänster …".
    let hint: String
    /// Every item the list shows, in the list's order: the first one opens at once ("Öppna det första direkt", Mac).
    var available: [AnyHashable] = []
    var listWidth: CGFloat = 400
    @ViewBuilder let list: () -> ListPart
    @ViewBuilder let detail: (AnyHashable) -> Detail
    @State private var width: CGFloat = 0
    #if os(macOS)
    @AppStorage("macOpenFirst") private var openFirst = true
    private func applyOpenFirst() {
        guard width >= Self.minWide else { return }
        let next = MacPick.initial(current: picked, available: available, openFirst: openFirst)
        if next != picked { picked = next }
    }
    #endif
    static var minWide: CGFloat { 800 }

    var body: some View {
        #if os(macOS)
        Group {
            if width >= Self.minWide {
                HStack(spacing: 0) {
                    list().frame(width: listWidth).environment(\.macPick, $picked)
                    Divider()
                    Group {
                        if let p = picked { detail(p).id(p).environment(\.macPick, nil) }
                        else {
                            ScrollView {   // like the list beside it: keeps clear of the title bar
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Inget valt").font(.headline).fontDesign(.rounded).foregroundStyle(.secondary)
                                Text(hint).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(16).frame(maxWidth: .infinity, alignment: .topLeading)
                            .accessibilityIdentifier("mac-split-hint")
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            } else {
                list()
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onAppear { applyOpenFirst() }
        .onChange(of: width) { applyOpenFirst() }
        .onChange(of: available) { applyOpenFirst() }
        .onChange(of: openFirst) { applyOpenFirst() }
        #else
        list()
        #endif
    }
}

/// Main cards left, smaller cards in a side column on the right (Mac, wide); one column elsewhere — same order as before.
struct MacColumns<Main: View, Side: View>: View {
    var sideWidth: CGFloat = 300
    /// One column (iPhone, narrow window): the side cards first, as the page had them before 0.7.2.
    var sideFirst = false
    /// false: nothing for the side column right now — the main cards take the whole width.
    var hasSide = true
    @ViewBuilder let main: () -> Main
    @ViewBuilder let side: () -> Side
    static var minWide: CGFloat { 880 }
    /// Whether a page this wide shows the side column (Mac only).
    static func sideBySide(_ width: CGFloat) -> Bool {
        #if os(macOS)
        return width >= minWide
        #else
        return false
        #endif
    }
    var body: some View {
        #if os(macOS)
        if !hasSide { VStack(alignment: .leading, spacing: 12) { main() } } else {
        SideColumnLayout(sideWidth: sideWidth, minWide: Self.minWide) {
            VStack(alignment: .leading, spacing: 12) { main() }
            VStack(alignment: .leading, spacing: 12) { side() }.environment(\.inSideColumn, true)
        }
        }
        #else
        VStack(alignment: .leading, spacing: 12) { if sideFirst { side(); main() } else { main(); side() } }
        #endif
    }
}

/// Two children: side by side (the second one `sideWidth` wide) when the offered width allows, else one under the other.
struct SideColumnLayout: Layout {
    var sideWidth: CGFloat
    var minWide: CGFloat
    var gap: CGFloat = 14

    private func sideBySide(_ w: CGFloat, _ subviews: Subviews) -> Bool { w >= minWide && subviews.count == 2 }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 600
        if sideBySide(w, subviews) {
            let a = subviews[0].sizeThatFits(.init(width: w - sideWidth - gap, height: nil)).height
            let b = subviews[1].sizeThatFits(.init(width: sideWidth, height: nil)).height
            return CGSize(width: w, height: max(a, b))
        }
        let hs = subviews.map { $0.sizeThatFits(.init(width: w, height: nil)).height }
        return CGSize(width: w, height: hs.reduce(0, +) + gap * CGFloat(max(0, hs.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if sideBySide(bounds.width, subviews) {
            let mw = bounds.width - sideWidth - gap
            subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: .init(width: mw, height: nil))
            subviews[1].place(at: CGPoint(x: bounds.minX + mw + gap, y: bounds.minY), anchor: .topLeading, proposal: .init(width: sideWidth, height: nil))
            return
        }
        var y = bounds.minY
        for s in subviews {
            let h = s.sizeThatFits(.init(width: bounds.width, height: nil)).height
            s.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: .init(width: bounds.width, height: h))
            y += h + gap
        }
    }
}

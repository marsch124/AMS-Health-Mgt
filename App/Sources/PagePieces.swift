import SwiftUI
import QuickLook
import HealthCore

// The shared pieces every rebuilt page is made of (Vaccin, Tidslinje, Dokument, Livslängd, Kontakter, Profil):
// tiles on top, cards with a heading in the part's colour, rows in columns that stack on an iPhone.

extension Look {
    /// Amber: "something is missing here — fill it in". Its only meaning in the app.
    static func missing(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? Guide.missingNightHex : Guide.missingDayHex) }
}

extension View {
    func vaccinCardLook() -> some View { lifted() }
}

/// A card: a lifted surface whose head carries its own colour — a badge with the symbol, the title in that colour and a pale wash.
struct VaccinCard<Content: View>: View {
    let module: Module
    let symbol: String
    let title: String
    var trailing: String = ""
    var titleID: String = ""
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let hue = CardHue.of(symbol: symbol, module: module)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                if !symbol.isEmpty { IconBadge(symbol: symbol, colour: hue.fill) }
                Text(verbatim: title).accessibilityIdentifier(titleID)
                    .font(.subheadline.weight(.bold)).fontDesign(.rounded).foregroundStyle(hue.ink(scheme))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !trailing.isEmpty { Text(trailing).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(hue.ink(scheme).opacity(scheme == .dark ? 0.13 : 0.08))
            Rectangle().fill(hue.ink(scheme).opacity(0.22)).frame(height: 1)
            content()
        }
        .vaccinCardLook()
    }
}

/// A big number with its words right beside it. In a page's head band it is white on the part's colour and the first
/// one leads; a figure that asks for something (amber) stands on a white plate so it is seen at once.
struct VaccinTile: View {
    let value: String
    let word: String
    var tint: Color = .primary
    let id: String
    @Environment(\.inTileBand) private var inBand
    @Environment(\.tileLead) private var lead
    private var asks: Bool { tint != .primary }
    var body: some View {
        VStack(alignment: .leading, spacing: inBand ? 1 : 0) {
            figure
            // A single long word ("överkänsligheter") must never break mid-word: it stays on one line and shrinks a little.
            if word.contains(" ") { Text(word).font(.footnote).foregroundStyle(wordStyle).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true) }
            else { Text(word).font(.footnote).foregroundStyle(wordStyle).lineLimit(1).minimumScaleFactor(0.7) }
        }
        .padding(.horizontal, 12).padding(.vertical, inBand ? 8 : 6)
        .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity, alignment: .topLeading)
        .modifier(TileSurface(on: !inBand))
        .accessibilityElement(children: .combine)
    }
    private var wordStyle: Color { inBand ? Color.white : Color.secondary }
    @ViewBuilder private var figure: some View {
        let text = Text(value).font(inBand && lead ? .title.weight(.bold) : .title2.weight(inBand ? .bold : .semibold)).fontDesign(.rounded)
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
        if inBand && asks {
            // The plate is white by day and by night, so the figure is always the day amber (the night amber is too pale on white).
            text.foregroundStyle(Color(hex: Guide.missingDayHex)).padding(.horizontal, 8).background(Color.white, in: Capsule()).accessibilityIdentifier(id)
        } else {
            text.foregroundStyle(inBand ? Color.white : tint).accessibilityIdentifier(id)
        }
    }
}

private struct TileSurface: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View { if on { content.lifted() } else { content } }
}

/// Side by side when wide, stacked when narrow.
struct AdaptiveStack<Content: View>: View {
    let wide: Bool
    @ViewBuilder var content: () -> Content
    @Environment(\.inSideColumn) private var inSide
    var body: some View {
        if wide && !inSide { HStack(alignment: .firstTextBaseline, spacing: 8, content: content) } else { VStack(alignment: .leading, spacing: 2, content: content) }
    }
}

/// One dose line: date · what · a third column · a last column. Wide: four columns. Narrow: two lines.
struct DoseLine<Third: View, Last: View>: View {
    static var dayWidth: CGFloat { 92 }
    static var thirdWidth: CGFloat { 170 }
    static var lastWidth: CGFloat { 96 }
    let wide: Bool
    let day: String
    /// Shown in place of the day when set (a period, "Används nu").
    var dateText: String? = nil
    var lead: AnyView? = nil
    let main: Text
    var caption: String = ""
    var chip: AnyView? = nil
    var dw: CGFloat = 92
    var tw: CGFloat = 170
    var lw: CGFloat = 96
    @ViewBuilder var third: () -> Third
    @ViewBuilder var last: () -> Last
    // One line, always: on the iPad-wide layout the text is bigger and a 92 pt column broke "2023-03-20" in two (0.6.1).
    private var date: some View {
        Text(verbatim: dateText ?? (day.isEmpty ? "Utan datum" : Day.shown(day))).font(.subheadline.weight(.semibold)).monospacedDigit()
            .lineLimit(1).fixedSize()
    }
    private var what: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 6) { if let lead { lead }; main.font(.subheadline).multilineTextAlignment(.leading); if let chip { chip } }
            if !caption.isEmpty { Text(caption).font(.footnote).foregroundStyle(.secondary) }
        }
    }
    /// In the Mac side column (0.7.2) a row always stacks, however wide the page is.
    @Environment(\.inSideColumn) private var inSide
    var body: some View {
        if wide && !inSide {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                date.frame(minWidth: dw, alignment: .leading)
                what.frame(maxWidth: .infinity, alignment: .leading)
                third().frame(width: tw, alignment: .leading)
                last().frame(width: lw, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { date; Spacer(minLength: 4); last() }
                what
                third()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A day in a row: one line, never broken in two, at least `width` wide so the rows line up.
struct DayText: View {
    let day: String
    var width: CGFloat = 0
    var body: some View {
        Text(verbatim: day.isEmpty ? "Utan datum" : Day.shown(day)).font(.subheadline.weight(.semibold)).monospacedDigit()
            .lineLimit(1).fixedSize().frame(minWidth: width, alignment: .leading)
    }
}

/// Amber chip: what is missing here ("Produkt saknas", "Telefon saknas"). Amber has no other meaning in the app.
struct MissingChip: View {
    let word: String
    @Environment(\.colorScheme) private var scheme
    init(word: String) { self.word = word }
    init(dose: VaccineDose) {
        let noProduct = dose.product.trimmingCharacters(in: .whitespaces).isEmpty
        let noNumber = dose.doseNumber == 0 && dose.doseLabel.trimmingCharacters(in: .whitespaces).isEmpty
        word = noProduct && noNumber ? "Produkt och dosnummer saknas" : noProduct ? "Produkt saknas" : "Dosnummer saknas"
    }
    var body: some View {
        Text(word).font(.footnote).lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 1)
            .foregroundStyle(Look.missing(scheme))
            .background(Look.missing(scheme).opacity(0.16), in: Capsule())
            .overlay(Capsule().strokeBorder(Look.missing(scheme).opacity(0.35)))
            .accessibilityIdentifier("chip-missing")
    }
}

/// A small button in the part's colour ("Fyll i", "Ändra"): the colour as a pale wash, deeper under the pointer and when pressed.
struct SmallButton: View {
    let word: String
    let module: Module
    /// An SF Symbol before the word (every button: symbol + word).
    var symbol: String? = nil
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            Group { if let symbol { Label(word, systemImage: symbol) } else { Text(word) } }
                .font(.footnote.weight(.semibold)).fontDesign(.rounded)
        }
        .buttonStyle(SmallButtonStyle(ink: module.ink(scheme)))
    }
}

struct SmallButtonStyle: ButtonStyle {
    let ink: Color
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        SmallButtonFace(ink: ink, pressed: configuration.isPressed, label: configuration.label).opacity(enabled ? 1 : 0.45)
    }
}

private struct SmallButtonFace<L: View>: View {
    let ink: Color
    let pressed: Bool
    let label: L
    @State private var hovering = false
    var body: some View {
        label
            .foregroundStyle(ink)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(ink.opacity(pressed ? 0.30 : hovering ? 0.22 : 0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(ink.opacity(0.40)))
            .contentShape(Rectangle())
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(Look.quick, value: pressed).animation(Look.quick, value: hovering)
            .onHover { hovering = $0 }
    }
}

/// "Visa alla 12" / "2 äldre doser" — opens the rest of a list in place.
struct MoreButton: View {
    let word: String
    let open: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) { Text(word); Image(systemName: "chevron.down").font(.caption2).rotationEffect(.degrees(open ? 180 : 0)).animation(Look.quick, value: open) }
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 7).contentShape(Rectangle())
        }
        .buttonStyle(.plain).hoverWash()
    }
}

/// The paperclip with the number of papers; one tap opens the original (a menu when there are several).
struct PaperCount: View {
    let paperIDs: [String]
    var word: String? = nil
    @EnvironmentObject private var store: Store
    @State private var url: URL?
    private func show(_ id: String) {
        guard let paper = store.data.paper(id) else { return }
        _ = store.papers.read(paper)
        url = store.papers.url(of: paper)
    }
    @Environment(\.partInk) private var ink
    /// The part's own colour, said outright: on the Mac a borderless button otherwise takes the app's accent colour.
    @ViewBuilder private var label: some View {
        let l = Label(word ?? "\(paperIDs.count)", systemImage: Mark.original.symbol).font(.footnote).labelStyle(.titleAndIcon)
        if let ink { l.foregroundStyle(ink) } else { l }
    }
    var body: some View {
        Group {
            if paperIDs.count == 1 {
                Button { show(paperIDs[0]) } label: { label }.buttonStyle(.borderless)
            } else {
                Menu {
                    ForEach(Array(paperIDs.enumerated()), id: \.offset) { i, id in
                        Button(store.data.paper(id)?.title.isEmpty == false ? store.data.paper(id)!.title : "Original \(i + 1)") { show(id) }
                    }
                } label: { label }
                .menuStyle(.borderlessButton).fixedSize()
            }
        }
        .quickLookPreview($url)
        .accessibilityLabel("Öppna originalet, \(paperIDs.count) papper")
        .accessibilityIdentifier("paper-link")
    }
}


/// One row inside a card: its content with the card's padding and a hairline under it.
struct CardLine<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content().frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 6); Divider().padding(.leading, 12) }
    }
}


/// Chips that wrap onto the next row when the row is full — never a sideways scroll that hides the last chip.
struct ChipFlow: Layout {
    var spacing: CGFloat = 6
    private func rows(_ subviews: Subviews, width: CGFloat) -> [(y: CGFloat, height: CGFloat, items: [(Int, CGFloat, CGSize)])] {
        var out: [(y: CGFloat, height: CGFloat, items: [(Int, CGFloat, CGSize)])] = []
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
        var items: [(Int, CGFloat, CGSize)] = []
        for (i, v) in subviews.enumerated() {
            let size = v.sizeThatFits(.unspecified)
            if !items.isEmpty, x + size.width > width {
                out.append((y, height, items)); y += height + spacing; x = 0; height = 0; items = []
            }
            items.append((i, x, size)); x += size.width + spacing; height = max(height, size.height)
        }
        if !items.isEmpty { out.append((y, height, items)) }
        return out
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let r = rows(subviews, width: width)
        let used = r.flatMap { $0.items }.map { $0.1 + $0.2.width }.max() ?? 0
        return CGSize(width: width.isFinite ? width : used, height: (r.last.map { $0.y + $0.height }) ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in rows(subviews, width: bounds.width) {
            for (i, x, size) in row.items {
                subviews[i].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + row.y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
            }
        }
    }
}

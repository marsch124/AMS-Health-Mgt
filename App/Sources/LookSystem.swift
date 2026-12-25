import SwiftUI
import HealthCore

// 1.6 — the look of the whole app, in one place: "the open record folder".
// Every part is a coloured index tab. Open one and its page takes the tab's colour: a filled head band with the
// figures stands forward, the cards lie on softly tinted paper behind it, and each card carries its own colour badge.
// The app's own frame (first screen, Settings, lock) stands on the icon's midnight blue with blue-tinted greys.
// Looks only: nothing here changes what a screen holds or does.

// MARK: - The scales

extension Look {
    /// Spacing: 2 · 4 · 6 · 8 · 12 · 16. Nothing in between.
    static let s2: CGFloat = 2, s4: CGFloat = 4, s6: CGFloat = 6, s8: CGFloat = 8, s12: CGFloat = 12, s16: CGFloat = 16
    /// Corners: cards and bands 14, controls 10, chips are capsules.
    static let control: CGFloat = 10
    /// The icon's midnight blue: the frame's dominant colour.
    static let midnightHex = "24356B", midnightNightHex = "A9B9F5"
    static let midnight = Color(hex: midnightHex)
    static func frameInk(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? midnightNightHex : midnightHex) }
    static func card(_ radius: CGFloat = Look.corner) -> RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
    /// Short and smooth; nothing waits for it.
    static let quick = Animation.snappy(duration: 0.18)
}

/// The tinted neutrals: blue-tinted paper by day, deep navy by night — never plain grey.
enum Ground {
    /// The ground of the app's frame.
    static func ground(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? "0D111E" : "ECEFF7") }
    /// A card: the surface that lies on the ground.
    static func card(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? "191F31" : "FFFFFF") }
    /// A quiet inset inside the frame (plain bands, notices).
    static func inset(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? "1E2539" : "DFE4F1") }
    /// Hairlines and card edges.
    static func line(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color.white.opacity(0.10) : Look.midnight.opacity(0.13) }
}

// MARK: - The part a page belongs to

private struct PartKey: EnvironmentKey { static let defaultValue: Module? = nil }
private struct TileBandKey: EnvironmentKey { static let defaultValue = false }
private struct TileLeadKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// The part whose page is shown (set by `PartScreen` and `partColoured`); nil in the frame.
    var part: Module? {
        get { self[PartKey.self] }
        set { self[PartKey.self] = newValue }
    }
    /// True for a figure tile that stands in the head band.
    var inTileBand: Bool {
        get { self[TileBandKey.self] }
        set { self[TileBandKey.self] = newValue }
    }
    /// True for the first figure of the head band: it is drawn one size larger.
    var tileLead: Bool {
        get { self[TileLeadKey.self] }
        set { self[TileLeadKey.self] = newValue }
    }
}

/// The paper behind a page: the frame's ground, washed with the part's colour when the page belongs to a part.
struct PageGround: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.part) private var part
    var body: some View {
        ZStack {
            Ground.ground(scheme)
            if let part { part.ink(scheme).opacity(scheme == .dark ? 0.07 : 0.09) }
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// The tinted paper behind a scrolling page or a form.
    func pageGround() -> some View { scrollContentBackground(.hidden).background { PageGround() } }
    /// A grouped form on the tinted paper.
    func groupedFormLook() -> some View { formStyle(.grouped).pageGround() }
}

// MARK: - Surfaces and depth

/// A lifted surface: the card colour, a hairline edge and — by day — a soft shadow under the shape only.
private struct Lifted: ViewModifier {
    var radius: CGFloat = Look.corner
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = Look.card(radius)
        content
            .clipShape(shape)
            .background {
                shape.fill(Ground.card(scheme))
                    .shadow(color: Look.midnight.opacity(scheme == .dark ? 0 : 0.10), radius: 7, y: 3)
            }
            .overlay(shape.strokeBorder(Ground.line(scheme)))
    }
}

/// The light that falls on a filled surface: a little brighter at the top left, a little deeper at the bottom right.
struct Sheen: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .white.opacity(0.11), location: 0), .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.12), location: 1)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .allowsHitTesting(false)
    }
}

extension View {
    func lifted(radius: CGFloat = Look.corner) -> some View { modifier(Lifted(radius: radius)) }
    /// Filled with a strong colour, with the sheen and a soft shadow of the same colour: this stands forward.
    func filled(_ colour: Color, radius: CGFloat = Look.corner, glow: Bool = true) -> some View { modifier(Filled(colour: colour, radius: radius, glow: glow)) }
}

private struct Filled: ViewModifier {
    let colour: Color
    let radius: CGFloat
    let glow: Bool
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = Look.card(radius)
        content
            .background {
                shape.fill(colour).overlay(Sheen().clipShape(shape))
                    .shadow(color: colour.opacity(glow ? (scheme == .dark ? 0.30 : 0.34) : 0), radius: 8, y: 4)
            }
            .overlay(shape.strokeBorder(Color.white.opacity(scheme == .dark ? 0.14 : 0)))
            .contentShape(shape)
    }
}

// MARK: - Press and hover

/// What a pressed or hovered control does, everywhere: a touch darker and a hair smaller while pressed, a touch
/// brighter under the pointer. Short, and never in the way.
struct Pressable: ViewModifier {
    let pressed: Bool
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled
    func body(content: Content) -> some View {
        content
            .brightness(pressed ? -0.06 : (hovering && enabled ? 0.05 : 0))
            .scaleEffect(pressed ? 0.98 : 1)
            .animation(Look.quick, value: pressed)
            .animation(Look.quick, value: hovering)
            .onHover { hovering = $0 }
    }
}

/// A plain button that still answers the finger and the pointer.
struct QuietPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(Pressable(pressed: configuration.isPressed))
    }
}

/// A row that answers the pointer with a faint wash (the Mac; nothing on the iPhone).
private struct HoverWash: ViewModifier {
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content
            .background(Color.primary.opacity(hovering ? (scheme == .dark ? 0.07 : 0.045) : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .animation(Look.quick, value: hovering)
            .onHover { hovering = $0 }
    }
}
extension View {
    func hoverWash() -> some View { modifier(HoverWash()) }
}

/// The page rises a few points into place when a part opens. Not in a test run, where pictures are taken at once.
private struct Arrive: ViewModifier {
    @State private var here = RunMode.isUITest
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content
            .opacity(here ? 1 : 0)
            .offset(y: here || still ? 0 : 8)
            .onAppear { withAnimation(.snappy(duration: 0.24)) { here = true } }
    }
}
extension View {
    func arrives() -> some View { modifier(Arrive()) }
}

// MARK: - Icon badges and card colours

/// A symbol on a small filled square, like the tab of a folder: white on the colour.
struct IconBadge: View {
    let symbol: String
    let colour: Color
    var size: CGFloat = 24
    @ScaledMetric(relativeTo: .subheadline) private var scale: CGFloat = 1
    var body: some View {
        let side = size * min(scale, 1.5)
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .font(.system(size: side * 0.54, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: side, height: side)
            .background(colour, in: RoundedRectangle(cornerRadius: side * 0.29, style: .continuous))
            .overlay(Sheen().clipShape(RoundedRectangle(cornerRadius: side * 0.29, style: .continuous)))
            .accessibilityHidden(true)
    }
}

/// The colour of a card's badge and heading. A card about another part carries that part's colour (pills are always
/// Läkemedel's violet); every other card takes one strong colour from the paint box by its symbol, so a page is never
/// one single colour. Never red, coral, pink or teal, and never the amber that means "something is missing".
struct CardHue {
    let dayHex: String
    let nightHex: String
    var fill: Color { Color(hex: dayHex) }
    func ink(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? nightHex : dayHex) }

    private static func part(_ key: String) -> CardHue { let m = Modules.module(key); return CardHue(dayHex: m.dayHex, nightHex: m.nightHex) }

    /// Symbols that belong to a part.
    private static let partOf: [String: String] = [
        "pills": "lakemedel", "pills.fill": "lakemedel", "syringe": "vaccin", "syringe.fill": "vaccin",
        "stethoscope": "arenden", "heart.text.square": "arenden", "list.bullet.clipboard": "arenden",
        "mouth": "tandvard", "mouth.fill": "tandvard", "ear": "horsel", "ear.fill": "horsel", "headphones": "horsel",
        "eye": "ogon", "eye.fill": "ogon", "eyeglasses": "ogon",
        "bed.double": "somn", "bed.double.fill": "somn", "moon.zzz.fill": "somn",
        "fork.knife": "kost", "figure.stand": "kroppsvard", "figure.flexibility": "kroppsvard", "figure.arms.open": "kroppsvard",
        "doc": "dokument", "doc.text": "dokument", "doc.text.fill": "dokument", "archivebox": "dokument",
        "banknote": "kostnader", "creditcard": "kostnader", "building.columns": "kostnader",
        "person.crop.rectangle.stack": "kontakter", "phone": "kontakter",
        "allergens": "allergier", "allergens.fill": "allergier", "cross.case": "allergier",
        "brain.head.profile": "sinne", "bubble.left.and.bubble.right": "sinne",
        "tree.fill": "livslangd", "heart": "livslangd", "waveform.path.ecg": "livslangd",
        "hand.raised.fill": "hud", "calendar.day.timeline.left": "tidslinje",
    ]

    /// The paint box: strong colours with white on them by day, and their light sisters for words by night.
    static let box: [CardHue] = [
        CardHue(dayHex: "2563D9", nightHex: "8DB4FF"),   // blå
        CardHue(dayHex: "2E8540", nightHex: "86D69A"),   // grön
        CardHue(dayHex: "8A2DA6", nightHex: "D69CF2"),   // plommon (aldrig orange: för nära bärnstensfärgen "något saknas")
        CardHue(dayHex: "6D3FD6", nightHex: "BDA4FF"),   // violett
        CardHue(dayHex: "0A7EC2", nightHex: "7CC4F2"),   // himmelsblå
        CardHue(dayHex: "5F7F00", nightHex: "C6E05E"),   // lime
        CardHue(dayHex: "3F45B8", nightHex: "A6ABFF"),   // indigo
        CardHue(dayHex: "8A6400", nightHex: "E9CE5C"),   // ockra
        CardHue(dayHex: "7A4E2B", nightHex: "DDB892"),   // brun
        CardHue(dayHex: "46607A", nightHex: "B7C9DC"),   // skiffer
    ]

    /// Fixed picks for the symbols seen most, so the same kind of card has the same colour on every page.
    private static let fixed: [String: Int] = [
        "calendar": 0, "calendar.badge.plus": 0, "clock.arrow.circlepath": 6, "book.pages": 9, "book.closed": 9,
        "list.bullet": 3, "checklist": 1, "checkmark.circle": 1, "pencil": 2, "sun.max": 7, "sunrise": 7, "cloud.sun": 4,
        "person.text.rectangle": 6, "person": 6, "questionmark.bubble": 3, "airplane": 4, "leaf": 1, "drop": 4,
        "chart.bar": 0, "waveform": 5, "speaker.wave.3": 5, "note.text": 7, "envelope": 7, "scalemass": 8,
        "photo.on.rectangle": 4, "photo.on.rectangle.angled": 4, "rectangle.split.2x1": 6, "textformat.size": 8, "display": 9,
        "circle.dotted": 5, "list.clipboard": 3, "list.bullet.rectangle": 3, "arrow.triangle.merge": 7, "arrow.right.circle": 0,
        "eye.trianglebadge.exclamationmark": 9,
    ]

    static func of(symbol: String, module: Module) -> CardHue {
        if symbol.isEmpty { return CardHue(dayHex: module.dayHex, nightHex: module.nightHex) }
        if let key = partOf[symbol] { return part(key) }
        if let i = fixed[symbol] { return box[i] }
        // A steady pick for any other symbol: the same symbol always gets the same colour.
        let sum = symbol.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 9973 }
        return box[sum % box.count]
    }
}

// MARK: - The head band

/// The head of a part's page: its figures on one band filled with the part's colour. The first figure leads.
struct TileBand<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.part) private var part
    @ViewBuilder var content: () -> Content
    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        Group(subviews: content()) { tiles in
            layout {
                ForEach(Array(tiles.enumerated()), id: \.element.id) { i, tile in
                    if i > 0 {
                        Rectangle().fill(Color.white.opacity(0.22))
                            .frame(width: stacked ? nil : 1, height: stacked ? 1 : nil)
                            .padding(stacked ? .horizontal : .vertical, 8)
                    }
                    tile.environment(\.tileLead, i == 0)
                }
            }
        }
        .environment(\.inTileBand, true)
        .background(alignment: .bottomTrailing) {
            // The part's own symbol, large and faint, like a watermark on the tab.
            if let part, !stacked {
                Image(systemName: part.symbol).font(.system(size: 58, weight: .semibold)).foregroundStyle(.white.opacity(0.10))
                    .offset(x: 6, y: 12).accessibilityHidden(true)
            }
        }
        .clipShape(Look.card())
        .filled(part?.fill ?? Look.midnight)
    }
}

// MARK: - Second-rank buttons

extension View {
    /// The second button beside a main one: the part's colour as a pale wash with a fine edge, never grey.
    func secondLook(_ ink: Color, radius: CGFloat = Look.corner) -> some View {
        self.background(ink.opacity(0.11), in: Look.card(radius))
            .overlay(Look.card(radius).strokeBorder(ink.opacity(0.55)))
    }
}

/// The one button on the midnight cover (the lock page): white, with the midnight words — the sharpest thing there.
struct CoverButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).fontDesign(.rounded)
            .foregroundStyle(Look.midnight)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color.white, in: Look.card())
            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            .contentShape(Look.card())
            .modifier(Pressable(pressed: configuration.isPressed))
    }
}

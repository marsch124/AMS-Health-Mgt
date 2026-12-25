import SwiftUI
import HealthCore

// The look, in one place: each part of the app has its own colour (never teal), red means only "Försenad",
// icons are Apple's SF Symbols, text is Apple's standard sizes, rows are as tall as their words.

extension Color {
    init(hex: String) {
        let v = UInt64(hex, radix: 16) ?? 0
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension Module {
    /// Fill for bands and main buttons — white text goes on it, by day and by night.
    var fill: Color { Color(hex: dayHex) }
    /// Headings, symbols and marks on the page: the day colour on light, the lighter one on dark.
    func ink(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? nightHex : dayHex) }
}

enum Look {
    static func overdue(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? Modules.overdueNightHex : Modules.overdueDayHex) }
    static let corner: CGFloat = 14
    static let gap: CGFloat = 6
    static let side: CGFloat = 12
}

/// The main button of a page: always full colour in the part's colour, never grey. It stands forward (sheen and a
/// soft shadow of its own colour), dips when pressed, brightens under the pointer and lies flat and pale when it cannot be used.
struct MainButtonStyle: ButtonStyle {
    let module: Module
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).fontDesign(.rounded)
            .foregroundStyle(.white.opacity(enabled ? 1 : 0.85))
            .frame(maxWidth: .infinity, minHeight: 44)
            .filled(module.fill.opacity(enabled ? 1 : 0.45), glow: enabled)
            .modifier(Pressable(pressed: configuration.isPressed))
    }
}

/// A mark with its word beside it — a mark never stands alone.
struct MarkLabel: View {
    let mark: Mark
    var word: String? = nil
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Label(word ?? mark.word, systemImage: mark.symbol)
            .font(.footnote)
            .foregroundStyle(mark == .overdue ? Look.overdue(scheme) : mark == .unconfirmed ? Color.secondary : Color.primary)
            .labelStyle(.titleAndIcon)
            .accessibilityIdentifier("mark-\(mark.rawValue)")
    }
}

extension Provenance {
    var mark: Mark {
        switch self {
        case .documentConfirmed: return .confirmed
        case .documentUnconfirmed: return .unconfirmed
        case .typed: return .typed
        case .device: return .device
        }
    }
}

/// A section heading in the part's colour.
struct PartHeading: View {
    let text: String
    let module: Module
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        // Bold words in the part's colour with a short rule: a quiet divider between groups of cards.
        // Never capitals: a heading can hold a unit ("µg/L") or a name, and those must read as written.
        HStack(spacing: 8) {
            Text(text).font(.footnote.weight(.bold)).fontDesign(.rounded).foregroundStyle(module.ink(scheme))
                .layoutPriority(1).accessibilityAddTraits(.isHeader)
            Rectangle().fill(module.ink(scheme).opacity(0.28)).frame(minWidth: 12).frame(height: 1).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
    }
}

/// The line every summary and Settings carries.
enum Disclaimer {
    static let line = "Appen visar era egna uppgifter och publicerade källor. Den ger aldrig personliga medicinska råd och erbjuds inte till någon annan."
}

enum RunMode {
    private static let args = ProcessInfo.processInfo.arguments
    static let isUITest = args.contains("-uiTesting")
    /// The iPhone/iPad edition running on a Mac (TestFlight offers it beside the real Mac edition). "-phoneOnMac" shows the notice in a test run.
    static var isPhoneEditionOnMac: Bool {
        if isUITest && args.contains("-phoneOnMac") { return true }
        #if os(iOS)
        return ProcessInfo.processInfo.isiOSAppOnMac
        #else
        return false
        #endif
    }
    /// The value of "-name value" or "-name:value". The colon form is for pictures on the Mac, where a bare word
    /// after a flag can reach the app as a file to open (then it shows no window at all).
    static func value(_ name: String) -> String? {
        if let hit = args.first(where: { $0.hasPrefix("-\(name):") }) { return String(hit.dropFirst(name.count + 2)) }
        guard let i = args.firstIndex(of: "-\(name)"), i + 1 < args.count, !args[i + 1].hasPrefix("-") else { return nil }
        return args[i + 1]
    }
    /// Guide pictures: "-look:dark" or "-look:light" forces day or night.
    static var pictureLook: ColorScheme? {
        switch value("look") { case "dark": return .dark; case "light": return .light; default: return nil }
    }
    /// "-open:vaccin" opens a part directly, for tests and pictures.
    static var openKey: String? { value("open") }
}

// MARK: - Links in the part's colour

private struct PartInkKey: EnvironmentKey { static let defaultValue: Color? = nil }
extension EnvironmentValues {
    /// The colour of the part whose page is shown (set by `PartScreen`); nil outside a part.
    var partInk: Color? {
        get { self[PartInkKey.self] }
        set { self[PartInkKey.self] = newValue }
    }
}

/// A web, phone or map link on a part's page. On the Mac a plain `Link` is always the system's blue and on the iPhone
/// the app's one accent colour; this one takes the PART's colour, like the headings and small buttons around it.
struct PartLink<Content: View>: View {
    let destination: URL
    @ViewBuilder var label: () -> Content
    @Environment(\.partInk) private var ink
    var body: some View {
        if let ink { Link(destination: destination, label: label).foregroundStyle(ink) } else { Link(destination: destination, label: label) }
    }
}

/// A page opened deeper inside a part (a case folder, a medicine): pushed pages do not inherit what the part's first
/// page was given, so each one is told its part again — links and small buttons then keep the part's colour.
private struct PartColoured: ViewModifier {
    let key: String
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let ink = Modules.module(key).ink(scheme)
        content.pageGround().tint(ink).environment(\.partInk, ink).environment(\.part, Modules.module(key))
    }
}
extension View {
    func partColoured(_ key: String) -> some View { modifier(PartColoured(key: key)) }
}

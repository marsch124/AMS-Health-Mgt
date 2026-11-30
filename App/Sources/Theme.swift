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
    static let corner: CGFloat = 12
    static let gap: CGFloat = 6
    static let side: CGFloat = 16
}

/// The main button of a page: always full colour in the part's colour, never grey.
struct MainButtonStyle: ButtonStyle {
    let module: Module
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(module.fill.opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.45), in: RoundedRectangle(cornerRadius: Look.corner))
            .contentShape(RoundedRectangle(cornerRadius: Look.corner))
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
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(module.ink(scheme))
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8).accessibilityAddTraits(.isHeader)
    }
}

/// The line every summary and Settings carries.
enum Disclaimer {
    static let line = "Appen visar era egna uppgifter och publicerade källor. Den ger aldrig personliga medicinska råd och erbjuds inte till någon annan."
}

enum RunMode {
    private static let args = ProcessInfo.processInfo.arguments
    static let isUITest = args.contains("-uiTesting")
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

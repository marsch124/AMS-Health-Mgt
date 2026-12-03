import Foundation

/// 1.5.5: the keys of Health Mgt for the shared All keys window (AMS-Keys), in Swedish and in small cards. The keys are
/// fixed. Some work only on a Mac or an iPad with a keyboard.
public enum AllKeysSv {
    public struct Line: Equatable, Sendable { public let id: String, symbol: String, title: String, key: String }
    public struct Card: Equatable, Sendable { public let title: String, lines: [Line] }
    private static func l(_ id: String, _ symbol: String, _ title: String, _ key: String) -> Line {
        Line(id: id, symbol: symbol, title: title, key: key)
    }
    public static let cards: [Card] = [
        Card(title: "Lägga till", lines: [
            l("ny", "plus.circle", "Ny post, på sidan du är på", "⌘N"),
            l("importera", "square.and.arrow.down", "Importera dokument, bara på Mac", "⌘I"),
            l("filer", "doc.badge.plus", "Välj filer, vid import", "⌘O"),
            l("klistra", "doc.on.clipboard", "Klistra in, vid import", "⌘V"),
        ]),
        Card(title: "Spara och skriva ut", lines: [
            l("spara", "checkmark.circle", "Spara en anteckning eller ett formulär", "⌘↩"),
            l("avbryt", "xmark.circle", "Avbryta", "Esc"),
            l("skriv", "printer", "Skriv ut, i Visa på mottagningen", "⌘P"),
        ]),
        Card(title: "Titta på en bild", lines: [
            l("storre", "plus.magnifyingglass", "Större, i bildvisaren vid import", "⌘+"),
            l("mindre", "minus.magnifyingglass", "Mindre, i bildvisaren vid import", "⌘−"),
        ]),
        Card(title: "Hjälp", lines: [
            l("tangenter", "keyboard", "Visa alla tangenter", "⇧⌘?"),
        ]),
    ]
}

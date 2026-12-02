import Foundation

/// The parts of the app, in the order of the first screen. One colour and one symbol each, everywhere.
public struct Module: Identifiable, Equatable {
    public let key: String
    public let name: String
    /// An SF Symbol name.
    public let symbol: String
    /// Day colour: fills (bands, main buttons) with white text. Night colour: headings, symbols and marks on dark.
    public let dayHex: String
    public let nightHex: String
    /// false = not built yet: its band is pale and says "kommer".
    public let built: Bool
    /// A small band under the eight big ones.
    public let small: Bool
    public var id: String { key }
}

public enum Modules {
    public static let all: [Module] = [
        Module(key: "arenden", name: "Hälsoärenden", symbol: "stethoscope", dayHex: "2F5DB7", nightHex: "9CC8FF", built: true, small: false),
        Module(key: "vaccin", name: "Vaccin", symbol: "syringe.fill", dayHex: "3C8048", nightHex: "72B280", built: true, small: false),
        Module(key: "kroppsvard", name: "Kroppsvård", symbol: "figure.arms.open", dayHex: "C25707", nightHex: "F59A25", built: true, small: false),
        Module(key: "lakemedel", name: "Läkemedel", symbol: "pills.fill", dayHex: "8527F5", nightHex: "A77EC5", built: true, small: false),
        Module(key: "sinne", name: "Sinne", symbol: "brain.head.profile", dayHex: "2C3E9F", nightHex: "A39DFF", built: true, small: false),
        Module(key: "tandvard", name: "Tandvård", symbol: "mouth.fill", dayHex: "BB2773", nightHex: "DD86A2", built: true, small: false),
        Module(key: "allergier", name: "Allergier", symbol: "allergens.fill", dayHex: "7B5600", nightHex: "F8DE68", built: true, small: false),
        Module(key: "livslangd", name: "Livslängd", symbol: "tree.fill", dayHex: "74296E", nightHex: "DBA0CC", built: true, small: false),
        Module(key: "hud", name: "Hud", symbol: "hand.raised.fill", dayHex: "A34A36", nightHex: "F2A58E", built: true, small: false),
        Module(key: "kost", name: "Kost", symbol: "fork.knife", dayHex: "0A7EC2", nightHex: "7CC4F2", built: true, small: false),
        Module(key: "somn", name: "Sömn", symbol: "moon.zzz.fill", dayHex: "8E1B3A", nightHex: "F29AB0", built: true, small: false),
        Module(key: "horsel", name: "Hörsel", symbol: "ear.fill", dayHex: "2F7A3E", nightHex: "9AD6A1", built: true, small: false),
        Module(key: "ogon", name: "Ögon", symbol: "eye.fill", dayHex: "6B7A00", nightHex: "DCE57A", built: true, small: false),
        Module(key: "dokument", name: "Dokument", symbol: "doc.text.fill", dayHex: "596D80", nightHex: "D6DFEC", built: true, small: true),
        Module(key: "tidslinje", name: "Tidslinje", symbol: "calendar.day.timeline.left", dayHex: "4C3110", nightHex: "DEC0B1", built: true, small: true),
        Module(key: "kontakter", name: "Kontakter", symbol: "person.crop.rectangle.stack.fill", dayHex: "556930", nightHex: "C6CD89", built: true, small: true),
        Module(key: "kostnader", name: "Kostnader", symbol: "swedishkronasign.circle.fill", dayHex: "6B5B4B", nightHex: "D9CDBF", built: true, small: true),
    ]
    public static func module(_ key: String) -> Module { all.first { $0.key == key } ?? all[0] }
    /// The order on the first screen: the person's own order first, then anything new at the end.
    public static func ordered(_ saved: [String]) -> [Module] {
        let known = saved.compactMap { k in all.first { $0.key == k } }
        return known + all.filter { m in !known.contains(m) }
    }
    /// A band dragged onto another takes its place: dragged from above it lands just under the target, from below just
    /// over it. The big bands and the small ones are two groups; a band never leaves its group (then nothing changes).
    public static func moved(_ order: [String], dragged: String, onto target: String) -> [String] {
        guard dragged != target, let from = order.firstIndex(of: dragged), let to = order.firstIndex(of: target),
              let a = all.first(where: { $0.key == dragged }), let b = all.first(where: { $0.key == target }), a.small == b.small else { return order }
        var out = order
        out.remove(at: from)
        out.insert(dragged, at: to)   // after the removal this index is "under the target" from above and "over it" from below
        return out
    }
    /// The one signal colour: red means "Försenad" (overdue) and nothing else.
    public static let overdueDayHex = "C5221F", overdueNightHex = "FF6961"
}

/// The marks of the app — each has ONE meaning everywhere, and its Swedish word stands beside it on screen.
public enum Mark: String, CaseIterable {
    case confirmed, unconfirmed, typed, device, due, overdue, done, original, locked, source
    case trendUp, trendDown, trendSteady, withinRange, outsideRange, research, planned, importing
    case waiting, reading, failed, duplicate, unmasked, keptUnread, selected
    // 0.5 Läkemedel: what a person did with a moment that was due.
    case later, skipped
    // 0.6 Tandvård: what a tooth on the chart shows.
    case toothHistory, toothGone
    // 0.7 Kroppsvård: what a place on the body map shows, and how the day after a treatment felt.
    case zoneLow, zoneMid, zoneHigh, zoneHistory, zoneSelected, nextBetter, nextSame, nextWorse
    // 0.8.1 Rich notes: an action line in a note — not sent yet, or put in PARAGON.
    case noteAction, noteActionSent
    // 0.9 Allergier: an entry that is shown on the emergency card.
    case onCard
    /// 0.10 Kostnader: a cost that counts toward a high-cost protection.
    case counts
    /// 0.11 Kvitto: a value read off a receipt photo, not yet changed by the person.
    case fromReceipt
    /// 1.1 Hud: a photo pair Claude has compared; a strong-sun day.
    case compared, strongSun
    public var symbol: String {
        switch self {
        case .confirmed: return "checkmark.seal.fill"
        case .unconfirmed: return "questionmark.circle.dashed"
        case .typed: return "keyboard"
        case .device: return "applewatch"
        case .due: return "circle"
        case .overdue: return "exclamationmark.circle.fill"
        case .done: return "checkmark.circle.fill"
        case .original: return "paperclip"
        case .locked: return "lock.fill"
        case .source: return "book.pages"
        case .trendUp: return "arrow.up.right"
        case .trendDown: return "arrow.down.right"
        case .trendSteady: return "arrow.right"
        case .withinRange: return "circle.fill"
        case .outsideRange: return "diamond.fill"
        case .research: return "graduationcap"
        case .planned: return "calendar.badge.plus"
        case .importing: return "doc.viewfinder"
        case .waiting: return "hourglass"
        case .reading: return "text.viewfinder"
        case .failed: return "xmark.octagon"
        case .duplicate: return "doc.on.doc"
        case .unmasked: return "eye.trianglebadge.exclamationmark"
        case .keptUnread: return "nosign"
        case .selected: return "checkmark.square.fill"
        case .later: return "clock"
        case .skipped: return "minus.circle"
        case .toothHistory: return "app.fill"
        case .toothGone: return "app.dashed"
        case .zoneLow: return "1.square.fill"
        case .zoneMid: return "4.square.fill"
        case .zoneHigh: return "7.square.fill"
        case .zoneHistory: return "square.fill"
        case .zoneSelected: return "square"
        case .nextBetter: return "arrow.up.circle"
        case .nextSame: return "equal.circle"
        case .nextWorse: return "arrow.down.circle"
        case .noteAction: return "paperplane"
        case .noteActionSent: return "paperplane.fill"
        case .onCard: return "cross.case"
        case .counts: return "checkmark.seal"
        case .fromReceipt: return "receipt"
        case .compared: return "rectangle.split.2x1"
        case .strongSun: return "sun.max.fill"
        }
    }
    /// The word shown beside the mark.
    public var word: String {
        switch self {
        case .confirmed: return "Bekräftad"
        case .unconfirmed: return "Ej bekräftad"
        case .typed: return "Skrivet av mig"
        case .device: return "Från en enhet"
        case .due: return "Att göra"
        case .overdue: return "Försenad"
        case .done: return "Klar"
        case .original: return "Original"
        case .locked: return "Låst"
        case .source: return "Källa"
        case .trendUp: return "Uppåt"
        case .trendDown: return "Nedåt"
        case .trendSteady: return "Oförändrat"
        case .withinRange: return "Inom labbets intervall"
        case .outsideRange: return "Utanför labbets intervall"
        case .research: return "Forskningsförslag, inte råd"
        case .planned: return "Planerad av mig"
        case .importing: return "Importera"
        case .waiting: return "Väntar"
        case .reading: return "Läses"
        case .failed: return "Misslyckades"
        case .duplicate: return "Finns redan"
        case .unmasked: return "Kunde inte maskeras"
        case .keptUnread: return "Läses inte"
        case .selected: return "Vald"
        case .later: return "Senare"
        case .skipped: return "Hoppade över"
        case .toothHistory: return "Har historik"
        case .toothGone: return "Finns inte"
        case .zoneLow: return "1–3"
        case .zoneMid: return "4–6"
        case .zoneHigh: return "7–10"
        case .zoneHistory: return "Har historik"
        case .zoneSelected: return "Valt ställe"
        case .nextBetter: return "Bättre"
        case .nextSame: return "Som innan"
        case .nextWorse: return "Sämre"
        case .noteAction: return "Åtgärd"
        case .noteActionSent: return "Lagd i PARAGON"
        case .onCard: return "På nödkortet"
        case .counts: return "Räknas"
        case .fromReceipt: return "Från kvittot"
        case .compared: return "Jämförd"
        case .strongSun: return "Stark sol"
        }
    }
    /// What it means, in a few plain words — for "Tecken i appen".
    public var meaning: String {
        switch self {
        case .confirmed: return "Värdet kommer från ett dokument och någon av er har kontrollerat det."
        case .unconfirmed: return "Värdet är avläst från ett dokument men ingen har kontrollerat det än."
        case .typed: return "Någon av er har skrivit in det för hand."
        case .device: return "Mätt av klocka, våg eller blodtrycksmätare."
        case .due: return "Något som väntar på att göras."
        case .overdue: return "Dagen har passerat. Det enda som är rött i appen."
        case .done: return "Gjort. Hos en övning: bockad för idag."
        case .original: return "Originaldokumentet finns ett tryck bort."
        case .locked: return "Appen är låst tills du låser upp."
        case .source: return "Varifrån regeln eller siffran kommer, med datum."
        case .trendUp: return "Högre än förra gången. Säger inget om bra eller dåligt."
        case .trendDown: return "Lägre än förra gången. Säger inget om bra eller dåligt."
        case .trendSteady: return "Ungefär som förra gången."
        case .withinRange: return "Inom det intervall labbet själv har tryckt."
        case .outsideRange: return "Över eller under labbets eget intervall. Aldrig rött, och ingen bedömning."
        case .research: return "Ett intervall från namngiven forskning. Inte ett råd."
        case .planned: return "En dos eller ett besök som du själv har planerat."
        case .importing: return "Ta in ett dokument: fil, foto eller skanning."
        case .waiting: return "Dokumentet är sparat men inte läst än."
        case .reading: return "Dokumentet läses just nu."
        case .failed: return "Dokumentet kunde inte läsas. Originalet är sparat; försök igen."
        case .duplicate: return "Samma fil finns redan i appen och togs inte in en gång till."
        case .unmasked: return "Sidan gick inte att läsa på enheten, så personnumret kan inte döljas. Inget skickas förrän du väljer."
        case .keptUnread: return "Du valde att inte skicka papperet för läsning. Originalet är sparat."
        case .selected: return "En rad du har kryssat för. En tom ruta är inte vald."
        case .later: return "Du sköt upp tillfället och har inte tagit läkemedlet än."
        case .skipped: return "Du hoppade över tillfället. Varför kan stå bredvid."
        case .toothHistory: return "På tandkartan: tanden har minst en åtgärd inskriven."
        case .toothGone: return "På tandkartan: tanden saknas, är utdragen eller har inte kommit fram."
        case .zoneLow: return "På kroppskartan: ljus orange. Den senaste smärtan du skrev in för stället, inom ett år, är 1 till 3 av 10."
        case .zoneMid: return "På kroppskartan: mellanorange. Den senaste smärtan du skrev in för stället, inom ett år, är 4 till 6 av 10."
        case .zoneHigh: return "På kroppskartan: full orange. Den senaste smärtan du skrev in för stället, inom ett år, är 7 till 10 av 10."
        case .zoneHistory: return "På kroppskartan: grått. Stället har en behandling eller smärta inskriven, men senaste värdet är 0 eller äldre än ett år."
        case .zoneSelected: return "På kroppskartan: ställe med tjock ram. Det är det du tryckt på, och dess historik står under kartan."
        case .nextBetter: return "Du sa att dagen efter behandlingen kändes bättre. Gäller bara den dagen, och säger inget om behandlingen."
        case .nextSame: return "Du sa att dagen efter behandlingen kändes som innan."
        case .nextWorse: return "Du sa att dagen efter behandlingen kändes sämre."
        case .noteAction: return "En rad i en anteckning som du kan lägga i PARAGON. Den är inte lagd där än."
        case .noteActionSent: return "Raden är lagd i PARAGON:s inkorg. Appen ändrar den inte där."
        case .onCard: return "Uppgiften står på nödkortet, som kan öppnas utan att låsa upp appen."
        case .counts: return "Kostnaden räknas mot ett högkostnadsskydd, ungefär så som appen räknar; regionen räknar det som gäller."
        case .fromReceipt: return "Värdet lästes av kvittots foto. Kontrollera det mot kvittot innan du sparar; tryck för att se var det stod."
        case .compared: return "Två foton av samma märke har jämförts av Claude. Det är en beskrivning av skillnader, ingen bedömning."
        case .strongSun: return "UV-index är högt idag där du är, enligt prognosen. Tänk på solskyddet."
        }
    }
}

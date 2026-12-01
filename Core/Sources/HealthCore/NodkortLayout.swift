import Foundation

// The emergency card's layout (0.9, look 2 "Kort"): which small cards stand under the allergies, in the order an
// ambulance crew reads them, and which people get a button on the lock page. Built ONLY from `EmergencyCard`
// (the dead-end contract): nothing here can reach a note, a paper, the plan's text or a pen count.
// The screen and the printed page both use it, so they can never tell a different story.

/// One line inside a small card: a main text, an optional grey detail beside it, and a phone number to call.
public struct NodkortItem: Equatable {
    public let main: String
    public var detail = ""
    public var phone = ""
    public var bold = false
    public var grey = false
    public init(main: String, detail: String = "", phone: String = "", bold: Bool = false, grey: Bool = false) {
        self.main = main; self.detail = detail; self.phone = phone; self.bold = bold; self.grey = grey
    }
}

/// One small card under the allergies.
public struct NodkortBox: Equatable, Identifiable {
    public let key: String, heading: String, symbol: String
    public let items: [NodkortItem]
    /// The blood group stands last and small: care always tests it itself.
    public var small = false
    public var id: String { key }
}

public enum NodkortLayout {
    /// "Ja · Exempelpenna 300 mikrogram · förvaras: …" — never how many, never the date (panel of 1 Dec 2026).
    public static func boxes(_ c: EmergencyCard) -> [NodkortBox] {
        let empty = [NodkortItem(main: EmergencyCard.notFilled, grey: true)]
        func text(_ s: String) -> [NodkortItem] { s.isEmpty ? empty : [NodkortItem(main: s)] }
        var out: [NodkortBox] = []

        var pen = c.pens.enumerated().map { NodkortItem(main: ($0.offset == 0 ? "Ja · " : "") + $0.element, bold: true) }
        if c.hasPlan { pen.append(NodkortItem(main: EmergencyCard.planLine)) }
        out.append(NodkortBox(key: "pen", heading: "Adrenalinpenna", symbol: "syringe", items: pen.isEmpty ? empty : pen))
        out.append(NodkortBox(key: "conditions", heading: "Tillstånd och diagnoser", symbol: "stethoscope", items: text(c.conditions)))
        if !c.thinners.isEmpty {
            out.append(NodkortBox(key: "thinners", heading: AllergiRules.thinnerHeading, symbol: "drop", items: c.thinners.map { NodkortItem(main: $0.text, bold: true) }))
        }
        let meds: [NodkortItem]
        if !c.otherMedicines.isEmpty { meds = c.otherMedicines.map { NodkortItem(main: $0.text) } }
        else if !c.thinners.isEmpty { meds = [NodkortItem(main: "Bara det blodförtunnande ovan", grey: true)] }
        else { meds = empty }
        out.append(NodkortBox(key: "medicines", heading: "Läkemedel", symbol: "pills", items: meds))
        out.append(NodkortBox(key: "implants", heading: "Implantat", symbol: "circle.circle", items: text(c.implants)))
        if !c.important.isEmpty { out.append(NodkortBox(key: "important", heading: "Viktigt att veta", symbol: "info.circle", items: text(c.important))) }
        let contacts = c.contacts.map {
            NodkortItem(main: $0.name.trimmingCharacters(in: .whitespaces), detail: $0.relation.trimmingCharacters(in: .whitespaces),
                        phone: $0.phone.trimmingCharacters(in: .whitespaces), bold: true)
        }
        out.append(NodkortBox(key: "contacts", heading: "Nödkontakter", symbol: "phone", items: contacts.isEmpty ? empty : contacts))
        if !c.bloodLine.isEmpty {
            var parts = c.bloodLine.components(separatedBy: " · ")
            let first = parts.removeFirst()
            out.append(NodkortBox(key: "blood", heading: "Blodgrupp", symbol: "drop.fill", items: [NodkortItem(main: first, detail: parts.joined(separator: " · "), bold: true)], small: true))
        }
        return out
    }

    /// Two columns, read top to bottom, left column first: the order stays the crew's order, and the columns end
    /// at about the same height (a card weighs its heading plus its lines).
    public static func columns(_ boxes: [NodkortBox]) -> (left: [NodkortBox], right: [NodkortBox]) {
        let weight = boxes.map { 1 + $0.items.count }
        let total = weight.reduce(0, +)
        // The cut where the left column's weight is nearest half; on a tie the left column takes more (it is read first).
        var split = 0, best = Int.max, run = 0
        for i in 0...boxes.count {
            if i > 0 { run += weight[i - 1] }
            let gap = abs(total - 2 * run)
            if gap <= best { best = gap; split = i } else { break }
        }
        return (Array(boxes[..<split]), Array(boxes[split...]))
    }

    /// Under the name in the band: "född 1968-04-12 · 58 år", the personnummer only when the card has it, the language.
    public static func headLines(_ c: EmergencyCard) -> [String] {
        var out: [String] = []
        let born = [c.bornLine, c.personnummer].filter { !$0.isEmpty }.joined(separator: " · ")
        if !born.isEmpty { out.append(born) }
        if !c.language.isEmpty { out.append("Språk: " + c.language) }
        return out
    }

    /// "allergi · andnöd, svullnad i ansiktet · bekräftad av vården" — beside the large substance.
    public static func allergyDetail(_ a: CardAllergy) -> String {
        [a.typeWord.lowercased(), a.reaction, a.certainty].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// "tel:0705550123" — digits and a leading plus only; nil when nothing callable is left.
    public static func phoneURL(_ phone: String) -> URL? {
        let t = phone.trimmingCharacters(in: .whitespaces)
        var digits = t.filter(\.isNumber)
        if t.hasPrefix("+") { digits = "+" + digits }
        return digits.filter(\.isNumber).count >= 3 ? URL(string: "tel:" + digits) : nil
    }

    /// Who gets a button on the lock page: the person allowed it, and the card says something. While the shared file
    /// has not been read yet there is no button at all — the lock page never waits and never shows a half card.
    public static func lockPeople(_ data: AppData, fileReady: Bool, today: String = Day.today) -> [Person] {
        guard fileReady else { return [] }
        // A card that holds nothing but the medicines list has not been set up by anyone yet (after the update to 0.9 that is
        // every card): no button until the person has put something of their own on it.
        return data.livePeople.filter { $0.cardOpen && AllergiRules.card(data, person: $0.id, today: today).hasOwnContent }
    }

    /// "Erik" — the button's first name.
    public static func firstName(_ p: Person) -> String { p.name.components(separatedBy: " ").first ?? p.name }
}

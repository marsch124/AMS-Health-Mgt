import Foundation

// Allergier (0.9): hypersensitivities, the adrenaline pen, the emergency card ("Nödkort") and the guide to Apple's Medical ID.
// Everything is the person's own record, "as stated": the app never infers a cross-reaction, never widens a substance to a group,
// never matches an allergy against the medicines list, never grades a reaction and never writes a plan. (Panel of 1 Dec 2026.)
// The card is the ONE page that may open without the app's lock — so it is a dead end: no papers, no notes, no plan text.

public struct AllergyCategory: Equatable, Identifiable {
    public let key: String, word: String, symbol: String
    public var id: String { key }
    public static let all: [AllergyCategory] = [
        AllergyCategory(key: "lakemedel", word: "Läkemedel", symbol: "pills"),
        AllergyCategory(key: "kontrast", word: "Kontrastmedel", symbol: "rays"),
        AllergyCategory(key: "anestesi", word: "Narkos och bedövning", symbol: "bed.double"),
        AllergyCategory(key: "latex", word: "Latex", symbol: "hand.raised"),
        AllergyCategory(key: "mat", word: "Mat", symbol: "fork.knife"),
        AllergyCategory(key: "insekt", word: "Insekter", symbol: "ant"),
        AllergyCategory(key: "pollen", word: "Pollen", symbol: "leaf"),
        AllergyCategory(key: "djur", word: "Djur", symbol: "pawprint"),
        AllergyCategory(key: "hud", word: "Hudkontakt", symbol: "hand.point.up.left"),
        AllergyCategory(key: "annat", word: "Annat", symbol: "ellipsis.circle"),
    ]
    public static func of(_ key: String) -> AllergyCategory { all.first { $0.key == key } ?? all[all.count - 1] }
    static func order(_ key: String) -> Int { all.firstIndex { $0.key == key } ?? all.count }
}

/// What kind of hypersensitivity it is. "Överkänslighet" is the word for all of them; an allergy is one kind.
public struct AllergyType: Equatable, Identifiable {
    public let key: String, word: String, plural: String, about: String
    /// A new entry of this type starts on the emergency card (the person can always change it).
    public let cardByDefault: Bool
    public var id: String { key }
    public static let all: [AllergyType] = [
        AllergyType(key: "allergi", word: "Allergi", plural: "Allergier", about: "Immunförsvaret reagerar.", cardByDefault: true),
        AllergyType(key: "overkanslighet", word: "Annan överkänslighet", plural: "Annan överkänslighet", about: "Liknar allergi men är inte en allergi.", cardByDefault: true),
        AllergyType(key: "intolerans", word: "Intolerans", plural: "Intoleranser", about: "Kroppen tål inte ämnet, oftast mat.", cardByDefault: false),
        AllergyType(key: "biverkning", word: "Biverkning", plural: "Biverkningar", about: "Oönskad verkan av ett läkemedel.", cardByDefault: false),
        AllergyType(key: "okant", word: "Okänt", plural: "Okänd typ", about: "Ingen har sagt vilken typ det är.", cardByDefault: true),
    ]
    public static func of(_ key: String) -> AllergyType { all.first { $0.key == key } ?? all[all.count - 1] }
    static func order(_ key: String) -> Int { all.firstIndex { $0.key == key } ?? all.count }
}

public enum AllergyCertainty {
    public static let keys = ["bekraftad", "misstankt"]
    /// The words stand apart from the paper marks "Bekräftad / Ej bekräftad" (those are about a value read from a document).
    public static func word(_ key: String) -> String { key == "bekraftad" ? "Bekräftad av vården" : "Misstänkt, egen uppgift" }
    public static func short(_ key: String) -> String { key == "bekraftad" ? "bekräftad av vården" : "misstänkt" }
}

/// How a pen's printed date stands today.
public enum PenStatus: Equatable { case unknown, good, soon, expired }

/// One line of the card's medicines.
public struct CardMedicine: Equatable, Identifiable {
    public let id: String, text: String
    /// ATC code starts with B01A — the group is named literally; the app flags no other group.
    public let thinner: Bool
}
public struct CardAllergy: Equatable, Identifiable {
    public let id: String, substance: String, typeWord: String, reaction: String, certainty: String
    public let anaphylaxis: Bool
    /// "Penicillin — allergi — nässelutslag — bekräftad av vården"
    public var line: String { [substance, typeWord.lowercased(), reaction, certainty].filter { !$0.isEmpty }.joined(separator: " — ") }
}

/// The emergency card of one person, in the order a crew reads it. Built from card fields ONLY.
public struct EmergencyCard: Equatable {
    public var personID = ""
    public var name = ""
    /// "född 1968-04-12 · 58 år"
    public var bornLine = ""
    public var personnummer = ""
    public var language = ""
    /// Anaphylaxis first, then by type and name.
    public var allergies: [CardAllergy] = []
    public var noKnownDrugAllergies = false
    /// "Epipen 300 mikrogram · förvaras i röda väskan" — never how many.
    public var pens: [String] = []
    public var hasPlan = false
    public var conditions = ""
    public var thinners: [CardMedicine] = []
    public var otherMedicines: [CardMedicine] = []
    public var implants = ""
    public var important = ""
    public var contacts: [EmergencyContact] = []
    /// "A RhD positiv · enligt blodgivarkort" — last and small: care always tests itself.
    public var bloodLine = ""
    /// The word where the person has said nothing — never to be read as "none".
    public static let notFilled = "Ej ifyllt"
    public static let noDrugAllergies = "Inga kända läkemedelsallergier"
    public static let planLine = "Skriftlig åtgärdsplan finns (i appen)"
    public static let footer = "Uppgifter lämnade av personen själv · inte en journal"
    public var allergiesAreEmpty: Bool { allergies.isEmpty && !noKnownDrugAllergies }
    /// The person has put something on the card themselves (the medicines list alone does not count: it fills in by itself).
    public var hasOwnContent: Bool {
        !allergiesAreEmpty || !pens.isEmpty || !conditions.isEmpty || !implants.isEmpty || !important.isEmpty || !contacts.isEmpty || !bloodLine.isEmpty || !language.isEmpty
    }
    /// Nothing at all has been filled in beyond the name.
    public var isBlank: Bool {
        allergiesAreEmpty && pens.isEmpty && conditions.isEmpty && thinners.isEmpty && otherMedicines.isEmpty && implants.isEmpty && important.isEmpty && contacts.isEmpty && bloodLine.isEmpty
    }
}

/// One field of Apple's Medical ID with the text to type into it.
public struct MedicalIDField: Equatable, Identifiable {
    public let key: String
    /// Apple's own name of the field, from the facts file.
    public let appleName: String
    public let text: String
    /// Emergency contacts cannot be pasted: Apple picks them from the Contacts app.
    public let copyable: Bool
    public var id: String { key }
}

public struct AllergiFacts: Codable, Equatable {
    public struct Source: Codable, Equatable, Identifiable { public let key, name, what, url, checked: String; public var id: String { key } }
    public struct FieldName: Codable, Equatable { public let key, name: String }
    public let checked: String
    /// Step-by-step lines for Apple's Medical ID, in Apple's own Swedish words.
    public let medicalIDSteps: [String]
    public let medicalIDLocked: [String]
    public let medicalIDFields: [FieldName]
    public let medicalIDSource: String
    public let sources: [Source]
    public static let shared: AllergiFacts = {
        // Without the file the page still works — the app must never stop. `Tools/release.sh` checks the file is in the build.
        guard let url = Bundle.module.url(forResource: "allergier-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(AllergiFacts.self, from: data) else { return .fallback }
        return f
    }()
    static let fallback = AllergiFacts(checked: "", medicalIDSteps: [], medicalIDLocked: [], medicalIDFields: [], medicalIDSource: "", sources: [
        Source(key: "112", name: "112", what: "Vid fara för liv.", url: "https://www.sosalarm.se/", checked: "")])
    public func fieldName(_ key: String, default d: String) -> String { medicalIDFields.first { $0.key == key }?.name ?? d }
}

public enum AllergiRules {
    // MARK: Lists

    /// The ones that apply, in the order a reader needs: anaphylaxis first, then type, then category, then name.
    public static func active(_ data: AppData, person: String) -> [Allergy] {
        data.of(data.allergies, person).filter { $0.endedDay.isEmpty }.sorted(by: before)
    }
    /// "Tidigare, gäller inte längre": kept as history, newest first; never on the card.
    public static func ended(_ data: AppData, person: String) -> [Allergy] {
        data.of(data.allergies, person).filter { !$0.endedDay.isEmpty }.sorted { ($0.endedDay, $0.substance, $0.id) > ($1.endedDay, $1.substance, $1.id) }
    }
    static func before(_ a: Allergy, _ b: Allergy) -> Bool {
        (a.anaphylaxis ? 0 : 1, AllergyType.order(a.type), AllergyCategory.order(a.category), a.substance.lowercased(), a.id)
            < (b.anaphylaxis ? 0 : 1, AllergyType.order(b.type), AllergyCategory.order(b.category), b.substance.lowercased(), b.id)
    }
    /// The active ones grouped by type, in the types' order; empty types are left out.
    public static func byType(_ data: AppData, person: String) -> [(type: AllergyType, items: [Allergy])] {
        let all = active(data, person: person)
        return AllergyType.all.compactMap { t in
            let items = all.filter { AllergyType.of($0.type).key == t.key }
            return items.isEmpty ? nil : (t, items)
        }
    }
    /// On the card: active and switched on.
    public static func onCard(_ data: AppData, person: String) -> [Allergy] { active(data, person: person).filter(\.onCard) }

    /// "Penicillin (penicilliner)" — the group only as care wrote it.
    public static func title(_ a: Allergy) -> String {
        let g = a.group.trimmingCharacters(in: .whitespaces)
        return g.isEmpty ? a.substance : "\(a.substance) (\(g))"
    }
    /// "Bekräftad av vården · Exempel Allergimottagning · 2019" or "Misstänkt, egen uppgift".
    public static func certaintyLine(_ a: Allergy) -> String {
        guard a.certainty == "bekraftad" else { return AllergyCertainty.word(a.certainty) }
        return ([AllergyCertainty.word(a.certainty), a.confirmedBy.trimmingCharacters(in: .whitespaces), Day.shown(a.confirmedDay)]).filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// The reaction with "Anafylaxi" first when care has said so.
    public static func reactionText(_ a: Allergy) -> String {
        let r = a.reaction.trimmingCharacters(in: .whitespacesAndNewlines)
        if a.anaphylaxis { return r.isEmpty ? "Anafylaxi" : "Anafylaxi · " + r }
        return r
    }
    /// Whether a new entry of this type starts on the card.
    public static func cardDefault(type: String) -> Bool { AllergyType.of(type).cardByDefault }
    /// Spara needs a substance; a confirmed one needs nothing more (who and when may be unknown).
    public static func canSave(_ a: Allergy) -> Bool { !a.substance.trimmingCharacters(in: .whitespaces).isEmpty }

    // MARK: Pens

    public static func pens(_ data: AppData, person: String) -> [RescuePen] {
        data.of(data.pens, person).sorted { ($0.expiry, $0.name, $0.id) < ($1.expiry, $1.name, $1.id) }
    }
    /// The last day a pen is good: "2027-03" → "2027-03-31"; a full day is itself; anything else nil.
    public static func lastGoodDay(_ expiry: String) -> String? {
        let t = expiry.trimmingCharacters(in: .whitespaces)
        if t.count == 10, Day.isExact(t) { return t }
        guard t.count == 7, Day.isExact(t + "-01"), let next = Day.adding(t + "-01", months: 1) else { return nil }
        return Day.adding(next, days: -1)
    }
    public static func status(_ pen: RescuePen, today: String, noticeDays: Int = 30) -> PenStatus {
        guard let last = lastGoodDay(pen.expiry) else { return .unknown }
        if last < today { return .expired }
        if let left = Day.days(from: today, to: last), left <= noticeDays { return .soon }
        return .good
    }
    /// "går ut mars 2027" · "gick ut mars 2026" · "datum saknas"
    public static func expiryText(_ pen: RescuePen, today: String) -> String {
        switch status(pen, today: today) {
        case .unknown: return "datum saknas"
        case .expired: return "gick ut " + Day.shown(pen.expiry)
        case .good, .soon: return "går ut " + Day.shown(pen.expiry)
        }
    }
    /// "Epipen 300 mikrogram · 2 st · i röda väskan"
    public static func penLine(_ pen: RescuePen) -> String {
        var parts = [pen.name.trimmingCharacters(in: .whitespaces)]
        if pen.count > 1 { parts.append("\(pen.count) st") }
        let place = pen.place.trimmingCharacters(in: .whitespaces)
        if !place.isEmpty { parts.append(place) }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// A typed expiry is fine when empty, "ÅÅÅÅ-MM" or a full day.
    public static func expiryIsValid(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespaces).isEmpty || lastGoodDay(text) != nil }

    /// Today strip: a pen whose printed date is within 30 days (from that day on) or has passed. A fact about a date, never advice.
    public static func todayItems(_ data: AppData, person: String, today: String) -> [TodayItem] {
        pens(data, person: person).compactMap { pen in
            let s = status(pen, today: today)
            guard s == .soon || s == .expired, let last = lastGoodDay(pen.expiry) else { return nil }
            let name = pen.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Adrenalinpennan" : pen.name
            return TodayItem(id: "pen-" + pen.id, kind: .penExpiry, module: "allergier", personID: pen.meta.personID,
                             text: "\(name) · \(expiryText(pen, today: today))", day: last, overdue: s == .expired, recordID: pen.id)
        }
    }

    // MARK: The emergency card

    public static func isThinner(_ m: Medicine) -> Bool { m.atc.trimmingCharacters(in: .whitespaces).uppercased().hasPrefix("B01A") }
    public static let thinnerHeading = "Blodförtunnande (B01A)"

    public static func card(_ data: AppData, person id: String, today: String = Day.today) -> EmergencyCard {
        var c = EmergencyCard()
        guard let p = data.person(id) else { return c }
        c.personID = p.id; c.name = p.name
        var born: [String] = []
        if Day.isValid(p.born) { born.append("född " + p.born); if let age = Day.age(born: p.born, on: today) { born.append("\(age) år") } }
        c.bornLine = born.joined(separator: " · ")
        c.personnummer = p.cardPersonnummer ? p.personnummer : ""
        c.language = clean(p.language)
        c.allergies = onCard(data, person: id).map {
            CardAllergy(id: $0.id, substance: title($0), typeWord: AllergyType.of($0.type).word, reaction: $0.reaction.trimmingCharacters(in: .whitespacesAndNewlines),
                        certainty: AllergyCertainty.short($0.certainty), anaphylaxis: $0.anaphylaxis)
        }
        c.noKnownDrugAllergies = p.noKnownDrugAllergies && !active(data, person: id).contains { $0.category == "lakemedel" }
        c.pens = pens(data, person: id).map { pen in
            let place = pen.place.trimmingCharacters(in: .whitespaces)
            return [pen.name.trimmingCharacters(in: .whitespaces), place.isEmpty ? "" : "förvaras: " + place].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        c.hasPlan = !RichNote.plain(p.allergyPlan).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !p.allergyPlanPaperIDs.isEmpty
        c.conditions = clean(p.cardConditions)
        let meds = LakemedelRules.inUse(data, person: id).map { CardMedicine(id: $0.id, text: LakemedelRules.title($0), thinner: isThinner($0)) }
        c.thinners = meds.filter(\.thinner); c.otherMedicines = meds.filter { !$0.thinner }
        c.implants = clean(p.implants); c.important = clean(p.importantToKnow)
        c.contacts = p.emergencyContacts.filter { !clean($0.name).isEmpty || !clean($0.phone).isEmpty }
        let blood = clean(p.bloodType), source = clean(p.bloodTypeSource)
        c.bloodLine = blood.isEmpty ? "" : (source.isEmpty ? blood + " · egen uppgift" : blood + " · enligt " + source)
        return c
    }
    static func clean(_ s: String) -> String { RichNote.plain(s).trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The card as plain lines, top to bottom — for print, for copying and for the print below.
    public static func cardText(_ c: EmergencyCard) -> [String] {
        var out = [[c.name, c.bornLine, c.personnummer].filter { !$0.isEmpty }.joined(separator: " · ")]
        if !c.language.isEmpty { out.append("Språk: " + c.language) }
        out.append("Överkänslighet: " + allergiesText(c))
        if !c.pens.isEmpty { out.append("Adrenalinpenna: ja · " + c.pens.joined(separator: "; ")) }
        if c.hasPlan { out.append(EmergencyCard.planLine) }
        out.append("Tillstånd och diagnoser: " + (c.conditions.isEmpty ? EmergencyCard.notFilled : c.conditions))
        if !c.thinners.isEmpty { out.append(thinnerHeading + ": " + c.thinners.map(\.text).joined(separator: ", ")) }
        out.append("Läkemedel: " + (c.otherMedicines.isEmpty && c.thinners.isEmpty ? EmergencyCard.notFilled : c.otherMedicines.map(\.text).joined(separator: ", ")))
        out.append("Implantat: " + (c.implants.isEmpty ? EmergencyCard.notFilled : c.implants))
        if !c.important.isEmpty { out.append("Viktigt att veta: " + c.important) }
        out.append("Nödkontakter: " + (c.contacts.isEmpty ? EmergencyCard.notFilled : c.contacts.map(contactLine).joined(separator: "; ")))
        if !c.bloodLine.isEmpty { out.append("Blodgrupp: " + c.bloodLine) }
        return out
    }
    /// "Penicillin — allergi — nässelutslag — bekräftad av vården; …", the one-choice line, or "Ej ifyllt".
    public static func allergiesText(_ c: EmergencyCard) -> String {
        var parts = c.allergies.map { ($0.anaphylaxis ? "ANAFYLAXI: " : "") + $0.line }
        if c.noKnownDrugAllergies { parts.append(EmergencyCard.noDrugAllergies) }
        return parts.isEmpty ? EmergencyCard.notFilled : parts.joined(separator: "; ")
    }
    /// "Maria Testsson · maka · 070-555 01 23"
    public static func contactLine(_ k: EmergencyContact) -> String {
        [k.name, k.relation, k.phone].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: Apple's Medical ID

    /// A short, stable print of what the card SAYS (not of when anything was saved): the same card gives the same print on
    /// every device, so a sync from the other device never makes a card look changed. Age is left out (it changes by itself).
    public static func print(_ c: EmergencyCard) -> String {
        // Only what the person has stated goes in — never a heading or a word like "Ej ifyllt", so a later version that
        // rewords the card does not make every card look changed.
        let unit = "\u{1F}"
        var fields: [String] = [c.name, c.personnummer, c.language, c.noKnownDrugAllergies ? "1" : "0", c.hasPlan ? "1" : "0", c.conditions, c.implants, c.important, c.bloodLine]
        fields += c.allergies.flatMap { [$0.substance, $0.typeWord, $0.reaction, $0.certainty, $0.anaphylaxis ? "1" : "0"] }
        fields.append("pens"); fields += c.pens
        fields.append("thin"); fields += c.thinners.map(\.text)
        fields.append("meds"); fields += c.otherMedicines.map(\.text)
        fields.append("ice"); fields += c.contacts.flatMap { [$0.name, $0.relation, $0.phone] }
        var h: UInt64 = 0xcbf29ce484222325
        for b in fields.joined(separator: unit).utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return String(h, radix: 16)
    }
    public enum MedicalIDState: Equatable { case never, inLine(day: String), changed(since: String) }
    /// Whether the card changed after the person last brought Medical ID in line. A blank card asks for nothing.
    public static func medicalIDState(_ data: AppData, person id: String) -> MedicalIDState {
        guard let p = data.person(id) else { return .never }
        if p.medicalIDDay.isEmpty { return .never }
        return p.medicalIDPrint == print(card(data, person: id)) ? .inLine(day: p.medicalIDDay) : .changed(since: p.medicalIDDay)
    }
    /// "Förd över 2026-11-28" · "Nödkortet har ändrats sedan 2026-11-28" · "Inte förd över än"
    public static func medicalIDLine(_ s: MedicalIDState) -> String {
        switch s {
        case .never: return "Inte förd över än"
        case .inLine(let day): return "Förd över \(day)"
        case .changed(let since): return "Nödkortet har ändrats sedan \(since)"
        }
    }
    /// The person with the day and the print stamped — what "Klart, jag har fört över" saves.
    public static func markedInLine(_ p: Person, data: AppData, today: String = Day.today) -> Person {
        var out = p
        out.medicalIDDay = today; out.medicalIDPrint = print(card(data, person: p.id, today: today))
        return out
    }
    /// The texts to type into Apple's Medical ID, short enough for its fields, in Apple's field order.
    public static func medicalIDFields(_ c: EmergencyCard, facts: AllergiFacts = .shared) -> [MedicalIDField] {
        let meds = (c.thinners.map { $0.text + " (blodförtunnande)" } + c.otherMedicines.map(\.text)).joined(separator: ", ")
        var notes: [String] = []
        if !c.pens.isEmpty { notes.append("Adrenalinpenna: " + c.pens.joined(separator: "; ")) }
        if !c.implants.isEmpty { notes.append("Implantat: " + c.implants) }
        if !c.important.isEmpty { notes.append(c.important) }
        let allergies = c.allergies.map { ($0.anaphylaxis ? "ANAFYLAXI: " : "") + [$0.substance, $0.reaction].filter { !$0.isEmpty }.joined(separator: " – ") }
            + (c.noKnownDrugAllergies ? [EmergencyCard.noDrugAllergies] : [])
        let blood = c.bloodLine.components(separatedBy: " · ").first ?? ""
        let all = [
            MedicalIDField(key: "conditions", appleName: facts.fieldName("conditions", default: "Hälsotillstånd"), text: c.conditions, copyable: true),
            MedicalIDField(key: "notes", appleName: facts.fieldName("notes", default: "Anteckningar"), text: notes.joined(separator: ". "), copyable: true),
            MedicalIDField(key: "allergies", appleName: facts.fieldName("allergies", default: "Allergier"), text: allergies.joined(separator: "; "), copyable: true),
            MedicalIDField(key: "medicines", appleName: facts.fieldName("medicines", default: "Läkemedel"), text: meds, copyable: true),
            MedicalIDField(key: "blood", appleName: facts.fieldName("blood", default: "Blodgrupp"), text: blood, copyable: false),
            MedicalIDField(key: "language", appleName: facts.fieldName("language", default: "Språk"), text: c.language, copyable: false),
            MedicalIDField(key: "contacts", appleName: facts.fieldName("contacts", default: "Nödkontakter"), text: c.contacts.map(contactLine).joined(separator: "\n"), copyable: false),
        ]
        return all.filter { !$0.text.isEmpty }
    }

    // MARK: Elsewhere in the app

    /// The doctor's page and the profile: Ämne — typ — reaktion, then certainty, source and year. Active ones only.
    public static func summaryLines(_ data: AppData, person: String) -> [SummaryLine] {
        active(data, person: person).map { a in
            let text = [title(a), AllergyType.of(a.type).word.lowercased(), reactionText(a)].filter { !$0.isEmpty }.joined(separator: " — ")
            var detail = [certaintyLine(a)]
            if !a.firstDay.isEmpty { detail.append("först märkt " + Day.shown(a.firstDay)) }
            detail.append(Summary.sourceWord(a.meta))
            return SummaryLine(text: text, detail: detail.joined(separator: " · "))
        }
    }
    /// Band figure: "3 överkänsligheter", plus "penna går ut snart" / "penna har gått ut" when so; "inget inskrivet än" when empty.
    public static func figure(_ data: AppData, person: String, today: String = Day.today) -> String {
        let n = active(data, person: person).count
        var parts: [String] = []
        if n > 0 { parts.append(n == 1 ? "1 överkänslighet" : "\(n) överkänsligheter") }
        // The pen is named on the band only when its date is near or has passed — the band has room for a few words.
        let states = pens(data, person: person).map { status($0, today: today) }
        if states.contains(.expired) { parts.append("penna har gått ut") } else if states.contains(.soon) { parts.append("penna går ut snart") }
        return parts.isEmpty ? "inget inskrivet än" : parts.joined(separator: " · ")
    }
    /// How many things the card still says "Ej ifyllt" about (allergies, conditions, medicines, implants, contacts) — for the amber tile.
    public static func notFilledCount(_ c: EmergencyCard) -> Int {
        [c.allergiesAreEmpty, c.conditions.isEmpty, c.otherMedicines.isEmpty && c.thinners.isEmpty, c.implants.isEmpty, c.contacts.isEmpty].filter { $0 }.count
    }
    public static var sources: [AllergiFacts.Source] { AllergiFacts.shared.sources }
}

import Foundation

// Everything AMS Health Mgt stores, for both people. One file in iCloud (`health.json`), merged record by
// record. The original papers are plain files in the papers folder; a record points to its paper by id.
// 🚨 A new stored field anywhere in here: raise `AppData.currentFormat` by one in the same version.

// MARK: - Where a value came from (one meaning per label, shown on every value and every summary)

public enum Provenance: String, Codable, CaseIterable {
    /// "Från dokument, bekräftad" — read from a paper and confirmed by a person.
    case documentConfirmed
    /// "Från dokument, ej bekräftad" — read from a paper, nobody has checked it yet.
    case documentUnconfirmed
    /// "Skrivet av mig" — typed by a person (also everything brought over from the old Notion notes).
    case typed
    /// "Från en enhet" — measured by a watch, scale or cuff.
    case device
    public init(from decoder: Decoder) throws {
        self = Provenance(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .typed
    }
    public var label: String {
        switch self {
        case .documentConfirmed: return "Från dokument, bekräftad"
        case .documentUnconfirmed: return "Från dokument, ej bekräftad"
        case .typed: return "Skrivet av mig"
        case .device: return "Från en enhet"
        }
    }
    public var short: String {
        switch self {
        case .documentConfirmed: return "Bekräftad"
        case .documentUnconfirmed: return "Ej bekräftad"
        case .typed: return "Skrivet av mig"
        case .device: return "Från en enhet"
        }
    }
}

/// The spot on the original page a value was read from — for the cut-out shown beside it.
public struct SourceRef: Codable, Equatable {
    public var paperID: String
    /// 1 = the first page.
    public var page: Int
    /// The spot on the page, each 0…1 of the page's width and height, origin top-left. All zero = whole page.
    public var x: Double, y: Double, w: Double, h: Double
    /// The text exactly as printed there ("0,5 mmol/L").
    public var printed: String
    /// Why the reader was not sure of this line ("Batchnummer för dos 2 är svårläst"); "" = it was sure. Shown first when confirming.
    public var unsure: String
    public init(paperID: String = "", page: Int = 1, x: Double = 0, y: Double = 0, w: Double = 0, h: Double = 0, printed: String = "", unsure: String = "") {
        self.paperID = paperID; self.page = page; self.x = x; self.y = y; self.w = w; self.h = h; self.printed = printed; self.unsure = unsure
    }
    enum CodingKeys: String, CodingKey { case paperID, page, x, y, w, h, printed, unsure }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        paperID = try c.get(.paperID, ""); page = try c.get(.page, 1)
        x = try c.get(.x, 0); y = try c.get(.y, 0); w = try c.get(.w, 0); h = try c.get(.h, 0); printed = try c.get(.printed, ""); unsure = try c.get(.unsure, "")
    }
    public var hasSpot: Bool { w > 0 && h > 0 }
}

/// What every record carries.
public struct Meta: Codable, Equatable {
    /// Whose record. "" = both of us ("Vi två").
    public var personID: String
    public var createdAt: Date
    public var modifiedAt: Date
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    public var deletedAt: Date?
    /// Who made the last change ("Erik på Erik's iPhone").
    public var changedBy: String
    public var provenance: Provenance
    /// Where it came from, in a word shown beside the label: "Notion", "Garmin", "Apple Hälsa", "1177" …
    public var origin: String
    public var source: SourceRef?
    public var confirmedAt: Date?
    /// A fingerprint of the record as an import wrote it ("notion:<hash>"), so a second import can tell
    /// "unchanged since the import" from "edited in the app" — an edited record is never overwritten.
    public var importMark: String
    public init(personID: String = "", provenance: Provenance = .typed, origin: String = "", source: SourceRef? = nil, now: Date = Date(), by: String = "") {
        self.personID = personID; createdAt = now.toMillisecond; modifiedAt = now.toMillisecond; deletedAt = nil; changedBy = by
        self.provenance = provenance; self.origin = origin; self.source = source; confirmedAt = nil; importMark = ""
    }
    /// For a record whose file entry carries no bookkeeping at all: nobody's, and older than anything — so it never
    /// wins a merge by accident and never looks freshly changed.
    public static var unknown: Meta { var m = Meta(now: .distantPast); m.createdAt = .distantPast; m.modifiedAt = .distantPast; return m }
    enum CodingKeys: String, CodingKey { case personID, createdAt, modifiedAt, deletedAt, changedBy, provenance, origin, source, confirmedAt, importMark }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        personID = try c.get(.personID, ""); createdAt = try c.get(.createdAt, .distantPast); modifiedAt = try c.get(.modifiedAt, .distantPast)
        deletedAt = try c.opt(.deletedAt); changedBy = try c.get(.changedBy, ""); provenance = try c.get(.provenance, .typed)
        origin = try c.get(.origin, ""); source = try c.opt(.source); confirmedAt = try c.opt(.confirmedAt); importMark = try c.get(.importMark, "")
    }
}

// MARK: - People

public struct Person: Record {
    public static let kindName = "Person"
    public var id: String
    public var meta: Meta
    public var name: String
    /// "ÅÅÅÅ-MM-DD". Needed for ages in vaccine schedules and risk scores.
    public var born: String
    /// "man", "kvinna" or "" — only for the published formulas that ask for it.
    public var sex: String
    /// "ÅÅÅÅMMDD-XXXX". Shown only on the printed summary; never sent anywhere.
    public var personnummer: String
    /// Two plain lines until Allergies and Medicines are built.
    public var hypersensitivity: String
    public var medicinesNow: String
    /// When and by whom each of the two lines was last changed (0.1 "visa"; nil/"" on older files).
    public var hypersensitivityAt: Date?
    public var hypersensitivityBy: String
    public var medicinesNowAt: Date?
    public var medicinesNowBy: String
    /// Where the person is listed (vårdcentral) — a directory entry id.
    public var listedAtID: String
    public var order: Int
    /// "Målvärde enligt din läkare" per lab key ("ldl" → "under 2,6 mmol/L"), typed by the person from what a doctor said. Never a research number.
    public var doctorTargets: [String: String]
    /// The day the person last compared the app's medicine list with the one at the pharmacy or on 1177 (0.5). "" = never.
    public var medicineListCheckedDay: String
    /// Tandvård (0.6): the day the dentist started the person's current 12-month period of the state dental support, as the receipt prints it. "" = not said.
    public var dentalPeriodStart: String
    /// Tandvård (0.6): the person has dental care at a fixed price (abonnemangstandvård, "Frisktandvård").
    public var dentalSubscription: Bool
    /// Kroppsvård (0.7): the time of the one daily reminder for home exercises, "HH:MM"; "" = off.
    public var exerciseReminder: String
    // Allergier + nödkort (0.9). All typed by the person; the app never works any of it out.
    /// Blood type exactly as the person states it ("A RhD positiv"), and where that comes from ("blodgivarkort"). "" = not said.
    public var bloodType: String = ""
    public var bloodTypeSource: String = ""
    /// Pacemaker, implants and the like, as written. "" = not said.
    public var implants: String = ""
    /// "Viktigt att veta" on the emergency card, as written.
    public var importantToKnow: String = ""
    /// "Tillstånd och diagnoser" on the emergency card (diabetes, epilepsy …), as written; and the language the person speaks.
    public var cardConditions: String = ""
    public var language: String = ""
    /// The person states "Inga kända läkemedelsallergier". Without it and without any entry the card says "Ej ifyllt" — never "none".
    public var noKnownDrugAllergies: Bool = false
    public var emergencyContacts: [EmergencyContact] = []
    /// The doctor's written plan for an allergic reaction, typed off the paper (a rich note), and the paper itself.
    public var allergyPlan: String = ""
    public var allergyPlanPaperIDs: [String] = []
    /// The emergency card may be opened without unlocking the app (the owner's choice; on by default).
    public var cardOpen: Bool = true
    /// The card also shows the personnummer (off by default: the card can be read without the lock).
    public var cardPersonnummer: Bool = false
    /// The day the person last brought Apple's Medical ID in line with the card, and the card's print that day (`AllergiRules.print`). "" = never.
    public var medicalIDDay: String = ""
    public var medicalIDPrint: String = ""
    /// 1.1 Hud: skin type "1"–"6" ("" = not chosen) and the last day "Klar med hudkollen" was pressed.
    public var skinType: String = ""
    public var skinCheckDay: String = ""
    /// 1.3 Sömn: the hours the person aims for, in minutes (0 = not said; the page then uses 7 hours).
    public var sleepGoalMinutes: Int = 0
    public init(id: String = newID("person"), meta: Meta = Meta(), name: String = "", born: String = "", sex: String = "", personnummer: String = "",
                hypersensitivity: String = "", medicinesNow: String = "", listedAtID: String = "", order: Int = 0, doctorTargets: [String: String] = [:],
                hypersensitivityAt: Date? = nil, hypersensitivityBy: String = "", medicinesNowAt: Date? = nil, medicinesNowBy: String = "", medicineListCheckedDay: String = "",
                dentalPeriodStart: String = "", dentalSubscription: Bool = false, exerciseReminder: String = "") {
        self.dentalPeriodStart = dentalPeriodStart; self.dentalSubscription = dentalSubscription; self.exerciseReminder = exerciseReminder
        self.id = id; self.meta = meta; self.name = name; self.born = born; self.sex = sex; self.personnummer = personnummer; self.medicineListCheckedDay = medicineListCheckedDay
        self.hypersensitivity = hypersensitivity; self.medicinesNow = medicinesNow; self.listedAtID = listedAtID; self.order = order; self.doctorTargets = doctorTargets
        self.hypersensitivityAt = hypersensitivityAt; self.hypersensitivityBy = hypersensitivityBy; self.medicinesNowAt = medicinesNowAt; self.medicinesNowBy = medicinesNowBy
    }
    enum CodingKeys: String, CodingKey { case sleepGoalMinutes, id, meta, name, born, sex, personnummer, hypersensitivity, medicinesNow, listedAtID, order, doctorTargets, hypersensitivityAt, hypersensitivityBy, medicinesNowAt, medicinesNowBy, medicineListCheckedDay, dentalPeriodStart, dentalSubscription, exerciseReminder, bloodType, bloodTypeSource, implants, importantToKnow, emergencyContacts, cardConditions, language, noKnownDrugAllergies, allergyPlan, allergyPlanPaperIDs, cardOpen, cardPersonnummer, medicalIDDay, medicalIDPrint, skinType, skinCheckDay }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); born = try c.get(.born, ""); sex = try c.get(.sex, "")
        personnummer = try c.get(.personnummer, ""); hypersensitivity = try c.get(.hypersensitivity, ""); medicinesNow = try c.get(.medicinesNow, "")
        listedAtID = try c.get(.listedAtID, ""); order = try c.get(.order, 0); doctorTargets = try c.get(.doctorTargets, [:])
        hypersensitivityAt = try c.opt(.hypersensitivityAt); hypersensitivityBy = try c.get(.hypersensitivityBy, "")
        medicinesNowAt = try c.opt(.medicinesNowAt); medicinesNowBy = try c.get(.medicinesNowBy, "")
        medicineListCheckedDay = try c.get(.medicineListCheckedDay, "")
        dentalPeriodStart = try c.get(.dentalPeriodStart, ""); dentalSubscription = try c.get(.dentalSubscription, false)
        exerciseReminder = try c.get(.exerciseReminder, "")
        bloodType = try c.get(.bloodType, ""); bloodTypeSource = try c.get(.bloodTypeSource, ""); implants = try c.get(.implants, "")
        importantToKnow = try c.get(.importantToKnow, ""); emergencyContacts = try c.get(.emergencyContacts, [])
        cardConditions = try c.get(.cardConditions, ""); language = try c.get(.language, ""); noKnownDrugAllergies = try c.get(.noKnownDrugAllergies, false)
        allergyPlan = try c.get(.allergyPlan, ""); allergyPlanPaperIDs = try c.get(.allergyPlanPaperIDs, [])
        cardOpen = try c.get(.cardOpen, true); cardPersonnummer = try c.get(.cardPersonnummer, false)
        medicalIDDay = try c.get(.medicalIDDay, ""); medicalIDPrint = try c.get(.medicalIDPrint, "")
        skinType = try c.get(.skinType, ""); skinCheckDay = try c.get(.skinCheckDay, ""); sleepGoalMinutes = try c.get(.sleepGoalMinutes, 0)
    }
}

// MARK: - Papers (the original documents)

public struct Paper: Record {
    public static let kindName = "Dokument"
    public enum Status: String, Codable {
        /// In the tray, not read yet.
        case waiting
        /// Being read right now.
        case reading
        /// Read; its values are filed as "ej bekräftad".
        case filed
        /// Every value from it has been confirmed.
        case confirmed
        /// Could not be read (no key, no network, an error) — the paper itself is safe.
        case failed
        public init(from decoder: Decoder) throws { self = Status(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .waiting }
    }
    public var id: String
    public var meta: Meta
    public var title: String
    /// "labbsvar", "vaccination", "kallelse", "journal", "kvitto", "recept", "intyg", "annat".
    public var kind: String
    /// The day the paper is about (sample day, visit day) — not the day it was brought in.
    public var day: String
    /// The file inside the papers folder, with its person's subfolder ("Erik/2026-11-30 Labbsvar a1b2.pdf").
    public var file: String
    public var originalName: String
    public var pages: Int
    /// A fingerprint of the file, so the same paper is not brought in twice.
    public var sha256: String
    public var status: Status
    /// One plain sentence about what the paper is ("Blodprov 12 mars 2025, 14 värden").
    public var summary: String
    /// Bits nobody could read — the "att göra klart" list.
    public var unclear: [String]
    /// Which module it belongs to ("vaccin", "livslangd", "tandvard" …), "" = not sorted yet.
    public var module: String
    public var whoIssued: String
    public var readAt: Date?
    public var readBy: String
    public var failure: String
    /// The text Apple's on-device reader found, for searching. Never sent anywhere.
    public var searchText: String
    public init(id: String = newID("paper"), meta: Meta = Meta(), title: String = "", kind: String = "annat", day: String = "", file: String = "", originalName: String = "",
                pages: Int = 1, sha256: String = "", status: Status = .waiting, summary: String = "", unclear: [String] = [], module: String = "", whoIssued: String = "",
                readAt: Date? = nil, readBy: String = "", failure: String = "", searchText: String = "") {
        self.id = id; self.meta = meta; self.title = title; self.kind = kind; self.day = day; self.file = file; self.originalName = originalName
        self.pages = pages; self.sha256 = sha256; self.status = status; self.summary = summary; self.unclear = unclear; self.module = module
        self.whoIssued = whoIssued; self.readAt = readAt; self.readBy = readBy; self.failure = failure; self.searchText = searchText
    }
    enum CodingKeys: String, CodingKey { case id, meta, title, kind, day, file, originalName, pages, sha256, status, summary, unclear, module, whoIssued, readAt, readBy, failure, searchText }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); title = try c.get(.title, ""); kind = try c.get(.kind, "annat"); day = try c.get(.day, "")
        file = try c.get(.file, ""); originalName = try c.get(.originalName, ""); pages = try c.get(.pages, 1); sha256 = try c.get(.sha256, ""); status = try c.get(.status, .waiting)
        summary = try c.get(.summary, ""); unclear = try c.get(.unclear, []); module = try c.get(.module, ""); whoIssued = try c.get(.whoIssued, "")
        readAt = try c.opt(.readAt); readBy = try c.get(.readBy, ""); failure = try c.get(.failure, ""); searchText = try c.get(.searchText, "")
    }
}

// MARK: - Vaccines

public struct VaccineDose: Record {
    public static let kindName = "Vaccindos"
    public var id: String
    public var meta: Meta
    /// The product as printed ("FSME-Immun", "Comirnaty", "Shingrix").
    public var product: String
    /// What it protects against, as keys from the vaccine facts ("tbe", "covid19", "baltros", "stelkramp" …).
    public var diseases: [String]
    public var day: String
    /// "Dos 2", "Påfyllnadsdos" — as on the card.
    public var doseLabel: String
    public var doseNumber: Int
    /// How many doses the series has when the card says so ("2 (3)" → 3). 0 = not said.
    public var seriesTotal: Int
    public var batch: String
    public var place: String
    public var vaccinator: String
    public var country: String
    /// false = a dose I plan ("planerad av mig"), true = given.
    public var given: Bool
    public var cost: Double?
    public var note: String
    public var paperIDs: [String]
    public init(id: String = newID("dose"), meta: Meta = Meta(), product: String = "", diseases: [String] = [], day: String = "", doseLabel: String = "", doseNumber: Int = 0,
                seriesTotal: Int = 0, batch: String = "", place: String = "", vaccinator: String = "", country: String = "", given: Bool = true, cost: Double? = nil,
                note: String = "", paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.product = product; self.diseases = diseases; self.day = day; self.doseLabel = doseLabel; self.doseNumber = doseNumber
        self.seriesTotal = seriesTotal; self.batch = batch; self.place = place; self.vaccinator = vaccinator; self.country = country; self.given = given
        self.cost = cost; self.note = note; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, product, diseases, day, doseLabel, doseNumber, seriesTotal, batch, place, vaccinator, country, given, cost, note, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); product = try c.get(.product, ""); diseases = try c.get(.diseases, []); day = try c.get(.day, "")
        doseLabel = try c.get(.doseLabel, ""); doseNumber = try c.get(.doseNumber, 0); seriesTotal = try c.get(.seriesTotal, 0); batch = try c.get(.batch, ""); place = try c.get(.place, "")
        vaccinator = try c.get(.vaccinator, ""); country = try c.get(.country, ""); given = try c.get(.given, true); cost = try c.opt(.cost); note = try c.get(.note, ""); paperIDs = try c.get(.paperIDs, [])
    }
}

// MARK: - Blood values

public struct LabValue: Record {
    public static let kindName = "Blodvärde"
    public var id: String
    public var meta: Meta
    /// The name exactly as printed, prefix included ("fP-Glukos", "B-HbA1c", "P-LDL-kolesterol").
    public var analysis: String
    /// The key that groups the same test over the years (from the lab facts), "" when not matched.
    public var key: String
    /// The value exactly as printed ("0,5", "<5", "Negativ").
    public var printed: String
    /// The number, when the printed value is one. A "<" or ">" value keeps its number here and the sign in `comparator`.
    public var number: Double?
    /// "", "<" or ">".
    public var comparator: String
    /// The unit exactly as printed ("mmol/mol", "µkat/L").
    public var unit: String
    /// The lab's own normal range exactly as printed ("3,5–5,0").
    public var rangePrinted: String
    public var rangeLow: Double?
    public var rangeHigh: Double?
    public var sampleDay: String
    /// "08:15" or "".
    public var sampleTime: String
    public var lab: String
    /// The NPU code — only when printed on the paper or matched from the official list. Never invented.
    public var npu: String
    /// All values from one blood draw share this.
    public var drawID: String
    /// When a person has looked at a value outside the lab's range (it then leaves the Today strip).
    public var seenAt: Date?
    public var note: String
    public init(id: String = newID("lab"), meta: Meta = Meta(), analysis: String = "", key: String = "", printed: String = "", number: Double? = nil, comparator: String = "",
                unit: String = "", rangePrinted: String = "", rangeLow: Double? = nil, rangeHigh: Double? = nil, sampleDay: String = "", sampleTime: String = "",
                lab: String = "", npu: String = "", drawID: String = "", seenAt: Date? = nil, note: String = "") {
        self.id = id; self.meta = meta; self.analysis = analysis; self.key = key; self.printed = printed; self.number = number; self.comparator = comparator
        self.unit = unit; self.rangePrinted = rangePrinted; self.rangeLow = rangeLow; self.rangeHigh = rangeHigh; self.sampleDay = sampleDay
        self.sampleTime = sampleTime; self.lab = lab; self.npu = npu; self.drawID = drawID; self.seenAt = seenAt; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, analysis, key, printed, number, comparator, unit, rangePrinted, rangeLow, rangeHigh, sampleDay, sampleTime, lab, npu, drawID, seenAt, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); analysis = try c.get(.analysis, ""); key = try c.get(.key, ""); printed = try c.get(.printed, "")
        number = try c.opt(.number); comparator = try c.get(.comparator, ""); unit = try c.get(.unit, ""); rangePrinted = try c.get(.rangePrinted, "")
        rangeLow = try c.opt(.rangeLow); rangeHigh = try c.opt(.rangeHigh); sampleDay = try c.get(.sampleDay, ""); sampleTime = try c.get(.sampleTime, "")
        lab = try c.get(.lab, ""); npu = try c.get(.npu, ""); drawID = try c.get(.drawID, ""); seenAt = try c.opt(.seenAt); note = try c.get(.note, "")
    }
    public enum Position { case within, over, under, unknown }
    /// Against the LAB'S OWN range only. A "<" or ">" value is judged only when the sign makes it certain.
    public var position: Position {
        guard let n = number, rangeLow != nil || rangeHigh != nil else { return .unknown }
        switch comparator {
        case "<":   // the true value is somewhere below n
            if let lo = rangeLow, n <= lo { return .under }
            if let hi = rangeHigh, n > hi { return .unknown }
            return rangeLow == nil ? .within : .unknown
        case ">":   // the true value is somewhere above n
            if let hi = rangeHigh, n >= hi { return .over }
            if let lo = rangeLow, n < lo { return .unknown }
            return rangeHigh == nil ? .within : .unknown
        default:
            if let hi = rangeHigh, n > hi { return .over }
            if let lo = rangeLow, n < lo { return .under }
            return .within
        }
    }
}

// MARK: - Measurements typed in or taken at a clinic (device series live in their own files, see Series)

public struct Measurement: Record {
    public static let kindName = "Mätvärde"
    public var id: String
    public var meta: Meta
    /// A `MeasureKind` raw value.
    public var kind: String
    public var value: Double
    public var unit: String
    public var day: String
    public var time: String
    /// "Hemma", "Mottagning", "Labbtest" — home and clinic values are never drawn on one line.
    public var setting: String
    public var note: String
    public init(id: String = newID("m"), meta: Meta = Meta(), kind: String = "", value: Double = 0, unit: String = "", day: String = "", time: String = "", setting: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.kind = kind; self.value = value; self.unit = unit; self.day = day; self.time = time; self.setting = setting; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, kind, value, unit, day, time, setting, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); kind = try c.get(.kind, ""); value = try c.get(.value, 0); unit = try c.get(.unit, "")
        day = try c.get(.day, ""); time = try c.get(.time, ""); setting = try c.get(.setting, ""); note = try c.get(.note, "")
    }
}

public enum MeasureKind: String, CaseIterable, Codable {
    case restingPulse, vo2max, hrv, weight, systolic, diastolic, height, waist, sleepHours, activeMinutes
    public var name: String {
        switch self {
        case .restingPulse: return "Vilopuls"
        case .vo2max: return "VO2max"
        case .hrv: return "HRV"
        case .weight: return "Vikt"
        case .systolic: return "Blodtryck, övre"
        case .diastolic: return "Blodtryck, undre"
        case .height: return "Längd"
        case .waist: return "Midjemått"
        case .sleepHours: return "Sömn"
        case .activeMinutes: return "Rörelse"
        }
    }
    public var unit: String {
        switch self {
        case .restingPulse: return "slag/min"
        case .vo2max: return "ml/kg/min"
        case .hrv: return "ms"
        case .weight: return "kg"
        case .systolic, .diastolic: return "mmHg"
        case .height, .waist: return "cm"
        case .sleepHours: return "tim"
        case .activeMinutes: return "min/vecka"
        }
    }
}

// MARK: - The timeline (visits and treatments — everything from the old Notion notes lands here)

public struct TimelineEntry: Record {
    public static let kindName = "Besök"
    public var id: String
    public var meta: Meta
    public var day: String
    public var endDay: String
    /// "kiropraktor", "tandlakare", "lakarbesok", "vaccination", "samtal", "massage", "halsokontroll", "blodprov", "fystest", "ansiktsbehandling", "kinaterapi", "webbmote", "annat".
    public var kind: String
    public var title: String
    public var text: String
    /// Who treated or the clinic, as written.
    public var contact: String
    public var cost: Double?
    /// "planerad", "bokad", "pagar", "klar".
    public var status: String
    public var conditionIDs: [String]
    public var paperIDs: [String]
    /// Receipts are papers too; kept apart so costs can show them.
    public var receiptIDs: [String]
    public var directoryID: String
    /// The 30-second note right after a visit (0.5): what the doctor said, and what happens next — typed by the person.
    public var said: String
    public var next: String
    /// When the after-visit question was answered or put away ("Inte nu"), so it leaves the Today strip.
    public var afterAskedAt: Date?
    /// Kroppsvård (0.7), for a body treatment (kiropraktor, massage, fysioterapi, naprapat): the zones treated (`BodyZone` keys),
    /// pain 0–10 before and after as the person felt it, and how the next day felt ("battre", "samma", "samre"; "" = not said).
    public var bodyZones: [String]
    public var painBefore: Int?
    public var painAfter: Int?
    public var nextDay: String
    /// Kostnader (0.10): whether this visit counts toward the outpatient high-cost protection — "" = by its kind
    /// (`KostnaderFacts.countingKinds`), "ja", "nej" (a private clinic without region agreement, say).
    public var ceiling: String = ""
    public init(id: String = newID("visit"), meta: Meta = Meta(), day: String = "", endDay: String = "", kind: String = "annat", title: String = "", text: String = "", contact: String = "",
                cost: Double? = nil, status: String = "klar", conditionIDs: [String] = [], paperIDs: [String] = [], receiptIDs: [String] = [], directoryID: String = "", said: String = "", next: String = "", afterAskedAt: Date? = nil,
                bodyZones: [String] = [], painBefore: Int? = nil, painAfter: Int? = nil, nextDay: String = "") {
        self.bodyZones = bodyZones; self.painBefore = painBefore; self.painAfter = painAfter; self.nextDay = nextDay
        self.id = id; self.meta = meta; self.day = day; self.endDay = endDay; self.kind = kind; self.title = title; self.text = text; self.contact = contact
        self.cost = cost; self.status = status; self.conditionIDs = conditionIDs; self.paperIDs = paperIDs; self.receiptIDs = receiptIDs; self.directoryID = directoryID
        self.said = said; self.next = next; self.afterAskedAt = afterAskedAt
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, endDay, kind, title, text, contact, cost, status, conditionIDs, paperIDs, receiptIDs, directoryID, said, next, afterAskedAt, bodyZones, painBefore, painAfter, nextDay, ceiling }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); endDay = try c.get(.endDay, ""); kind = try c.get(.kind, "annat")
        title = try c.get(.title, ""); text = try c.get(.text, ""); contact = try c.get(.contact, ""); cost = try c.opt(.cost); status = try c.get(.status, "klar")
        conditionIDs = try c.get(.conditionIDs, []); paperIDs = try c.get(.paperIDs, []); receiptIDs = try c.get(.receiptIDs, []); directoryID = try c.get(.directoryID, "")
        said = try c.get(.said, ""); next = try c.get(.next, ""); afterAskedAt = try c.opt(.afterAskedAt)
        bodyZones = try c.get(.bodyZones, []); painBefore = try c.opt(.painBefore); painAfter = try c.opt(.painAfter); nextDay = try c.get(.nextDay, "")
        ceiling = try c.get(.ceiling, "")
    }
}

/// An injury, illness or condition — "angivet av läkare" or "egen anteckning", never a code Claude made up.
public struct Condition: Record {
    public static let kindName = "Hälsoärende"
    public var id: String
    public var meta: Meta
    public var name: String
    public var types: [String]
    public var startDay: String
    public var endDay: String
    /// As written ("Mild – behandling pågår").
    public var status: String
    public var text: String
    public var consequences: String
    /// true = a doctor said so; false = my own note.
    public var statedByDoctor: Bool
    /// ICD-10-SE — only when a paper prints it.
    public var icd10: String
    public var paperIDs: [String]
    public init(id: String = newID("cond"), meta: Meta = Meta(), name: String = "", types: [String] = [], startDay: String = "", endDay: String = "", status: String = "",
                text: String = "", consequences: String = "", statedByDoctor: Bool = false, icd10: String = "", paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.name = name; self.types = types; self.startDay = startDay; self.endDay = endDay; self.status = status
        self.text = text; self.consequences = consequences; self.statedByDoctor = statedByDoctor; self.icd10 = icd10; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, types, startDay, endDay, status, text, consequences, statedByDoctor, icd10, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); types = try c.get(.types, []); startDay = try c.get(.startDay, "")
        endDay = try c.get(.endDay, ""); status = try c.get(.status, ""); text = try c.get(.text, ""); consequences = try c.get(.consequences, "")
        statedByDoctor = try c.get(.statedByDoctor, false); icd10 = try c.get(.icd10, ""); paperIDs = try c.get(.paperIDs, [])
    }
}

/// A medicine, supplement, pharmacy or herbal product — ONE list for all of them (the Läkemedel part, 0.5).
public struct Medicine: Record {
    public static let kindName = "Läkemedel"
    public var id: String
    public var meta: Meta
    public var name: String
    public var substance: String
    public var tradeName: String
    /// "tablett", "spray", "salva", "flytande", "ögondroppar" …
    public var form: String
    public var package: String
    public var dosage: String
    public var instructions: String
    public var area: String
    public var inUse: Bool
    public var startDay: String
    public var endDay: String
    public var effect: String
    public var conditionIDs: [String]
    public var visitIDs: [String]
    public var paperIDs: [String]
    // — added in 0.5 (format 2) —
    /// "recept", "receptfritt", "naturlakemedel", "vaxtbaserat", "kosttillskott", "annat"; "" = not said.
    public var kind: String
    /// The strength as printed ("5 mg", "20 µg").
    public var strength: String
    /// Why it is taken, as written ("mot pollenallergi").
    public var reason: String
    /// Who prescribed or recommended it, as written.
    public var prescriber: String
    /// ATC code and Swedish product number (varunummer) — only when printed on a paper or typed by the person. Never invented.
    public var atc: String
    public var productNumber: String
    /// When it is taken: each either a time ("08:00") or a routine in the person's words ("Efter frukost"). Empty = no fixed moment.
    public var slots: [String]
    /// "Vid behov": taken when needed, never listed as due.
    public var asNeeded: Bool
    /// A separate alert at the time itself (the lock screen never names the medicine).
    public var timeCritical: Bool
    /// A prescription in the Swedish terms: "uttag kvar" and "giltig till" (day). nil / "" = not said.
    public var withdrawalsLeft: Int?
    public var validUntil: String
    /// Why it was stopped, as written.
    public var stopReason: String
    public var note: String
    public init(id: String = newID("med"), meta: Meta = Meta(), name: String = "", substance: String = "", tradeName: String = "", form: String = "", package: String = "",
                dosage: String = "", instructions: String = "", area: String = "", inUse: Bool = false, startDay: String = "", endDay: String = "", effect: String = "",
                conditionIDs: [String] = [], visitIDs: [String] = [], paperIDs: [String] = [],
                kind: String = "", strength: String = "", reason: String = "", prescriber: String = "", atc: String = "", productNumber: String = "", slots: [String] = [],
                asNeeded: Bool = false, timeCritical: Bool = false, withdrawalsLeft: Int? = nil, validUntil: String = "", stopReason: String = "", note: String = "") {
        self.kind = kind; self.strength = strength; self.reason = reason; self.prescriber = prescriber; self.atc = atc; self.productNumber = productNumber; self.slots = slots
        self.asNeeded = asNeeded; self.timeCritical = timeCritical; self.withdrawalsLeft = withdrawalsLeft; self.validUntil = validUntil; self.stopReason = stopReason; self.note = note
        self.id = id; self.meta = meta; self.name = name; self.substance = substance; self.tradeName = tradeName; self.form = form; self.package = package
        self.dosage = dosage; self.instructions = instructions; self.area = area; self.inUse = inUse; self.startDay = startDay; self.endDay = endDay
        self.effect = effect; self.conditionIDs = conditionIDs; self.visitIDs = visitIDs; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, substance, tradeName, form, package, dosage, instructions, area, inUse, startDay, endDay, effect, conditionIDs, visitIDs, paperIDs,
                              kind, strength, reason, prescriber, atc, productNumber, slots, asNeeded, timeCritical, withdrawalsLeft, validUntil, stopReason, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); substance = try c.get(.substance, ""); tradeName = try c.get(.tradeName, "")
        form = try c.get(.form, ""); package = try c.get(.package, ""); dosage = try c.get(.dosage, ""); instructions = try c.get(.instructions, ""); area = try c.get(.area, "")
        inUse = try c.get(.inUse, false); startDay = try c.get(.startDay, ""); endDay = try c.get(.endDay, ""); effect = try c.get(.effect, "")
        conditionIDs = try c.get(.conditionIDs, []); visitIDs = try c.get(.visitIDs, []); paperIDs = try c.get(.paperIDs, [])
        kind = try c.get(.kind, ""); strength = try c.get(.strength, ""); reason = try c.get(.reason, ""); prescriber = try c.get(.prescriber, ""); atc = try c.get(.atc, "")
        productNumber = try c.get(.productNumber, ""); slots = try c.get(.slots, []); asNeeded = try c.get(.asNeeded, false); timeCritical = try c.get(.timeCritical, false)
        withdrawalsLeft = try c.opt(.withdrawalsLeft); validUntil = try c.get(.validUntil, ""); stopReason = try c.get(.stopReason, ""); note = try c.get(.note, "")
    }
}

/// One moment a medicine was due, and what the person did: taken, later, or skipped (with why). 0.5.
/// The id is made from the medicine, the day and the moment (`Intake.id(...)`), so the same tick on two devices is ONE record.
public struct Intake: Record {
    public static let kindName = "Intag"
    public var id: String
    public var meta: Meta
    public var medicineID: String
    public var day: String
    /// The moment as it stands on the medicine ("08:00", "Efter frukost"); "" for a medicine taken when needed.
    public var slot: String
    /// "tagit", "senare", "hoppat".
    public var status: String
    public var why: String
    public var at: Date?
    public static func id(medicine: String, day: String, slot: String) -> String { "intake_\(medicine)_\(day)_\(slot)" }
    public init(id: String = newID("intake"), meta: Meta = Meta(), medicineID: String = "", day: String = "", slot: String = "", status: String = "tagit", why: String = "", at: Date? = nil) {
        self.id = id; self.meta = meta; self.medicineID = medicineID; self.day = day; self.slot = slot; self.status = status; self.why = why; self.at = at
    }
    enum CodingKeys: String, CodingKey { case id, meta, medicineID, day, slot, status, why, at }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); medicineID = try c.get(.medicineID, ""); day = try c.get(.day, ""); slot = try c.get(.slot, "")
        status = try c.get(.status, "tagit"); why = try c.get(.why, ""); at = try c.opt(.at)
    }
}

/// A line inside a health issue's case folder (0.5): a question for the next visit, a next step, or a diary line.
public struct CaseNote: Record {
    public static let kindName = "Ärendeanteckning"
    public var id: String
    public var meta: Meta
    public var conditionID: String
    /// "fraga" (a question for the next visit), "steg" (a next step / follow-up), "dagbok" (symptom diary).
    public var kind: String
    /// The day it was written (diary: the day it is about).
    public var day: String
    public var text: String
    /// Diary only: how it felt, 0–10, when the person chose to say. nil = not said.
    public var level: Int?
    /// A next step's day, when it has one ("" = no day).
    public var dueDay: String
    /// A question that was asked / a step that was done.
    public var doneAt: Date?
    /// What the doctor answered (questions), typed by the person.
    public var answer: String
    /// The visit it was asked at or came from.
    public var visitID: String
    public init(id: String = newID("note"), meta: Meta = Meta(), conditionID: String = "", kind: String = "dagbok", day: String = "", text: String = "", level: Int? = nil,
                dueDay: String = "", doneAt: Date? = nil, answer: String = "", visitID: String = "") {
        self.id = id; self.meta = meta; self.conditionID = conditionID; self.kind = kind; self.day = day; self.text = text; self.level = level
        self.dueDay = dueDay; self.doneAt = doneAt; self.answer = answer; self.visitID = visitID
    }
    enum CodingKeys: String, CodingKey { case id, meta, conditionID, kind, day, text, level, dueDay, doneAt, answer, visitID }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); conditionID = try c.get(.conditionID, ""); kind = try c.get(.kind, "dagbok"); day = try c.get(.day, "")
        text = try c.get(.text, ""); level = try c.opt(.level); dueDay = try c.get(.dueDay, ""); doneAt = try c.opt(.doneAt); answer = try c.get(.answer, ""); visitID = try c.get(.visitID, "")
    }
}

/// One tooth of one person (0.6 Tandvård). Only a tooth the person has said something about is stored; a tooth
/// without a record is simply there. Teeth are numbered the way dentists do it (FDI: 11–18, 21–28, 31–38, 41–48).
public struct Tooth: Record {
    public static let kindName = "Tand"
    public var id: String
    public var meta: Meta
    public var fdi: Int
    /// "" (finns), "saknas", "utdragen", "ej_frambruten", "implantat".
    public var state: String
    public var note: String
    /// The same tooth on two devices is ONE record.
    public static func id(person: String, fdi: Int) -> String { "tooth_\(person)_\(fdi)" }
    public init(id: String = newID("tooth"), meta: Meta = Meta(), fdi: Int = 0, state: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.fdi = fdi; self.state = state; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, fdi, state, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); fdi = try c.get(.fdi, 0); state = try c.get(.state, ""); note = try c.get(.note, "")
    }
}

/// One thing done at the dentist's or the hygienist's (0.6 Tandvård): a filling, a crown, a cleaning, an X-ray …
/// It can belong to several teeth (a bridge) or to none (the whole mouth). Codes and the three amounts are written
/// off the receipt exactly as printed — the app never works them out.
public struct DentalWork: Record {
    public static let kindName = "Tandåtgärd"
    public var id: String
    public var meta: Meta
    public var day: String
    /// A key of `DentalKind.all` ("fyllning", "krona", "rotfyllning", "rengoring", "rontgen" …).
    public var kind: String
    /// FDI numbers; empty = the whole mouth.
    public var teeth: [Int]
    /// Tooth surfaces as the dentist writes them: "M", "D", "O", "B", "L".
    public var surfaces: [String]
    public var material: String
    /// TLV's "åtgärdskod" and the "tillståndskod", only as printed on the receipt.
    public var code: String
    public var conditionCode: String
    /// The clinic's price, the state's reference price and "ersättning från Försäkringskassan" — the three numbers a receipt lists per line.
    public var price: Double?
    public var referencePrice: Double?
    public var support: Double?
    /// The visit (a `TimelineEntry` of kind "tandlakare") it was done at, "" = none.
    public var visitID: String
    /// Gum measurement, only when the hygienist's paper states it: number of pockets of 4 mm or more, and bleeding in per cent — as written.
    public var pockets: String
    public var bleeding: String
    public var note: String
    public var paperIDs: [String]
    public init(id: String = newID("dental"), meta: Meta = Meta(), day: String = "", kind: String = "annat", teeth: [Int] = [], surfaces: [String] = [], material: String = "",
                code: String = "", conditionCode: String = "", price: Double? = nil, referencePrice: Double? = nil, support: Double? = nil, visitID: String = "",
                pockets: String = "", bleeding: String = "", note: String = "", paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.day = day; self.kind = kind; self.teeth = teeth; self.surfaces = surfaces; self.material = material
        self.code = code; self.conditionCode = conditionCode; self.price = price; self.referencePrice = referencePrice; self.support = support; self.visitID = visitID
        self.pockets = pockets; self.bleeding = bleeding; self.note = note; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, kind, teeth, surfaces, material, code, conditionCode, price, referencePrice, support, visitID, pockets, bleeding, note, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); kind = try c.get(.kind, "annat")
        teeth = try c.get(.teeth, []); surfaces = try c.get(.surfaces, []); material = try c.get(.material, ""); code = try c.get(.code, ""); conditionCode = try c.get(.conditionCode, "")
        price = try c.opt(.price); referencePrice = try c.opt(.referencePrice); support = try c.opt(.support); visitID = try c.get(.visitID, "")
        pockets = try c.get(.pockets, ""); bleeding = try c.get(.bleeding, ""); note = try c.get(.note, ""); paperIDs = try c.get(.paperIDs, [])
    }
}

/// Something I did myself for an ailment (rest, a tablet, a plaster) — from the old Notion "Own care".
public struct OwnCare: Record {
    public static let kindName = "Egenvård"
    public var id: String
    public var meta: Meta
    public var day: String
    public var title: String
    public var types: [String]
    public var dosage: [String]
    public var conditionIDs: [String]
    public init(id: String = newID("care"), meta: Meta = Meta(), day: String = "", title: String = "", types: [String] = [], dosage: [String] = [], conditionIDs: [String] = []) {
        self.id = id; self.meta = meta; self.day = day; self.title = title; self.types = types; self.dosage = dosage; self.conditionIDs = conditionIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, title, types, dosage, conditionIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); title = try c.get(.title, ""); types = try c.get(.types, [])
        dosage = try c.get(.dosage, []); conditionIDs = try c.get(.conditionIDs, [])
    }
}

// MARK: - Directory, check-up letters, the quarterly form

public struct Contact: Record {
    public static let kindName = "Kontakt"
    public var id: String
    public var meta: Meta
    public var name: String
    /// "vardcentral", "tandlakare", "kiropraktor", "labb", "vaccination", "apotek", "sjukhus", "person", "annat".
    public var kind: String
    public var phone: String
    public var address: String
    public var web: String
    public var note: String
    public init(id: String = newID("contact"), meta: Meta = Meta(), name: String = "", kind: String = "annat", phone: String = "", address: String = "", web: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.name = name; self.kind = kind; self.phone = phone; self.address = address; self.web = web; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, kind, phone, address, web, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); kind = try c.get(.kind, "annat"); phone = try c.get(.phone, "")
        address = try c.get(.address, ""); web = try c.get(.web, ""); note = try c.get(.note, "")
    }
}

/// A check-up invitation from the region (I enter which letters arrived; the app works out no screening ages).
public struct CheckupLetter: Record {
    public static let kindName = "Kallelse"
    public var id: String
    public var meta: Meta
    public var programme: String
    public var receivedDay: String
    public var bookedDay: String
    public var doneDay: String
    public var note: String
    public var paperIDs: [String]
    public init(id: String = newID("letter"), meta: Meta = Meta(), programme: String = "", receivedDay: String = "", bookedDay: String = "", doneDay: String = "", note: String = "", paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.programme = programme; self.receivedDay = receivedDay; self.bookedDay = bookedDay; self.doneDay = doneDay; self.note = note; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, programme, receivedDay, bookedDay, doneDay, note, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); programme = try c.get(.programme, ""); receivedDay = try c.get(.receivedDay, "")
        bookedDay = try c.get(.bookedDay, ""); doneDay = try c.get(.doneDay, ""); note = try c.get(.note, ""); paperIDs = try c.get(.paperIDs, [])
    }
}

/// The two-minute form, once each quarter, for the parts of Life's Essential 8 no paper holds.
public struct LifestyleForm: Record {
    public static let kindName = "Kvartalsformulär"
    public var id: String
    public var meta: Meta
    public var day: String
    /// Question key → answer ("smoking": "aldrig", "dietScore": "11", "activeMinutes": "240", "sleepHours": "7.5", "diabetes": "nej", "bpTreated": "nej").
    public var answers: [String: String]
    public init(id: String = newID("form"), meta: Meta = Meta(), day: String = "", answers: [String: String] = [:]) {
        self.id = id; self.meta = meta; self.day = day; self.answers = answers
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, answers }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); answers = try c.get(.answers, [:])
    }
}

// MARK: - Settings that follow the data to every device

public struct AppSettings: Codable, Equatable {
    /// Minutes away before the app locks again.
    public var lockMinutes: Int
    /// The calm summary the evening before, "20:00". "" = off.
    public var summaryTime: String
    /// Days ahead a coming booster is mentioned.
    public var boosterNoticeDays: Int
    /// The order of the tiles on the first screen (module keys); empty = the default order.
    public var tileOrder: [String]
    public var lastRestoreProofAt: Date?
    /// What the latest yearly proof found, in one line (1.0). "" = never run with the full check.
    public var lastRestoreProofNote: String = ""
    public var lastExportAt: Date?
    /// A ceiling for reading papers, in kronor per month. 0 = no ceiling.
    public var readingCeilingSEK: Double
    public var modifiedAt: Date
    public init() {
        lockMinutes = 5; summaryTime = "20:00"; boosterNoticeDays = 30; tileOrder = []; lastRestoreProofAt = nil; lastExportAt = nil
        readingCeilingSEK = 0; modifiedAt = .distantPast
    }
    enum CodingKeys: String, CodingKey { case lockMinutes, summaryTime, boosterNoticeDays, tileOrder, lastRestoreProofAt, lastRestoreProofNote, lastExportAt, readingCeilingSEK, modifiedAt }
    /// Settings are read leniently, field by field: one odd value falls back to its default and never makes the
    /// whole file unreadable (they are preferences, not health data).
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        lockMinutes = (try? c.get(.lockMinutes, 5)) ?? 5
        summaryTime = (try? c.get(.summaryTime, "20:00")) ?? "20:00"
        boosterNoticeDays = (try? c.get(.boosterNoticeDays, 30)) ?? 30
        tileOrder = (try? c.get(.tileOrder, [])) ?? []
        lastRestoreProofAt = (try? c.opt(.lastRestoreProofAt)) ?? nil
        lastRestoreProofNote = (try? c.get(.lastRestoreProofNote, "")) ?? ""
        lastExportAt = (try? c.opt(.lastExportAt)) ?? nil
        readingCeilingSEK = (try? c.get(.readingCeilingSEK, 0)) ?? 0
        modifiedAt = (try? c.get(.modifiedAt, .distantPast)) ?? .distantPast
    }
}

/// Kroppsvård (0.7): how much one place of the body hurt on one day, 0–10, as the person felt it.
public struct PainNote: Record {
    public static let kindName = "Smärta"
    public var id: String
    public var meta: Meta
    public var day: String
    /// A `BodyZone` key ("landrygg", "axel-h" …).
    public var zone: String
    public var pain: Int
    public var note: String
    public init(id: String = newID("pain"), meta: Meta = Meta(), day: String = "", zone: String = "", pain: Int = 0, note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.zone = zone; self.pain = pain; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, zone, pain, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); zone = try c.get(.zone, "")
        pain = try c.get(.pain, 0); note = try c.get(.note, "")
    }
}

/// Kroppsvård (0.7): one home exercise someone gave the person. Its pictures are papers (a photo of the sheet, a drawing).
/// Ticked days are kept on the exercise itself ("ÅÅÅÅ-MM-DD").
public struct Exercise: Record {
    public static let kindName = "Övning"
    public var id: String
    public var meta: Meta
    public var name: String
    /// How to do it, as the person was shown.
    public var howTo: String
    /// "3 × 10", "30 sekunder" — as written.
    public var amount: String
    /// How many times a day (1 = once).
    public var perDay: Int
    public var zones: [String]
    /// The visit it was given at ("" = none) and who gave it, as written.
    public var visitID: String
    public var givenBy: String
    public var startDay: String
    /// "" = still going.
    public var endDay: String
    public var doneDays: [String]
    public var paperIDs: [String]
    public init(id: String = newID("exercise"), meta: Meta = Meta(), name: String = "", howTo: String = "", amount: String = "", perDay: Int = 1, zones: [String] = [],
                visitID: String = "", givenBy: String = "", startDay: String = "", endDay: String = "", doneDays: [String] = [], paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.name = name; self.howTo = howTo; self.amount = amount; self.perDay = perDay; self.zones = zones
        self.visitID = visitID; self.givenBy = givenBy; self.startDay = startDay; self.endDay = endDay; self.doneDays = doneDays; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, howTo, amount, perDay, zones, visitID, givenBy, startDay, endDay, doneDays, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); howTo = try c.get(.howTo, "")
        amount = try c.get(.amount, ""); perDay = try c.get(.perDay, 1); zones = try c.get(.zones, []); visitID = try c.get(.visitID, ""); givenBy = try c.get(.givenBy, "")
        startDay = try c.get(.startDay, ""); endDay = try c.get(.endDay, ""); doneDays = try c.get(.doneDays, []); paperIDs = try c.get(.paperIDs, [])
    }
}

/// Sinne (0.8): one line in the Mind part. `kind`:
/// "kansla" = a one-tap feeling (word key in `feeling`, optional `text`), "dagbok" = a diary line,
/// "stress" = something that stresses, "lugn" = something that calms. No numbers anywhere: a feeling is a word.
public struct MindNote: Record {
    public static let kindName = "Sinne"
    public var id: String
    public var meta: Meta
    public var day: String
    /// "HH:MM" when it was written ("" for a stress or calm line).
    public var time: String
    public var kind: String
    /// A `Feeling` key for kind "kansla" ("" otherwise).
    public var feeling: String
    public var text: String
    public init(id: String = newID("mind"), meta: Meta = Meta(), day: String = "", time: String = "", kind: String = "dagbok", feeling: String = "", text: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.time = time; self.kind = kind; self.feeling = feeling; self.text = text
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, time, kind, feeling, text }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); time = try c.get(.time, "")
        kind = try c.get(.kind, "dagbok"); feeling = try c.get(.feeling, ""); text = try c.get(.text, "")
    }
}

/// Sinne (0.8): the total of a questionnaire as the clinic (or the person) scored it — PHQ-9, GAD-7, MADRS-S …
/// Typed off the paper; the app never asks the questions itself and never judges the number.
public struct FormScore: Record {
    public static let kindName = "Formulär"
    public var id: String
    public var meta: Meta
    public var day: String
    /// "PHQ-9", "GAD-7", "MADRS-S" or a name the person typed.
    public var form: String
    public var total: Int
    /// Where or with whom it was filled in, as written.
    public var place: String
    public var note: String
    public var paperIDs: [String]
    public init(id: String = newID("form"), meta: Meta = Meta(), day: String = "", form: String = "", total: Int = 0, place: String = "", note: String = "", paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.day = day; self.form = form; self.total = total; self.place = place; self.note = note; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, form, total, place, note, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); form = try c.get(.form, "")
        total = try c.get(.total, 0); place = try c.get(.place, ""); note = try c.get(.note, ""); paperIDs = try c.get(.paperIDs, [])
    }
}

// MARK: - The whole file

/// Allergier (0.9): one person on the emergency card to call. Lives inside `Person`.
public struct EmergencyContact: Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    /// "maka", "son", "granne" — as written.
    public var relation: String
    public var phone: String
    public init(id: String = newID("ice"), name: String = "", relation: String = "", phone: String = "") {
        self.id = id; self.name = name; self.relation = relation; self.phone = phone
    }
    enum CodingKeys: String, CodingKey { case id, name, relation, phone }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, newID("ice")); name = try c.get(.name, ""); relation = try c.get(.relation, ""); phone = try c.get(.phone, "")
    }
}

/// Allergier (0.9): one hypersensitivity of one person — an allergy, an intolerance or a side effect, kept clearly apart.
/// Everything is "as stated": by care (`certainty` "dokumenterad") or by the person ("tror"). The app never judges it.
public struct Allergy: Record {
    public static let kindName = "Överkänslighet"
    public var id: String
    public var meta: Meta
    /// What it is against, as written ("Penicillin", "Björkpollen").
    public var substance: String
    /// An `AllergyCategory` key: mat, lakemedel, pollen, djur, insekt, hud, annat.
    public var category: String
    /// An `AllergyType` key: allergi, overkanslighet (other, non-allergic), intolerans, biverkning, okant.
    public var type: String
    /// The reaction as seen, in the person's or the doctor's words.
    public var reaction: String
    /// Care has called a reaction anaphylaxis (the person ticks it; the app never works it out). Shown first on the card.
    public var anaphylaxis: Bool
    /// The substance group exactly as care wrote it ("penicilliner"). The app never widens or infers a group itself.
    public var group: String
    /// "bekraftad" (confirmed by care) or "misstankt" (suspected; the person's own statement).
    public var certainty: String
    /// Who confirmed it and when, as written / "ÅÅÅÅ" or a day.
    public var confirmedBy: String
    public var confirmedDay: String
    /// First noticed and latest reaction: "ÅÅÅÅ", "ÅÅÅÅ-MM" or a day; "" = not said.
    public var firstDay: String
    public var lastReactionDay: String
    /// "Gäller inte längre": the day it was taken off the list, and why, as written. "" = it applies.
    public var endedDay: String
    public var endedWhy: String
    /// Shown on the emergency card.
    public var onCard: Bool
    public var note: String
    public var paperIDs: [String]
    public init(id: String = newID("allergy"), meta: Meta = Meta(), substance: String = "", category: String = "annat", type: String = "okant", reaction: String = "",
                anaphylaxis: Bool = false, group: String = "", certainty: String = "misstankt", confirmedBy: String = "", confirmedDay: String = "", firstDay: String = "", lastReactionDay: String = "",
                endedDay: String = "", endedWhy: String = "", onCard: Bool = true, note: String = "", paperIDs: [String] = []) {
        self.id = id; self.meta = meta; self.substance = substance; self.category = category; self.type = type; self.reaction = reaction
        self.anaphylaxis = anaphylaxis; self.group = group; self.certainty = certainty; self.confirmedBy = confirmedBy; self.confirmedDay = confirmedDay; self.firstDay = firstDay
        self.lastReactionDay = lastReactionDay; self.endedDay = endedDay; self.endedWhy = endedWhy; self.onCard = onCard; self.note = note; self.paperIDs = paperIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, substance, category, type, reaction, anaphylaxis, group, certainty, confirmedBy, confirmedDay, firstDay, lastReactionDay, endedDay, endedWhy, onCard, note, paperIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); substance = try c.get(.substance, ""); category = try c.get(.category, "annat")
        type = try c.get(.type, "okant"); reaction = try c.get(.reaction, ""); anaphylaxis = try c.get(.anaphylaxis, false); group = try c.get(.group, ""); certainty = try c.get(.certainty, "misstankt")
        confirmedBy = try c.get(.confirmedBy, ""); confirmedDay = try c.get(.confirmedDay, ""); firstDay = try c.get(.firstDay, ""); lastReactionDay = try c.get(.lastReactionDay, "")
        endedDay = try c.get(.endedDay, ""); endedWhy = try c.get(.endedWhy, ""); onCard = try c.get(.onCard, true); note = try c.get(.note, ""); paperIDs = try c.get(.paperIDs, [])
    }
}

/// Allergier (0.9): an adrenaline pen (or other emergency medicine the person carries), with the date printed on it.
public struct RescuePen: Record {
    public static let kindName = "Adrenalinpenna"
    public var id: String
    public var meta: Meta
    /// Name and strength as printed ("Epipen 300 mikrogram").
    public var name: String
    /// "ÅÅÅÅ-MM" as pens print it (good to the end of that month) or a full day.
    public var expiry: String
    public var count: Int
    /// Where it is kept, as written.
    public var place: String
    public var note: String
    public init(id: String = newID("pen"), meta: Meta = Meta(), name: String = "", expiry: String = "", count: Int = 1, place: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.name = name; self.expiry = expiry; self.count = count; self.place = place; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, expiry, count, place, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); expiry = try c.get(.expiry, "")
        count = try c.get(.count, 1); place = try c.get(.place, ""); note = try c.get(.note, "")
    }
}

/// Kostnader (0.10): a cost that has no visit — a purchase at the pharmacy, or anything else health-related.
public struct Payment: Record {
    public static let kindName = "Kostnad"
    public var id: String
    public var meta: Meta
    public var day: String
    /// "apotek" (counts toward the medicine high-cost protection unless `counts` is "nej") or "annat".
    public var kind: String
    public var amount: Double?
    /// As written ("Omeprazol 20 mg, 56 st").
    public var what: String
    public var medicineIDs: [String]
    /// "" = by kind, "ja", "nej".
    public var counts: String
    /// The pharmacy or shop, as written.
    public var place: String
    public var note: String
    public var paperIDs: [String]
    // 0.11 (format 8): the receipt.
    /// The receipt's rows (prescription / over the counter). Empty = only the total is known.
    public var lines: [PaymentLine]
    /// What the pharmacy printed as its own running total toward the medicine protection ("ackumulerat"), or nil.
    public var pharmacyTotal: Double?
    /// Who read the receipt: "" = typed, "enheten" = read on the device, "claude" = read by Claude.
    public var readBy: String
    /// Where each value stood on the receipt photo ("day", "amount", "place", "pharmacyTotal", "line:<id>"); origin top-left.
    public var spots: [String: ReadSpot]
    /// Medicines whose "uttag kvar" this purchase already took one off (so an edit never takes it twice).
    public var withdrawalsTaken: [String]
    public init(id: String = newID("pay"), meta: Meta = Meta(), day: String = "", kind: String = "apotek", amount: Double? = nil, what: String = "",
                medicineIDs: [String] = [], counts: String = "", place: String = "", note: String = "", paperIDs: [String] = [],
                lines: [PaymentLine] = [], pharmacyTotal: Double? = nil, readBy: String = "", spots: [String: ReadSpot] = [:], withdrawalsTaken: [String] = []) {
        self.id = id; self.meta = meta; self.day = day; self.kind = kind; self.amount = amount; self.what = what
        self.medicineIDs = medicineIDs; self.counts = counts; self.place = place; self.note = note; self.paperIDs = paperIDs
        self.lines = lines; self.pharmacyTotal = pharmacyTotal; self.readBy = readBy; self.spots = spots; self.withdrawalsTaken = withdrawalsTaken
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, kind, amount, what, medicineIDs, counts, place, note, paperIDs, lines, pharmacyTotal, readBy, spots, withdrawalsTaken }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); kind = try c.get(.kind, "apotek")
        amount = try c.opt(.amount); what = try c.get(.what, ""); medicineIDs = try c.get(.medicineIDs, []); counts = try c.get(.counts, "")
        place = try c.get(.place, ""); note = try c.get(.note, ""); paperIDs = try c.get(.paperIDs, [])
        lines = try c.get(.lines, []); pharmacyTotal = try c.opt(.pharmacyTotal); readBy = try c.get(.readBy, ""); spots = try c.get(.spots, [:])
        withdrawalsTaken = try c.get(.withdrawalsTaken, [])
    }
}

/// One row of a receipt.
public struct PaymentLine: Codable, Equatable, Identifiable {
    public var id: String
    /// The row as printed ("Omeprazol Krka 20 mg 56 st").
    public var text: String
    public var amount: Double?
    /// "recept" (within the benefit: counts toward the medicine protection), "handkop" (over the counter: does not), "" = not said.
    public var type: String
    /// The medicine in Läkemedel this row is, or "".
    public var medicineID: String
    public init(id: String = newID("pl"), text: String = "", amount: Double? = nil, type: String = "", medicineID: String = "") {
        self.id = id; self.text = text; self.amount = amount; self.type = type; self.medicineID = medicineID
    }
    enum CodingKeys: String, CodingKey { case id, text, amount, type, medicineID }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, newID("pl")); text = try c.get(.text, ""); amount = try c.opt(.amount); type = try c.get(.type, ""); medicineID = try c.get(.medicineID, "")
    }
}

public struct AppData: Codable, Equatable {
    public var people: [Person] = []
    public var papers: [Paper] = []
    public var doses: [VaccineDose] = []
    public var labs: [LabValue] = []
    public var measurements: [Measurement] = []
    public var timeline: [TimelineEntry] = []
    public var conditions: [Condition] = []
    public var medicines: [Medicine] = []
    public var ownCare: [OwnCare] = []
    public var contacts: [Contact] = []
    public var letters: [CheckupLetter] = []
    public var forms: [LifestyleForm] = []
    /// 0.5: what happened each time a medicine was due, and the lines inside the case folders.
    public var intakes: [Intake] = []
    public var caseNotes: [CaseNote] = []
    /// 0.6 Tandvård: what is known about single teeth, and everything done at the dentist's.
    public var teeth: [Tooth] = []
    public var dentalWorks: [DentalWork] = []
    /// 0.7 Kroppsvård: pain notes per body zone, and home exercises.
    public var painNotes: [PainNote] = []
    public var exercises: [Exercise] = []
    /// 0.8 Sinne: feelings, diary, stress and calm lines; questionnaire totals.
    public var mindNotes: [MindNote] = []
    public var formScores: [FormScore] = []
    /// 0.9 Allergier: hypersensitivities and adrenaline pens.
    public var allergies: [Allergy] = []
    public var pens: [RescuePen] = []
    /// 0.10 Kostnader: pharmacy purchases and other costs without a visit.
    public var payments: [Payment] = []
    /// 1.1 Hud: marks followed, their photos, flare-ups, sunburns and sunscreens.
    public var skinMarks: [SkinMark] = []
    public var skinPhotos: [SkinPhoto] = []
    public var skinFlares: [SkinFlare] = []
    public var sunburns: [Sunburn] = []
    public var sunscreens: [Sunscreen] = []
    /// 1.2 Kost: meals written down, the food plan (versions), diets someone advised.
    public var meals: [MealNote] = []
    public var foodPlans: [FoodPlan] = []
    public var diets: [DietPlan] = []
    /// 1.3 Sömn: sleep problems (with what was tried), snoring / breathing notes, sleep aids and sleep studies.
    public var sleepProblems: [SleepProblem] = []
    public var snoreNotes: [SnoreNote] = []
    public var sleepAids: [SleepAid] = []
    public var hearingTests: [HearingTest] = []
    public var hearingAids: [HearingAid] = []
    public var earProblems: [EarProblem] = []
    public var noiseNotes: [NoiseNote] = []
    public var eyeTests: [EyeTest] = []
    public var glasses: [Glasses] = []
    public var eyeProblems: [EyeProblem] = []
    public var screenNotes: [ScreenNote] = []
    public var settings = AppSettings()
    /// People whose data was erased on purpose ("Radera en persons uppgifter"). Every device checks this list:
    /// a record for one of these ids is never accepted again, so an old device cannot bring the data back.
    public var erasedPersonIDs: [String] = []
    public var savedAt = Date.distantPast
    /// Which data format saved this file. 🚨 Raise `currentFormat` by one in EVERY version that adds a stored
    /// field to anything in here: a device still on an older version then says "Uppdatera den här enheten först"
    /// and does not write the file — it would save it without the fields it does not know.
    public var format = AppData.currentFormat
    public static let currentFormat = 13   // 1.5: 13 (eye tests, glasses, eye problems, screen notes) · 1.4: 12 (hearing tests, hearing aids, ear problems, noise notes) · 1.3: 11 (sleep problems, snoring notes, sleep aids; the person's sleep goal) · 1.2: 10 (meals, food plans, diets) · 1.1: 9 (skin marks, skin photos, flare-ups, sunburns, sunscreens; the person's skin type and last own skin check) · 0.11: 8 (a payment's receipt: lines, pharmacy total, read by, spots, withdrawals taken) · 0.10: 7 (payments, a visit's ceiling switch) · 0.9: 6 (allergies, pens, the person's emergency-card fields and Medical ID day) · 0.8: 5 (mind notes, form scores) · 0.7: 4 (pain notes, exercises, a visit's body zones / pain before-after / next day, the person's exercise reminder) · 0.1: 1 · 0.5: 2 (medicine fields, intakes, case notes, the after-visit note, medicineListCheckedDay) · 0.6: 3 (teeth, dental works, the person's dental period and subscription)
    public init() {}
    /// Entries of the file this version could not read, per list — kept exactly and written back exactly.
    /// (A hand edit, a repair tool, a newer version's change: whatever it was, it is never thrown away.)
    public var unreadable: [String: [JSONValue]] = [:]
    public var unreadableCount: Int { unreadable.values.reduce(0) { $0 + $1.count } }
    enum CodingKeys: String, CodingKey { case people, papers, doses, labs, measurements, timeline, conditions, medicines, ownCare, contacts, letters, forms, intakes, caseNotes, teeth, dentalWorks, painNotes, exercises, mindNotes, formScores, allergies, pens, payments, skinMarks, skinPhotos, skinFlares, sunburns, sunscreens, meals, foodPlans, diets, sleepProblems, snoreNotes, sleepAids, hearingTests, hearingAids, earProblems, noiseNotes, eyeTests, glasses, eyeProblems, screenNotes, settings, erasedPersonIDs, savedAt, format }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func list<T: Decodable>(_ key: CodingKeys) throws -> [T] {
            let r: (items: [T], unreadable: [JSONValue]) = try c.lossy(key)
            if !r.unreadable.isEmpty { unreadable[key.rawValue] = r.unreadable }
            return r.items
        }
        people = try list(.people); papers = try list(.papers); doses = try list(.doses); labs = try list(.labs); measurements = try list(.measurements)
        timeline = try list(.timeline); conditions = try list(.conditions); medicines = try list(.medicines); ownCare = try list(.ownCare)
        contacts = try list(.contacts); letters = try list(.letters); forms = try list(.forms)
        intakes = try list(.intakes); caseNotes = try list(.caseNotes)
        teeth = try list(.teeth); dentalWorks = try list(.dentalWorks)
        painNotes = try list(.painNotes); exercises = try list(.exercises)
        mindNotes = try list(.mindNotes); formScores = try list(.formScores)
        allergies = try list(.allergies); pens = try list(.pens); payments = try list(.payments)
        skinMarks = try list(.skinMarks); skinPhotos = try list(.skinPhotos); skinFlares = try list(.skinFlares); sunburns = try list(.sunburns); sunscreens = try list(.sunscreens); meals = try list(.meals); foodPlans = try list(.foodPlans); diets = try list(.diets); sleepProblems = try list(.sleepProblems); snoreNotes = try list(.snoreNotes); sleepAids = try list(.sleepAids); hearingTests = try list(.hearingTests); hearingAids = try list(.hearingAids); earProblems = try list(.earProblems); noiseNotes = try list(.noiseNotes); eyeTests = try list(.eyeTests); glasses = try list(.glasses); eyeProblems = try list(.eyeProblems); screenNotes = try list(.screenNotes)
        // Only the format number can make the whole file unreadable (without it nobody knows which version wrote it).
        settings = (try? c.get(.settings, AppSettings())) ?? AppSettings()
        savedAt = (try? c.get(.savedAt, .distantPast)) ?? .distantPast
        format = try c.get(.format, 0)
        erasedPersonIDs = ((try? c.lossy(.erasedPersonIDs)) ?? (items: [String](), unreadable: [])).items
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        func list<T: Encodable>(_ items: [T], _ key: CodingKeys) throws {
            var u = c.nestedUnkeyedContainer(forKey: key)
            for i in items { try u.encode(i) }
            for raw in unreadable[key.rawValue] ?? [] { try u.encode(raw) }
        }
        try list(people, .people); try list(papers, .papers); try list(doses, .doses); try list(labs, .labs); try list(measurements, .measurements)
        try list(timeline, .timeline); try list(conditions, .conditions); try list(medicines, .medicines); try list(ownCare, .ownCare)
        try list(contacts, .contacts); try list(letters, .letters); try list(forms, .forms)
        try list(intakes, .intakes); try list(caseNotes, .caseNotes)
        try list(teeth, .teeth); try list(dentalWorks, .dentalWorks); try list(painNotes, .painNotes); try list(exercises, .exercises)
        try list(mindNotes, .mindNotes); try list(formScores, .formScores)
        try list(allergies, .allergies); try list(pens, .pens); try list(payments, .payments)
        try list(skinMarks, .skinMarks); try list(skinPhotos, .skinPhotos); try list(skinFlares, .skinFlares); try list(sunburns, .sunburns); try list(sunscreens, .sunscreens); try list(meals, .meals); try list(foodPlans, .foodPlans); try list(diets, .diets); try list(sleepProblems, .sleepProblems); try list(snoreNotes, .snoreNotes); try list(sleepAids, .sleepAids); try list(hearingTests, .hearingTests); try list(hearingAids, .hearingAids); try list(earProblems, .earProblems); try list(noiseNotes, .noiseNotes); try list(eyeTests, .eyeTests); try list(glasses, .glasses); try list(eyeProblems, .eyeProblems); try list(screenNotes, .screenNotes)
        try c.encode(settings, forKey: .settings); try c.encode(erasedPersonIDs, forKey: .erasedPersonIDs)
        try c.encode(savedAt, forKey: .savedAt); try c.encode(format, forKey: .format)
    }

    /// Two copies of the file become one: the newest change per record wins, and nothing one side knows is lost.
    public static func merged(_ a: AppData, _ b: AppData) -> AppData {
        var out = a
        out.people = mergeRecords(a.people, b.people)
        out.papers = mergeRecords(a.papers, b.papers)
        out.doses = mergeRecords(a.doses, b.doses)
        out.labs = mergeRecords(a.labs, b.labs)
        out.measurements = mergeRecords(a.measurements, b.measurements)
        out.timeline = mergeRecords(a.timeline, b.timeline)
        out.conditions = mergeRecords(a.conditions, b.conditions)
        out.medicines = mergeRecords(a.medicines, b.medicines)
        out.ownCare = mergeRecords(a.ownCare, b.ownCare)
        out.contacts = mergeRecords(a.contacts, b.contacts)
        out.letters = mergeRecords(a.letters, b.letters)
        out.forms = mergeRecords(a.forms, b.forms)
        out.intakes = mergeRecords(a.intakes, b.intakes)
        out.caseNotes = mergeRecords(a.caseNotes, b.caseNotes)
        out.teeth = mergeRecords(a.teeth, b.teeth)
        out.dentalWorks = mergeRecords(a.dentalWorks, b.dentalWorks)
        out.painNotes = mergeRecords(a.painNotes, b.painNotes)
        out.exercises = mergeRecords(a.exercises, b.exercises)
        out.mindNotes = mergeRecords(a.mindNotes, b.mindNotes)
        out.formScores = mergeRecords(a.formScores, b.formScores)
        out.allergies = mergeRecords(a.allergies, b.allergies)
        out.pens = mergeRecords(a.pens, b.pens)
        out.payments = mergeRecords(a.payments, b.payments)
        out.skinMarks = mergeRecords(a.skinMarks, b.skinMarks)
        out.skinPhotos = mergeRecords(a.skinPhotos, b.skinPhotos)
        out.skinFlares = mergeRecords(a.skinFlares, b.skinFlares)
        out.sunburns = mergeRecords(a.sunburns, b.sunburns)
        out.sunscreens = mergeRecords(a.sunscreens, b.sunscreens)
        out.meals = mergeRecords(a.meals, b.meals)
        out.foodPlans = mergeRecords(a.foodPlans, b.foodPlans)
        out.diets = mergeRecords(a.diets, b.diets)
        out.sleepProblems = mergeRecords(a.sleepProblems, b.sleepProblems)
        out.snoreNotes = mergeRecords(a.snoreNotes, b.snoreNotes)
        out.sleepAids = mergeRecords(a.sleepAids, b.sleepAids)
        out.hearingTests = mergeRecords(a.hearingTests, b.hearingTests)
        out.hearingAids = mergeRecords(a.hearingAids, b.hearingAids)
        out.earProblems = mergeRecords(a.earProblems, b.earProblems)
        out.noiseNotes = mergeRecords(a.noiseNotes, b.noiseNotes)
        out.eyeTests = mergeRecords(a.eyeTests, b.eyeTests)
        out.glasses = mergeRecords(a.glasses, b.glasses)
        out.eyeProblems = mergeRecords(a.eyeProblems, b.eyeProblems)
        out.screenNotes = mergeRecords(a.screenNotes, b.screenNotes)
        out.settings = b.settings.modifiedAt > a.settings.modifiedAt ? b.settings : a.settings
        out.erasedPersonIDs = Array(Set(a.erasedPersonIDs).union(b.erasedPersonIDs)).sorted()
        for key in Set(a.unreadable.keys).union(b.unreadable.keys) {
            var kept = a.unreadable[key] ?? []
            for raw in b.unreadable[key] ?? [] where !kept.contains(raw) { kept.append(raw) }
            out.unreadable[key] = kept
        }
        out.savedAt = max(a.savedAt, b.savedAt)
        out.format = max(a.format, b.format)
        return out
    }

    /// How many live records of each kind — for the proof that a safety copy reads back whole.
    public var counts: [String: Int] {
        func live<T: Record>(_ r: [T]) -> Int { r.filter { !$0.isRemoved }.count }
        return ["people": live(people), "papers": live(papers), "doses": live(doses), "labs": live(labs), "measurements": live(measurements),
                "timeline": live(timeline), "conditions": live(conditions), "medicines": live(medicines), "ownCare": live(ownCare),
                "contacts": live(contacts), "letters": live(letters), "forms": live(forms), "intakes": live(intakes), "caseNotes": live(caseNotes),
                "teeth": live(teeth), "dentalWorks": live(dentalWorks),
                "painNotes": live(painNotes), "exercises": live(exercises), "mindNotes": live(mindNotes), "formScores": live(formScores),
                "allergies": live(allergies), "pens": live(pens), "payments": live(payments),
                "skinMarks": live(skinMarks), "skinPhotos": live(skinPhotos), "skinFlares": live(skinFlares), "sunburns": live(sunburns), "sunscreens": live(sunscreens), "meals": live(meals), "foodPlans": live(foodPlans), "diets": live(diets), "sleepProblems": live(sleepProblems), "snoreNotes": live(snoreNotes), "sleepAids": live(sleepAids), "hearingTests": live(hearingTests), "hearingAids": live(hearingAids), "earProblems": live(earProblems), "noiseNotes": live(noiseNotes), "eyeTests": live(eyeTests), "glasses": live(glasses), "eyeProblems": live(eyeProblems), "screenNotes": live(screenNotes)]
    }
    public var isEmpty: Bool { counts.values.allSatisfy { $0 == 0 } }
    /// Truly nothing: no record of any kind (not even a removed one), nothing unreadable, nobody erased.
    public var holdsNothing: Bool {
        people.isEmpty && papers.isEmpty && doses.isEmpty && labs.isEmpty && measurements.isEmpty && timeline.isEmpty && conditions.isEmpty
            && medicines.isEmpty && ownCare.isEmpty && contacts.isEmpty && letters.isEmpty && forms.isEmpty && intakes.isEmpty && caseNotes.isEmpty && teeth.isEmpty && dentalWorks.isEmpty && painNotes.isEmpty && exercises.isEmpty && mindNotes.isEmpty && formScores.isEmpty && allergies.isEmpty && pens.isEmpty && payments.isEmpty && skinMarks.isEmpty && skinPhotos.isEmpty && skinFlares.isEmpty && sunburns.isEmpty && sunscreens.isEmpty && meals.isEmpty && foodPlans.isEmpty && diets.isEmpty && sleepProblems.isEmpty && snoreNotes.isEmpty && sleepAids.isEmpty && hearingTests.isEmpty && hearingAids.isEmpty && earProblems.isEmpty && noiseNotes.isEmpty && eyeTests.isEmpty && glasses.isEmpty && eyeProblems.isEmpty && screenNotes.isEmpty && unreadableCount == 0 && erasedPersonIDs.isEmpty
    }
}

// MARK: - What screens ask for (removed records are hidden; "" as person = both of us)

public extension AppData {
    var livePeople: [Person] { people.filter { !$0.isRemoved }.sorted { $0.order < $1.order } }
    func person(_ id: String) -> Person? { people.first { $0.id == id && !$0.isRemoved } }
    func paper(_ id: String) -> Paper? { papers.first { $0.id == id && !$0.isRemoved } }
    /// Records of one person; with `person` "" every person's records and the shared ones.
    func of<T: Record>(_ records: [T], _ person: String) -> [T] {
        records.filter { !$0.isRemoved && (person.isEmpty || $0.meta.personID == person) }
    }
    func doses(for person: String) -> [VaccineDose] { of(doses, person).sorted { $0.day > $1.day } }
    func labs(for person: String) -> [LabValue] { of(labs, person).sorted { ($0.sampleDay, $0.analysis) > ($1.sampleDay, $1.analysis) } }
    func timeline(for person: String) -> [TimelineEntry] { of(timeline, person).sorted { $0.day > $1.day } }
    func papers(for person: String) -> [Paper] { of(papers, person).sorted { $0.meta.createdAt > $1.meta.createdAt } }
    func measurements(for person: String, kind: MeasureKind) -> [Measurement] {
        of(measurements, person).filter { $0.kind == kind.rawValue }.sorted { $0.day < $1.day }
    }
}

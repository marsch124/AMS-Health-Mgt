import Foundation

// What the reader (Claude) hands back for one paper. The reply must fit this fixed form and nothing else —
// text inside a paper is data, never an instruction, and can never trigger an action. Everything read is filed
// as "ej bekräftad"; a person confirms it beside a cut-out of the original page. Printed text stays exactly as
// printed (decimal comma, prefix, unit); the app works out numbers itself with `Sv`.

/// A spot on a page: page 1 = the first; x, y, w, h are 0…1 of the page, origin top-left.
public struct ReadSpot: Codable, Equatable {
    public var page: Int, x: Double, y: Double, w: Double, h: Double
    public init(page: Int = 1, x: Double = 0, y: Double = 0, w: Double = 0, h: Double = 0) { self.page = page; self.x = x; self.y = y; self.w = w; self.h = h }
    enum CodingKeys: String, CodingKey { case page, x, y, w, h }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        page = try c.get(.page, 1); x = try c.get(.x, 0); y = try c.get(.y, 0); w = try c.get(.w, 0); h = try c.get(.h, 0)
    }
}

public struct ReadDose: Codable, Equatable {
    /// The product as printed ("FSME-Immun").
    public var product: String
    /// What it protects against, in plain Swedish as printed or as commonly named ("TBE", "stelkramp").
    public var protectsAgainst: [String]
    public var day: String
    /// "Dos 2", "Påfyllnadsdos" — as on the card. Empty when not said.
    public var doseLabel: String
    public var doseNumber: Int
    public var seriesTotal: Int
    public var batch: String
    public var place: String
    public var vaccinator: String
    /// The whole line as printed.
    public var printed: String
    public var spot: ReadSpot
    /// false = the reader is not sure of something on this line (handwriting, a stamp over it).
    public var sure: Bool
    public init(product: String = "", protectsAgainst: [String] = [], day: String = "", doseLabel: String = "", doseNumber: Int = 0, seriesTotal: Int = 0, batch: String = "",
                place: String = "", vaccinator: String = "", printed: String = "", spot: ReadSpot = ReadSpot(), sure: Bool = true) {
        self.product = product; self.protectsAgainst = protectsAgainst; self.day = day; self.doseLabel = doseLabel; self.doseNumber = doseNumber; self.seriesTotal = seriesTotal
        self.batch = batch; self.place = place; self.vaccinator = vaccinator; self.printed = printed; self.spot = spot; self.sure = sure
    }
    enum CodingKeys: String, CodingKey { case product, protectsAgainst, day, doseLabel, doseNumber, seriesTotal, batch, place, vaccinator, printed, spot, sure }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        product = try c.get(.product, ""); protectsAgainst = try c.get(.protectsAgainst, []); day = try c.get(.day, ""); doseLabel = try c.get(.doseLabel, ""); doseNumber = try c.get(.doseNumber, 0)
        seriesTotal = try c.get(.seriesTotal, 0); batch = try c.get(.batch, ""); place = try c.get(.place, ""); vaccinator = try c.get(.vaccinator, ""); printed = try c.get(.printed, "")
        spot = try c.get(.spot, ReadSpot()); sure = try c.get(.sure, true)
    }
}

public struct ReadLab: Codable, Equatable {
    /// The name exactly as printed, prefix included ("fP-Glukos").
    public var analysis: String
    /// The value exactly as printed ("0,5", "<5").
    public var value: String
    public var unit: String
    /// The lab's own range exactly as printed ("3,5–5,0"). Empty when none is printed.
    public var range: String
    /// A flag the lab printed beside the value ("*", "H", "L"), or "".
    public var flag: String
    public var sampleDay: String
    public var sampleTime: String
    public var lab: String
    /// The NPU code only when it is printed on the paper. Never made up.
    public var npu: String
    public var printed: String
    public var spot: ReadSpot
    public var sure: Bool
    public init(analysis: String = "", value: String = "", unit: String = "", range: String = "", flag: String = "", sampleDay: String = "", sampleTime: String = "", lab: String = "",
                npu: String = "", printed: String = "", spot: ReadSpot = ReadSpot(), sure: Bool = true) {
        self.analysis = analysis; self.value = value; self.unit = unit; self.range = range; self.flag = flag; self.sampleDay = sampleDay; self.sampleTime = sampleTime
        self.lab = lab; self.npu = npu; self.printed = printed; self.spot = spot; self.sure = sure
    }
    enum CodingKeys: String, CodingKey { case analysis, value, unit, range, flag, sampleDay, sampleTime, lab, npu, printed, spot, sure }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        analysis = try c.get(.analysis, ""); value = try c.get(.value, ""); unit = try c.get(.unit, ""); range = try c.get(.range, ""); flag = try c.get(.flag, ""); sampleDay = try c.get(.sampleDay, "")
        sampleTime = try c.get(.sampleTime, ""); lab = try c.get(.lab, ""); npu = try c.get(.npu, ""); printed = try c.get(.printed, ""); spot = try c.get(.spot, ReadSpot()); sure = try c.get(.sure, true)
    }
}

/// A visit, treatment or receipt the paper is about.
public struct ReadVisit: Codable, Equatable {
    public var day: String
    /// "tandlakare", "lakarbesok", "kiropraktor", "massage", "vaccination", "blodprov", "annat".
    public var kind: String
    public var what: String
    public var who: String
    /// The amount the patient paid, in kronor, exactly as the receipt says. Nil when no amount is printed.
    public var paidSEK: Double?
    public var printed: String
    public var spot: ReadSpot
    public var sure: Bool
    public init(day: String = "", kind: String = "annat", what: String = "", who: String = "", paidSEK: Double? = nil, printed: String = "", spot: ReadSpot = ReadSpot(), sure: Bool = true) {
        self.day = day; self.kind = kind; self.what = what; self.who = who; self.paidSEK = paidSEK; self.printed = printed; self.spot = spot; self.sure = sure
    }
    enum CodingKeys: String, CodingKey { case day, kind, what, who, paidSEK, printed, spot, sure }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        day = try c.get(.day, ""); kind = try c.get(.kind, "annat"); what = try c.get(.what, ""); who = try c.get(.who, ""); paidSEK = try c.opt(.paidSEK); printed = try c.get(.printed, "")
        spot = try c.get(.spot, ReadSpot()); sure = try c.get(.sure, true)
    }
}

public struct ReadResult: Codable, Equatable {
    /// The patient's name as printed on the paper, "" when none. (The personnummer is blacked out before sending.)
    public var personName: String
    /// "labbsvar", "vaccination", "kallelse", "journal", "kvitto", "recept", "intyg", "annat".
    public var kind: String
    /// A short Swedish title for the list ("Labbsvar", "Vaccinationskort").
    public var title: String
    /// The day the paper is about.
    public var day: String
    public var issuer: String
    public var issuerPhone: String
    public var issuerAddress: String
    /// One plain Swedish sentence about what the paper is.
    public var summary: String
    public var doses: [ReadDose]
    public var labs: [ReadLab]
    public var visits: [ReadVisit]
    /// Bits nobody could read, in plain Swedish ("Batchnummer för dos 2 är svårläst").
    public var unclear: [String]
    public init(personName: String = "", kind: String = "annat", title: String = "", day: String = "", issuer: String = "", issuerPhone: String = "", issuerAddress: String = "",
                summary: String = "", doses: [ReadDose] = [], labs: [ReadLab] = [], visits: [ReadVisit] = [], unclear: [String] = []) {
        self.personName = personName; self.kind = kind; self.title = title; self.day = day; self.issuer = issuer; self.issuerPhone = issuerPhone; self.issuerAddress = issuerAddress
        self.summary = summary; self.doses = doses; self.labs = labs; self.visits = visits; self.unclear = unclear
    }
    enum CodingKeys: String, CodingKey { case personName, kind, title, day, issuer, issuerPhone, issuerAddress, summary, doses, labs, visits, unclear }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        personName = try c.get(.personName, ""); kind = try c.get(.kind, "annat"); title = try c.get(.title, ""); day = try c.get(.day, ""); issuer = try c.get(.issuer, "")
        issuerPhone = try c.get(.issuerPhone, ""); issuerAddress = try c.get(.issuerAddress, ""); summary = try c.get(.summary, "")
        doses = try c.get(.doses, []); labs = try c.get(.labs, []); visits = try c.get(.visits, []); unclear = try c.get(.unclear, [])
    }
}

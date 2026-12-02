import Foundation

// Ögon (1.5): eye tests and prescriptions from the optician / eye doctor, glasses and lenses with their care, eye problems,
// screen days with rests, and a rough sight check on the screen (marked "not a test").
// The owner's answers, 2 Dec 2026: all four contents, a simple sight check, doctor page, both of them.
// Tone: plain and calm — figures only, no score, no red, no "you should". Stored: the four lists below (data format 13).

// MARK: - Records (data format 13)

/// One eye visit: prescription per eye (glasses strength), sight (visus), eye pressure, next check. Source "klinik" (optician / eye doctor, typed or read off the paper) or "egen" (the app's sight check).
public struct EyeTest: Record {
    public static let kindName = "Synprov"
    /// "Not measured" for dioptre fields; visus and pressure use -1.
    public static let missing = -999.0
    public var id: String
    public var meta: Meta
    public var day: String
    /// "klinik" or "egen" (the app's rough sight check).
    public var source: String
    public var place: String
    /// Sphere / cylinder in dioptres (e.g. -1.75), axis in degrees 0–180 (-1 = none), per eye. `missing` = not measured.
    public var sphereLeft: Double, sphereRight: Double, cylLeft: Double, cylRight: Double
    public var axisLeft: Int, axisRight: Int
    /// Reading addition in dioptres (e.g. 1.5), `missing` = none.
    public var addition: Double
    /// Sight in decimal (1.0 = normal; 0.5, 1.25 …) per eye, -1 = not measured. With or without correction: see `corrected`.
    public var visusLeft: Double, visusRight: Double
    /// True when the sight was measured with glasses/lenses on.
    public var corrected: Bool
    /// Eye pressure in mmHg per eye, -1 = not measured.
    public var pressureLeft: Int, pressureRight: Int
    /// The day the optician said the next check should be, or "".
    public var nextCheckDay: String
    public var paperID: String
    public var note: String
    public init(id: String = newID("eyetest"), meta: Meta = Meta(), day: String = "", source: String = "klinik", place: String = "",
                sphereLeft: Double = EyeTest.missing, sphereRight: Double = EyeTest.missing, cylLeft: Double = EyeTest.missing, cylRight: Double = EyeTest.missing,
                axisLeft: Int = -1, axisRight: Int = -1, addition: Double = EyeTest.missing, visusLeft: Double = -1, visusRight: Double = -1, corrected: Bool = false,
                pressureLeft: Int = -1, pressureRight: Int = -1, nextCheckDay: String = "", paperID: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.source = source; self.place = place
        self.sphereLeft = sphereLeft; self.sphereRight = sphereRight; self.cylLeft = cylLeft; self.cylRight = cylRight
        self.axisLeft = axisLeft; self.axisRight = axisRight; self.addition = addition; self.visusLeft = visusLeft; self.visusRight = visusRight
        self.corrected = corrected; self.pressureLeft = pressureLeft; self.pressureRight = pressureRight
        self.nextCheckDay = nextCheckDay; self.paperID = paperID; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, source, place, sphereLeft, sphereRight, cylLeft, cylRight, axisLeft, axisRight, addition, visusLeft, visusRight, corrected, pressureLeft, pressureRight, nextCheckDay, paperID, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); source = try c.get(.source, "klinik"); place = try c.get(.place, "")
        sphereLeft = try c.get(.sphereLeft, EyeTest.missing); sphereRight = try c.get(.sphereRight, EyeTest.missing)
        cylLeft = try c.get(.cylLeft, EyeTest.missing); cylRight = try c.get(.cylRight, EyeTest.missing)
        axisLeft = try c.get(.axisLeft, -1); axisRight = try c.get(.axisRight, -1); addition = try c.get(.addition, EyeTest.missing)
        visusLeft = try c.get(.visusLeft, -1); visusRight = try c.get(.visusRight, -1); corrected = try c.get(.corrected, false)
        pressureLeft = try c.get(.pressureLeft, -1); pressureRight = try c.get(.pressureRight, -1)
        nextCheckDay = try c.get(.nextCheckDay, ""); paperID = try c.get(.paperID, ""); note = try c.get(.note, "")
    }
    public var isOwn: Bool { source == "egen" }
}

/// A care line on a pair of glasses or lenses.
public struct GlassesCare: Codable, Equatable {
    public var day: String
    /// A `GlassesCareKind` key.
    public var kind: String
    public var note: String
    public init(day: String = "", kind: String = "annat", note: String = "") { self.day = day; self.kind = kind; self.note = note }
    enum CodingKeys: String, CodingKey { case day, kind, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        day = try c.get(.day, ""); kind = try c.get(.kind, "annat"); note = try c.get(.note, "")
    }
}

/// A pair of glasses or a kind of contact lenses.
public struct Glasses: Record {
    public static let kindName = "Glasögon"
    public var id: String
    public var meta: Meta
    public var name: String
    /// A `GlassesKind` key.
    public var kind: String
    public var lensType: String
    public var boughtDay: String
    public var shop: String
    /// The day the pair went out of use, or "" = in use.
    public var toDay: String
    /// A day to look at the pair again (new lenses, new prescription), or "".
    public var replaceBy: String
    public var care: [GlassesCare]
    public var note: String
    public init(id: String = newID("glasses"), meta: Meta = Meta(), name: String = "", kind: String = "avstand", lensType: String = "", boughtDay: String = "", shop: String = "",
                toDay: String = "", replaceBy: String = "", care: [GlassesCare] = [], note: String = "") {
        self.id = id; self.meta = meta; self.name = name; self.kind = kind; self.lensType = lensType; self.boughtDay = boughtDay; self.shop = shop
        self.toDay = toDay; self.replaceBy = replaceBy; self.care = care; self.note = note
    }
    public var isOn: Bool { toDay.isEmpty }
    enum CodingKeys: String, CodingKey { case id, meta, name, kind, lensType, boughtDay, shop, toDay, replaceBy, care, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); name = try c.get(.name, ""); kind = try c.get(.kind, "avstand")
        lensType = try c.get(.lensType, ""); boughtDay = try c.get(.boughtDay, ""); shop = try c.get(.shop, ""); toDay = try c.get(.toDay, "")
        replaceBy = try c.get(.replaceBy, ""); care = try c.get(.care, []); note = try c.get(.note, "")
    }
}

/// A dated note about an eye problem, with what was tried.
public struct EyeProblem: Record {
    public static let kindName = "Ögonbesvär"
    public var id: String
    public var meta: Meta
    public var day: String
    /// An `EyeProblemKind` key.
    public var kind: String
    /// "vanster", "hoger", "bada".
    public var side: String
    /// 0–10, or -1 = not said.
    public var strength: Int
    public var tried: String
    /// "", "ja", "lite", "nej".
    public var helped: String
    public var note: String
    public init(id: String = newID("eyeprob"), meta: Meta = Meta(), day: String = "", kind: String = "torra", side: String = "bada", strength: Int = -1,
                tried: String = "", helped: String = "", note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.kind = kind; self.side = side; self.strength = strength
        self.tried = tried; self.helped = helped; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, kind, side, strength, tried, helped, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); kind = try c.get(.kind, "annat")
        side = try c.get(.side, "bada"); strength = try c.get(.strength, -1); tried = try c.get(.tried, ""); helped = try c.get(.helped, ""); note = try c.get(.note, "")
    }
}

/// A screen day: hours, whether rests were taken, how tired the eyes felt.
public struct ScreenNote: Record {
    public static let kindName = "Skärmdag"
    public var id: String
    public var meta: Meta
    public var day: String
    /// Hours in front of screens, 0 = not said.
    public var hours: Double
    /// "", "ja" (rests taken, e.g. 20-20-20), "nej".
    public var rests: String
    /// Tired eyes 0–10, or -1 = not said.
    public var tired: Int
    public var note: String
    public init(id: String = newID("screen"), meta: Meta = Meta(), day: String = "", hours: Double = 0, rests: String = "", tired: Int = -1, note: String = "") {
        self.id = id; self.meta = meta; self.day = day; self.hours = hours; self.rests = rests; self.tired = tired; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, day, hours, rests, tired, note }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); meta = try c.get(.meta, Meta.unknown); day = try c.get(.day, ""); hours = try c.get(.hours, 0)
        rests = try c.get(.rests, ""); tired = try c.get(.tired, -1); note = try c.get(.note, "")
    }
}

// MARK: - Words

public struct GlassesKind: Equatable { public let key: String, word: String
    public static let all = [GlassesKind(key: "avstand", word: "Avståndsglasögon"), GlassesKind(key: "las", word: "Läsglasögon"), GlassesKind(key: "progressiva", word: "Progressiva"),
        GlassesKind(key: "skarm", word: "Skärmglasögon"), GlassesKind(key: "sol", word: "Solglasögon med styrka"), GlassesKind(key: "linser", word: "Kontaktlinser"), GlassesKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" } }
public struct GlassesCareKind: Equatable { public let key: String, word: String
    public static let all = [GlassesCareKind(key: "linsbyte", word: "Nya linser"), GlassesCareKind(key: "loesning", word: "Ny linsvätska"), GlassesCareKind(key: "reparation", word: "Reparation"),
        GlassesCareKind(key: "justering", word: "Justering hos optiker"), GlassesCareKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" } }
public struct EyeProblemKind: Equatable { public let key: String, word: String
    public static let all = [EyeProblemKind(key: "torra", word: "Torra ögon"), EyeProblemKind(key: "trotta", word: "Trötta ögon"), EyeProblemKind(key: "flugor", word: "Svarta prickar (flugor)"),
        EyeProblemKind(key: "blixtar", word: "Ljusblixtar"), EyeProblemKind(key: "infektion", word: "Ögoninflammation"), EyeProblemKind(key: "roda", word: "Röda eller kliande ögon"),
        EyeProblemKind(key: "dimsyn", word: "Dimsyn eller dubbelseende"), EyeProblemKind(key: "annat", word: "Annat")]
    public static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? "Annat" } }

// MARK: - Rules

public enum EyeRules {
    public static func sideWord(_ key: String) -> String { key == "vanster" ? "Vänster öga" : key == "hoger" ? "Höger öga" : "Båda ögonen" }
    /// "-1,75" / "+0,50" / "0,00" with a Swedish comma; nil when not measured.
    public static func dioptre(_ v: Double) -> String? {
        guard v != EyeTest.missing else { return nil }
        let s = Sv.text(abs(v), decimals: 2)
        return v > 0 ? "+" + s : (v < 0 ? "−" + s : s)
    }
    /// "−1,75 (cyl −0,50 × 90°)" for one eye, or "ej mätt".
    public static func prescription(sphere: Double, cyl: Double, axis: Int) -> String {
        guard let s = dioptre(sphere) else { return "ej mätt" }
        var out = s
        if let c = dioptre(cyl), cyl != 0 { out += " (cyl \(c)" + (axis >= 0 ? " × \(axis)°" : "") + ")" }
        return out
    }
    public static func prescriptionLine(_ t: EyeTest) -> String {
        var parts = ["Vänster: " + prescription(sphere: t.sphereLeft, cyl: t.cylLeft, axis: t.axisLeft), "Höger: " + prescription(sphere: t.sphereRight, cyl: t.cylRight, axis: t.axisRight)]
        if let a = dioptre(t.addition) { parts.append("Läsdel: \(a)") }
        return parts.joined(separator: " · ")
    }
    public static func visusLine(_ t: EyeTest) -> String {
        var p: [String] = []
        if t.visusLeft >= 0 { p.append("vänster \(Sv.text(t.visusLeft, decimals: 2))") }
        if t.visusRight >= 0 { p.append("höger \(Sv.text(t.visusRight, decimals: 2))") }
        return p.isEmpty ? "" : "Synskärpa" + (t.corrected ? " med glasögon" : " utan glasögon") + ": " + p.joined(separator: ", ")
    }
    public static func pressureLine(_ t: EyeTest) -> String {
        var p: [String] = []
        if t.pressureLeft >= 0 { p.append("vänster \(t.pressureLeft) mmHg") }
        if t.pressureRight >= 0 { p.append("höger \(t.pressureRight) mmHg") }
        return p.isEmpty ? "" : "Ögontryck: " + p.joined(separator: ", ")
    }
    public static func tests(_ d: AppData, person: String, own: Bool? = nil) -> [EyeTest] {
        d.eyeTests.filter { !$0.isRemoved && $0.meta.personID == person && (own == nil || $0.isOwn == own!) }.sorted { $0.day > $1.day }
    }
    public static func glasses(_ d: AppData, person: String, on: Bool? = nil) -> [Glasses] {
        d.glasses.filter { !$0.isRemoved && $0.meta.personID == person && (on == nil || $0.isOn == on!) }.sorted { $0.boughtDay > $1.boughtDay }
    }
    public static func problems(_ d: AppData, person: String) -> [EyeProblem] {
        d.eyeProblems.filter { !$0.isRemoved && $0.meta.personID == person }.sorted { $0.day > $1.day }
    }
    public static func screens(_ d: AppData, person: String) -> [ScreenNote] {
        d.screenNotes.filter { !$0.isRemoved && $0.meta.personID == person }.sorted { $0.day > $1.day }
    }

    /// Change in glasses strength (sphere) between two clinic tests, per eye: "Vänster öga: −0,25 starkare än 2024-05-10 (−1,50 → −1,75)". Only when both have a sphere.
    public static func change(newer: EyeTest, older: EyeTest) -> [String] {
        func one(_ name: String, _ n: Double, _ o: Double) -> String? {
            guard let a = dioptre(n), let b = dioptre(o) else { return nil }
            let diff = n - o
            let how = abs(diff) < 0.005 ? "lika som" : "\(Sv.text(abs(diff), decimals: 2)) dioptrier \(diff < 0 ? "mer minus" : "mer plus") än"
            return "\(name): \(how) \(older.day) (\(b) → \(a))"
        }
        return [one("Vänster öga", newer.sphereLeft, older.sphereLeft), one("Höger öga", newer.sphereRight, older.sphereRight)].compactMap { $0 }
    }
    public static func sinceFirst(_ d: AppData, person: String) -> [String] {
        let c = tests(d, person: person, own: false)
        guard c.count >= 2, let first = c.last else { return [] }
        return change(newer: c[0], older: first)
    }
    /// A quiet note about the next check: "Nästa synprov om 41 dagar (2027-01-12)", "Nästa synprov var tänkt 2026-10-01", or nil when the latest clinic test names no day or it is further than 90 days away.
    public static func nextCheckNote(_ d: AppData, person: String, today: String) -> String? {
        guard let t = tests(d, person: person, own: false).first, !t.nextCheckDay.isEmpty, let n = Day.days(from: today, to: t.nextCheckDay) else { return nil }
        if n < 0 { return "Nästa synprov var tänkt \(t.nextCheckDay)" }
        if n == 0 { return "Nästa synprov är i dag" }
        return n <= 90 ? "Nästa synprov om \(n) dagar (\(t.nextCheckDay))" : nil
    }

    public static func glassesLine(_ g: Glasses) -> String {
        var p = [g.name.isEmpty ? GlassesKind.word(g.kind) : g.name, GlassesKind.word(g.kind)]
        if p[0] == p[1] { p.removeLast() }
        if !g.lensType.isEmpty { p.append(g.lensType) }
        if !g.boughtDay.isEmpty { p.append("köpta \(g.boughtDay)" + (g.shop.isEmpty ? "" : " hos \(g.shop)")) }
        if !g.toDay.isEmpty { p.append("ur bruk \(g.toDay)") }
        return p.joined(separator: " · ")
    }
    public static func careLine(_ c: GlassesCare) -> String { [c.day, GlassesCareKind.word(c.kind), c.note].filter { !$0.isEmpty }.joined(separator: " · ") }
    /// A note, never an alarm: "Titta på paret igen om 20 dagar", "… var tänkt 2026-10-01", or nil.
    public static func replaceNote(_ g: Glasses, today: String) -> String? {
        guard g.isOn, !g.replaceBy.isEmpty, let n = Day.days(from: today, to: g.replaceBy) else { return nil }
        if n < 0 { return "Skulle ses över \(g.replaceBy)" }
        if n == 0 { return "Ses över i dag" }
        return n <= 90 ? "Ses över om \(n) dagar" : nil
    }
    public static func problemLine(_ p: EyeProblem) -> String {
        var s = "\(p.day) \(EyeProblemKind.word(p.kind)), \(sideWord(p.side).lowercased())"
        if p.strength >= 0 { s += ", \(p.strength) av 10" }
        if !p.tried.isEmpty { s += " — provat: \(p.tried)" + (p.helped.isEmpty ? "" : " (\(SleepHelped.word(p.helped).lowercased()))") }
        return p.note.isEmpty ? s : s + ": " + p.note
    }
    public static func screenLine(_ n: ScreenNote) -> String {
        var s = "\(n.day) \(n.hours > 0 ? Sv.text(n.hours, decimals: n.hours == n.hours.rounded() ? 0 : 1) + " tim vid skärm" : "Skärmdag")"
        if n.rests == "ja" { s += ", med pauser" } else if n.rests == "nej" { s += ", utan pauser" }
        if n.tired >= 0 { s += ", trötta ögon \(n.tired) av 10" }
        return n.note.isEmpty ? s : s + ": " + n.note
    }
    /// Screen days in the last `days` days: how many, the average hours, and how many without rests (counts, never a judgement). "" when none.
    public static func screenSummary(_ d: AppData, person: String, today: String, days: Int = 30) -> String {
        let from = Day.adding(today, days: -(days - 1)) ?? today
        let ns = screens(d, person: person).filter { $0.day >= from && $0.day <= today }
        guard !ns.isEmpty else { return "" }
        let hs = ns.map(\.hours).filter { $0 > 0 }
        var s = "\(ns.count) skärmdagar de senaste \(days) dagarna"
        if !hs.isEmpty { s += ", i snitt \(Sv.text((hs.reduce(0, +) / Double(hs.count) * 10).rounded() / 10, decimals: 1)) tim" }
        let bare = ns.filter { $0.rests == "nej" }.count
        return bare > 0 ? s + ", \(bare) utan pauser" : s
    }
    public static let restTip = "20-20-20: var 20:e minut, titta på något 20 fot (6 meter) bort i 20 sekunder."

    /// The page figure on the band: "Senaste synprov 2025-05-10" or "".
    public static func figure(_ d: AppData, person: String) -> String {
        guard let t = tests(d, person: person, own: false).first else { return "" }
        return "Senaste synprov \(t.day)"
    }
    public static let ownCheckNote = "Egen synkoll är en grov siffra på din skärm. Den är inte ett synprov och ger ingen diagnos — gå till en optiker eller ögonläkare för ett riktigt prov."
    public static let footer = "Siffrorna kommer från synprov du själv skrivit in. Appen ger inget betyg och inga råd."

    public static func doctorPage(_ d: AppData, person: String, today: String) -> EyeDoctorPage {
        let clinic = tests(d, person: person, own: false)
        func rows(_ t: EyeTest) -> [String] {
            [prescriptionLine(t)] + [visusLine(t), pressureLine(t)].filter { !$0.isEmpty }
        }
        return EyeDoctorPage(
            latest: clinic.first.map { "\($0.day)\($0.place.isEmpty ? "" : " · " + $0.place)" } ?? "",
            latestRows: clinic.first.map(rows) ?? [],
            first: clinic.count >= 2 ? clinic.last!.day : "",
            firstRows: clinic.count >= 2 ? rows(clinic.last!) : [],
            changes: sinceFirst(d, person: person),
            glasses: glasses(d, person: person).map { glassesLine($0) },
            problems: problems(d, person: person).prefix(12).map(problemLine),
            screen: screenSummary(d, person: person, today: today))
    }
}

public struct EyeDoctorPage: Equatable {
    public var latest: String, first: String, screen: String
    public var latestRows: [String], firstRows: [String], changes: [String], glasses: [String], problems: [String]
    public init(latest: String, latestRows: [String], first: String, firstRows: [String], changes: [String], glasses: [String], problems: [String], screen: String) {
        self.latest = latest; self.latestRows = latestRows; self.first = first; self.firstRows = firstRows; self.changes = changes
        self.glasses = glasses; self.problems = problems; self.screen = screen
    }
    public var isEmpty: Bool { latest.isEmpty && glasses.isEmpty && problems.isEmpty && screen.isEmpty }
}

// MARK: - The sight check (rough screening on the screen; the drawing is made by the app layer)

public enum SightCheck {
    /// Rows from large to small, in decimal sight. The person reads the letters of each row from arm's length; the last row read right is the result.
    public static let rows: [Double] = [0.1, 0.2, 0.3, 0.4, 0.5, 0.63, 0.8, 1.0, 1.25]
    /// Letter height in millimetres for a row at a viewing distance (a letter spans 5 arc-minutes at decimal sight 1.0): h = 2·d·tan(2.5′ / visus).
    public static func letterHeightMM(visus: Double, distanceCM: Double) -> Double {
        2 * distanceCM * 10 * tan((2.5 / 60 / visus) * .pi / 180)
    }
    /// One result per eye: the smallest row read right (nil = none) → decimal sight; the test is saved with source "egen".
    public static func test(person: String, day: String, left: Double?, right: Double?) -> EyeTest {
        EyeTest(meta: Meta(personID: person), day: day, source: "egen", place: "Egen synkoll i appen", visusLeft: left ?? -1, visusRight: right ?? -1, note: EyeRules.ownCheckNote)
    }
}

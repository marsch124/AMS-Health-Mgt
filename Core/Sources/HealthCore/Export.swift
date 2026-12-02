import Foundation
import CryptoKit
import CommonCrypto

// The pure rules of "Grund": the encrypted export, erasing one person, the evening reminder, the expiry of a test
// build, and the one-line words about safety copies. No screens here, so all of it is tested in seconds.

// MARK: - The encrypted export

/// One sealed file: `AMSHEX1\n` | iterations (4 bytes, big endian) | salt (16) | AES-256-GCM (nonce 12 | cipher | tag 16).
/// The key comes from the passphrase with PBKDF2-HMAC-SHA256 (600 000 rounds, salted); the first 28 bytes are
/// authenticated too, so a changed byte anywhere makes opening fail. The format is written down in Docs/EXPORT-FORMAT.md
/// and Tools/open-export.py opens it (Python 3 with the third-party `cryptography` package).
public enum Export {
    public enum Failure: Error, Equatable {
        case notAnExport
        /// Wrong passphrase, or the file has been changed — they cannot be told apart, on purpose.
        case wrongPassphraseOrChanged
        case tooShort
    }
    static let magic = Data("AMSHEX1\n".utf8)
    public static let rounds: UInt32 = 600_000
    public static let minimumLength = 10
    static let saltLength = 16
    static let maxRounds: UInt32 = 20_000_000

    /// The passphrase is typed twice; this says what is wrong, in Swedish, or nil when it is fine.
    public static func problem(with passphrase: String, again: String) -> String? {
        if passphrase.count < minimumLength { return "Minst \(minimumLength) tecken." }
        if passphrase != again { return "De två stämmer inte överens." }
        return nil
    }

    static func key(_ passphrase: String, salt: Data, rounds: UInt32) throws -> SymmetricKey {
        let pass = Array(passphrase.precomposedStringWithCanonicalMapping.utf8)
        var out = [UInt8](repeating: 0, count: 32)
        let status = salt.withUnsafeBytes { s in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pass.map { Int8(bitPattern: $0) }, pass.count, s.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &out, out.count)
        }
        guard status == kCCSuccess else { throw Failure.wrongPassphraseOrChanged }
        return SymmetricKey(data: out)
    }

    public static func seal(_ plain: Data, passphrase: String, rounds: UInt32 = Export.rounds, salt: Data? = nil) throws -> Data {
        guard passphrase.count >= minimumLength else { throw Failure.tooShort }
        let salt = salt ?? Data((0..<saltLength).map { _ in UInt8.random(in: 0...255) })
        var header = magic
        withUnsafeBytes(of: rounds.bigEndian) { header.append(contentsOf: $0) }
        header.append(salt)
        let box = try AES.GCM.seal(plain, using: key(passphrase, salt: salt, rounds: rounds), authenticating: header)
        return header + box.combined!
    }

    public static func open(_ sealed: Data, passphrase: String) throws -> Data {
        let headerLength = magic.count + 4 + saltLength
        guard sealed.count >= headerLength + 28, sealed.prefix(magic.count) == magic else { throw Failure.notAnExport }
        let bytes = [UInt8](sealed)
        let rounds = bytes[magic.count..<magic.count + 4].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard rounds >= 1, rounds <= maxRounds else { throw Failure.notAnExport }
        let header = Data(bytes[0..<headerLength])
        let salt = Data(bytes[magic.count + 4..<headerLength])
        do {
            let box = try AES.GCM.SealedBox(combined: Data(bytes[headerLength...]))
            return try AES.GCM.open(box, using: key(passphrase, salt: salt, rounds: rounds), authenticating: header)
        } catch { throw Failure.wrongPassphraseOrChanged }
    }

    // The inside of the sealed file: a plain list of files, so any script can read it.
    // u32 count | per file: u32 name length, name (UTF-8), u64 size, bytes — all big endian.
    public struct Entry: Equatable {
        public var path: String
        public var data: Data
        public init(path: String, data: Data) { self.path = path; self.data = data }
    }

    public static func pack(_ entries: [Entry]) -> Data {
        var out = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.bigEndian) { out.append(contentsOf: $0) } }
        put(UInt32(entries.count))
        for e in entries {
            let name = Data(e.path.utf8)
            put(UInt32(name.count)); out.append(name)
            put(UInt64(e.data.count)); out.append(e.data)
        }
        return out
    }

    /// The same layout written entry by entry into one buffer, so the files are never held twice before sealing (M3).
    public struct Packer {
        public private(set) var data = Data()
        public private(set) var count: UInt32 = 0
        public init() { data.append(contentsOf: [0, 0, 0, 0]) }
        public mutating func add(path: String, data bytes: Data) {
            func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.bigEndian) { data.append(contentsOf: $0) } }
            let name = Data(path.utf8)
            put(UInt32(name.count)); data.append(name)
            put(UInt64(bytes.count)); data.append(bytes)
            count += 1
            withUnsafeBytes(of: count.bigEndian) { data.replaceSubrange(0..<4, with: $0) }
        }
    }

    public static func unpack(_ blob: Data) throws -> [Entry] {
        let b = [UInt8](blob)
        var at = 0
        func take(_ n: Int) throws -> ArraySlice<UInt8> {
            guard n >= 0, at + n <= b.count else { throw Failure.notAnExport }
            defer { at += n }
            return b[at..<at + n]
        }
        func int(_ n: Int) throws -> Int {
            let v = try take(n).reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
            guard v < UInt64(Int.max) else { throw Failure.notAnExport }
            return Int(v)
        }
        var out: [Entry] = []
        for _ in 0..<(try int(4)) {
            let name = String(decoding: try take(try int(4)), as: UTF8.self)
            out.append(Entry(path: name, data: Data(try take(try int(8)))))
        }
        return out
    }

    /// A file name inside an archive is never allowed to climb out of the folder it is unpacked into.
    public static func safePath(_ path: String) -> String? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard !parts.isEmpty, !parts.contains(".."), !parts.contains("."), !path.hasPrefix("/") else { return nil }
        return parts.joined(separator: "/")
    }

    public static func fileName(on day: String) -> String { "AMS Health Mgt export \(day).amshx" }
}

// MARK: - Erasing one person (A60)

public enum Erase {
    public struct Item: Equatable, Identifiable {
        public var id: String { label }
        public var label: String
        public var count: Int
    }

    /// What "överallt" can reach — built from the data, so the page and the work can never disagree.
    /// The counts of the places outside health.json come from the app, which can look in the folders.
    public struct Places: Equatable {
        public var logLines = 0, safetyCopies = 0, folderFiles = 0, seriesFiles = 0, sentLines = 0
        public var garminKey = false
        public init(logLines: Int = 0, safetyCopies: Int = 0, folderFiles: Int = 0, seriesFiles: Int = 0, sentLines: Int = 0, garminKey: Bool = false) {
            self.logLines = logLines; self.safetyCopies = safetyCopies; self.folderFiles = folderFiles; self.seriesFiles = seriesFiles
            self.sentLines = sentLines; self.garminKey = garminKey
        }
    }

    public static func covers(_ data: AppData, personID: String, logLines: Int, safetyCopies: Int) -> [Item] {
        covers(data, personID: personID, places: Places(logLines: logLines, safetyCopies: safetyCopies, folderFiles: paperFiles(data, personID: personID).count))
    }

    public static func covers(_ data: AppData, personID: String, places: Places) -> [Item] {
        [Item(label: "uppgifter (poster, med allt som lagts till eller tagits bort)", count: recordCount(data, personID: personID)),
         Item(label: "sparade versioner i ändringsloggen", count: places.logLines),
         Item(label: "säkerhetskopior som innehåller personen (rensas på personen, de andra bevaras)", count: places.safetyCopies),
         Item(label: "filer i personens mapp med originalpapper, även filer som ingen post pekar på (ligger sedan 30 dagar i ”Senast raderade” i iCloud Drive)",
              count: max(places.folderFiles, paperFiles(data, personID: personID).count)),
         Item(label: "filer med mätserier från klocka, våg och blodtrycksmätare", count: places.seriesFiles),
         Item(label: "rader i ”Vad har lämnat enheten”", count: places.sentLines),
         Item(label: "Garmin-nyckel på den här enheten", count: places.garminKey ? 1 : 0)]
    }

    /// What it cannot reach — said on the page as plainly as what it can.
    public static let cannotReach: [String] = [
        "export som du sparat på något annat ställe",
        "utskrivna sidor",
        "papper som redan skickats för läsning",
        "Garmin-nyckeln på era andra enheter — radera där också, eller ta bort nyckeln i Inställningar › Enheter",
        "äldre versioner av filerna som iCloud själv sparar",
        "en enhet som är avstängd eller utan nät just nu: den tar bort personen när den synkar nästa gång",
    ]

    /// Names of the OTHER people whose emergency card still lists the erased person as a contact. Erasing never edits
    /// someone else's record, so the page only says it (matched on the name: trimmed, case-insensitive).
    public static func contactMentions(_ data: AppData, personID: String) -> [String] {
        guard let gone = data.people.first(where: { $0.id == personID }) else { return [] }
        let name = gone.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return [] }
        return data.people.filter { $0.id != personID && !$0.isRemoved && $0.emergencyContacts.contains { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(name) == .orderedSame } }.map(\.name)
    }

    public static func recordCount(_ data: AppData, personID: String) -> Int {
        func n<T: Record>(_ r: [T]) -> Int { r.filter { $0.meta.personID == personID || $0.id == personID }.count }
        return n(data.people) + n(data.papers) + n(data.doses) + n(data.labs) + n(data.measurements) + n(data.timeline) + n(data.conditions)
            + n(data.medicines) + n(data.ownCare) + n(data.contacts) + n(data.letters) + n(data.forms) + n(data.intakes) + n(data.caseNotes) + n(data.teeth) + n(data.dentalWorks) + n(data.painNotes) + n(data.exercises) + n(data.mindNotes) + n(data.formScores) + n(data.allergies) + n(data.pens) + n(data.payments) + n(data.skinMarks) + n(data.skinPhotos) + n(data.skinFlares) + n(data.sunburns) + n(data.sunscreens) + n(data.meals) + n(data.foodPlans) + n(data.diets) + n(data.sleepProblems) + n(data.snoreNotes) + n(data.sleepAids) + n(data.hearingTests) + n(data.hearingAids) + n(data.earProblems) + n(data.noiseNotes) + n(data.eyeTests) + n(data.glasses) + n(data.eyeProblems) + n(data.screenNotes)
    }

    /// The files in the papers folder that belong to the person's papers.
    public static func paperFiles(_ data: AppData, personID: String) -> [String] {
        data.papers.filter { $0.meta.personID == personID && !$0.file.isEmpty }.map(\.file)
    }

    /// An empty stand-in with the same id: it wins the merge on every device (newer), carries no content, and leaves
    /// the file for good after 180 days like any removed record.
    static func blank<T: Record>(_ r: T, now: Date) -> T {
        var meta = Meta(personID: "", now: now)
        meta.deletedAt = now
        let m = (try? JSONEncoder.line.encode(meta)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let id = (try? JSONEncoder.line.encode(r.id)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        guard let back = try? JSONDecoder.app.decode(T.self, from: Data("{\"id\":\(id),\"meta\":\(m)}".utf8)) else { return r }
        return back
    }

    /// The data with every record of the person emptied and removed (the file the app keeps working with).
    public static func blanked(_ data: AppData, personID: String, now: Date = Date()) -> AppData {
        var d = data
        func go<T: Record>(_ list: inout [T]) { list = list.map { $0.meta.personID == personID || $0.id == personID ? blank($0, now: now) : $0 } }
        go(&d.people); go(&d.papers); go(&d.doses); go(&d.labs); go(&d.measurements); go(&d.timeline); go(&d.conditions)
        go(&d.medicines); go(&d.ownCare); go(&d.contacts); go(&d.letters); go(&d.forms); go(&d.intakes); go(&d.caseNotes); go(&d.teeth); go(&d.dentalWorks); go(&d.painNotes); go(&d.exercises); go(&d.mindNotes); go(&d.formScores); go(&d.allergies); go(&d.pens); go(&d.payments); go(&d.skinMarks); go(&d.skinPhotos); go(&d.skinFlares); go(&d.sunburns); go(&d.sunscreens); go(&d.meals); go(&d.foodPlans); go(&d.diets); go(&d.sleepProblems); go(&d.snoreNotes); go(&d.sleepAids); go(&d.hearingTests); go(&d.hearingAids); go(&d.earProblems); go(&d.noiseNotes); go(&d.eyeTests); go(&d.glasses); go(&d.eyeProblems); go(&d.screenNotes)
        // Every device refuses this id from now on (the list is merged as a union between devices).
        if !personID.isEmpty, !d.erasedPersonIDs.contains(personID) { d.erasedPersonIDs = (d.erasedPersonIDs + [personID]).sorted() }
        d.savedAt = now
        d.settings.modifiedAt = max(d.settings.modifiedAt, now)
        return d
    }

    /// The files of one person in a folder of device series: "<id>__<kind>__<source>.json" and "<id>__pass__garmin.json"
    /// (also iCloud's ".<name>.icloud" stand-ins for files not downloaded yet). `safeID` is the id as the folder writes it.
    public static func isSeriesFile(_ name: String, safeID: String) -> Bool {
        guard !safeID.isEmpty else { return false }
        let n = name.hasPrefix(".") && name.hasSuffix(".icloud") ? String(name.dropFirst().dropLast(7)) : name
        return n.hasPrefix(safeID + "__")
    }

    /// The same without the records at all — for the old safety copies, which are not merged with anything.
    public static func stripped(_ data: AppData, personID: String) -> AppData {
        var d = data
        func go<T: Record>(_ list: inout [T]) { list.removeAll { $0.meta.personID == personID || $0.id == personID } }
        go(&d.people); go(&d.papers); go(&d.doses); go(&d.labs); go(&d.measurements); go(&d.timeline); go(&d.conditions)
        go(&d.medicines); go(&d.ownCare); go(&d.contacts); go(&d.letters); go(&d.forms); go(&d.intakes); go(&d.caseNotes); go(&d.teeth); go(&d.dentalWorks); go(&d.painNotes); go(&d.exercises); go(&d.mindNotes); go(&d.formScores); go(&d.allergies); go(&d.pens); go(&d.payments); go(&d.skinMarks); go(&d.skinPhotos); go(&d.skinFlares); go(&d.sunburns); go(&d.sunscreens); go(&d.meals); go(&d.foodPlans); go(&d.diets); go(&d.sleepProblems); go(&d.snoreNotes); go(&d.sleepAids); go(&d.hearingTests); go(&d.hearingAids); go(&d.earProblems); go(&d.noiseNotes); go(&d.eyeTests); go(&d.glasses); go(&d.eyeProblems); go(&d.screenNotes)
        return d
    }

    /// A log file without the person's lines; also how many lines went.
    public static func filterLog(_ text: String, personID: String) -> (text: String, removed: Int) {
        var keep: [Substring] = []
        var removed = 0
        for l in text.split(separator: "\n") {
            if let line = try? JSONDecoder.app.decode(ChangeLine.self, from: Data(l.utf8)), line.personID == personID || line.recordID == personID { removed += 1 } else { keep.append(l) }
        }
        return (keep.isEmpty ? "" : keep.joined(separator: "\n") + "\n", removed)
    }

    /// How many of a log's lines are the person's (for the count on the confirmation page).
    public static func logLines(_ lines: [ChangeLine], personID: String) -> Int {
        lines.filter { $0.personID == personID || $0.recordID == personID }.count
    }
}

// MARK: - The calm summary the evening before (no health word, ever)

public enum Reminders {
    /// The only words a notification carries. Never an illness, a medicine, a vaccine or a value.
    public static func text(count: Int) -> String { count == 1 ? "Du har 1 sak i morgon." : "Du har \(count) saker i morgon." }

    /// "20:00" → (20, 0); nil for "" (off) or nonsense.
    public static func parse(_ time: String) -> (hour: Int, minute: Int)? {
        let p = time.split(separator: ":").compactMap { Int($0) }
        guard p.count == 2, (0...23).contains(p[0]), (0...59).contains(p[1]) else { return nil }
        return (p[0], p[1])
    }

    /// The next moment the summary could be shown, and what it is about: the day after that moment.
    public static func plan(_ data: AppData, now: Date, time: String, calendar: Calendar = .current) -> (fire: Date, day: String, count: Int)? {
        guard let t = parse(time) else { return nil }
        var fire = calendar.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: now)
        if let f = fire, f <= now { fire = calendar.date(byAdding: .day, value: 1, to: f) }
        guard let fire, let tomorrow = calendar.date(byAdding: .day, value: 1, to: fire) else { return nil }
        let day = Day.text(tomorrow)
        // The daily medicine line and a prescription that is going out are on the Today strip every day for a while;
        // they must not make this summary fire every evening ("Du har 1 sak i morgon"). Only real days count.
        let count = Today.items(data, person: "", today: day).filter { $0.kind != .medicine && $0.kind != .prescription && $0.kind != .restoreProof }.count
        return count > 0 ? (fire, day, count) : nil
    }
}

// MARK: - A test build stops opening 90 days after it was built (A58)

public enum BuildExpiry {
    public static let lifetimeDays = 90
    public static let warnDays = 15

    public static func lastDay(built: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: lifetimeDays, to: built) ?? built
    }
    public static func daysLeft(built: Date, now: Date = Date(), calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: lastDay(built: built, calendar: calendar))).day ?? 0
    }
    public static func line(built: Date, calendar: Calendar = .current) -> String {
        "Den här versionen fungerar till \(Day.text(lastDay(built: built, calendar: calendar)))."
    }
    /// From 15 days before the last day (and after it): the clear line for the first screen. Nil before that.
    public static func warning(built: Date, now: Date = Date(), calendar: Calendar = .current) -> String? {
        let left = daysLeft(built: built, now: now, calendar: calendar)
        guard left <= warnDays else { return nil }
        let last = Day.text(lastDay(built: built, calendar: calendar))
        if left < 0 { return "Den här testversionen har slutat gälla (\(last)). Installera en ny i TestFlight. Dina uppgifter finns kvar i iCloud." }
        if left == 0 { return "Den här testversionen slutar fungera i dag (\(last)). Installera en ny i TestFlight." }
        return "Den här testversionen slutar fungera om \(left) \(left == 1 ? "dag" : "dagar") (\(last)). Installera en ny i TestFlight i god tid."
    }
}

// MARK: - Words about safety copies

public enum Safety {
    /// "2 personer · 9 doser · 27 blodvärden · 3 dokument"
    public static func summary(_ counts: [String: Int]) -> String {
        func part(_ n: Int, _ one: String, _ many: String) -> String { "\(n) \(n == 1 ? one : many)" }
        let c = { (k: String) in counts[k] ?? 0 }
        return [part(c("people"), "person", "personer"), part(c("doses"), "dos", "doser"), part(c("labs"), "blodvärde", "blodvärden"), part(c("papers"), "dokument", "dokument")].joined(separator: " · ")
    }

    /// The gentle line under "Bevisa att kopian går att läsa".
    public static func proofLine(last: Date?, now: Date = Date()) -> String {
        guard let last else { return "Ännu inte bevisat. Tryck på knappen så läses en ny kopia tillbaka och jämförs med allt." }
        let days = Calendar.current.dateComponents([.day], from: last, to: now).day ?? 0
        let when = Day.text(last)
        return days > 365 ? "Senast bevisat \(when) — för mer än ett år sedan. Det kan vara dags att bevisa igen." : "Senast bevisat \(when)."
    }
}

// MARK: - Change log in plain words

public enum ChangeWords {
    static let fields: [String: String] = [
        "feeling": "känsla", "time": "klockslag", "form": "formulär", "total": "summa", "paperIDs": "papper", "contact": "kontakt", "cost": "kostnad",
        "day": "dag", "endDay": "slutdag", "product": "preparat", "doseLabel": "dos", "doseNumber": "dosnummer", "batch": "batchnummer", "place": "plats",
        "vaccinator": "vaccinatör", "given": "given", "note": "anteckning", "analysis": "analys", "printed": "värde", "unit": "enhet", "rangePrinted": "referensintervall",
        "sampleDay": "provtagningsdatum", "title": "rubrik", "text": "text", "name": "namn", "born": "född", "sex": "kön", "personnummer": "personnummer",
        "hypersensitivity": "överkänslighet", "medicinesNow": "läkemedel just nu", "kind": "sort", "status": "status", "summary": "sammanfattning", "value": "värde",
        "substance": "ämne", "category": "grupp", "type": "typ", "reaction": "reaktion", "anaphylaxis": "anafylaxi", "group": "substansgrupp", "certainty": "visshet",
        "confirmedBy": "bekräftad av", "confirmedDay": "bekräftad", "firstDay": "först märkt", "lastReactionDay": "senaste reaktion", "endedDay": "gäller inte längre sedan",
        "endedWhy": "varför inte längre", "onCard": "på nödkortet", "expiry": "går ut", "count": "antal", "bloodType": "blodgrupp", "bloodTypeSource": "blodgrupp enligt",
        "implants": "implantat", "importantToKnow": "viktigt att veta", "emergencyContacts": "nödkontakter", "cardConditions": "tillstånd och diagnoser", "language": "språk",
        "noKnownDrugAllergies": "inga kända läkemedelsallergier", "allergyPlan": "läkarens plan", "allergyPlanPaperIDs": "planens papper", "cardOpen": "nödkort utan upplåsning",
        "cardPersonnummer": "personnummer på nödkortet", "medicalIDDay": "Medicinskt ID uppdaterat", "medicalIDPrint": "nödkortets avtryck",
        "meta.provenance": "ursprung", "meta.personID": "vems", "meta.origin": "källa", "phone": "telefon", "address": "adress",
    ]
    /// "day: 2022-06-30 → 2022-07-01" becomes "dag: 2022-06-30 → 2022-07-01".
    public static func plain(_ change: String) -> String {
        guard let r = change.range(of: ": ") else { return change }
        let key = String(change[..<r.lowerBound])
        return (fields[key] ?? key) + String(change[r.lowerBound...])
    }
}

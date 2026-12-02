import Foundation
import SwiftUI
import HealthCore

/// Brings papers in and reads them, two at a time, in the background — the tray can be closed while it works.
/// Order of safety: the ORIGINAL is saved untouched first; only then is anything read; a failed reading never
/// loses the paper. Everything read is filed as "ej bekräftad".
@MainActor
final class ImportEngine: ObservableObject {
    static let shared = ImportEngine()

    /// One line in the tray: a file brought in this time.
    struct Item: Identifiable, Equatable {
        let id = UUID()
        var name: String
        var paperID: String?
        var duplicate = false
        /// A problem before the paper existed ("Filen kunde inte sparas").
        var problem = ""
    }

    @Published private(set) var items: [Item] = []
    @Published private(set) var reading: Set<String> = []
    @Published private(set) var sent: [SentLine] = []
    /// This device's choices (never synced): reading on/off, cost seen, and the private accuracy count.
    @Published var readingOn = false { didSet { defaults?.set(readingOn, forKey: Keys.on) } }
    @Published var costSeen = false { didSet { defaults?.set(costSeen, forKey: Keys.seen) } }
    @Published private(set) var confirmedCount = 0
    @Published private(set) var correctedIDs: [String] = []
    @Published private(set) var hasKey = false

    private(set) var store: Store?
    private var defaults: UserDefaults?
    private var queue: [String] = []
    private let parallel = 2
    /// Papers the person chose "Skicka ändå" for, after seeing the page (one sending each; never stored).
    private var sendUnmasked: Set<String> = []
    /// The sent log has been read from disk at least once (the ceiling counts every device's sendings).
    private var sentLoaded = false

    private enum Keys {
        static let on = "reading.on", seen = "reading.costSeen", confirmed = "reading.confirmed", corrected = "reading.corrected"
    }

    /// Test-only (`-show:importDemo`): fills the tray with files in different states for a guide picture. Layout only.
    func pictureDemo(_ demo: [Item], reading ids: Set<String>) {
        guard RunMode.isUITest else { return }
        items = demo; reading = ids
    }

    func attach(_ s: Store) {
        guard store == nil else { return }
        store = s
        defaults = s.defaults
        readingOn = s.defaults.bool(forKey: Keys.on)
        costSeen = s.defaults.bool(forKey: Keys.seen)
        confirmedCount = s.defaults.integer(forKey: Keys.confirmed)
        correctedIDs = s.defaults.stringArray(forKey: Keys.corrected) ?? []
        hasKey = ReadingClient.hasKey
        // A reading that was cut off (the app was closed) waits again; the paper itself is safe.
        for p in s.data.papers where !p.isRemoved && p.status == .reading {
            var w = p; w.status = .waiting; s.put(w, in: \.papers, action: "väntar igen")
        }
        loadSent()
    }

    /// Sets the value only when it differs, so asking again re-draws nothing.
    func keyChanged() { let now = ReadingClient.hasKey; if now != hasKey { hasKey = now } }

    // MARK: Bringing files in

    /// Files picked, dropped or opened into the app. Security-scoped URLs are opened just long enough to copy.
    func add(urls: [URL], person: String) {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var bytes: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
            guard let bytes else { items.append(Item(name: url.lastPathComponent, problem: "Filen gick inte att öppna.")); continue }
            add(bytes, name: url.deletingPathExtension().lastPathComponent, ext: url.pathExtension, person: person)
        }
    }

    /// One file's bytes: fingerprint, duplicate check, save the original, file a waiting paper, queue it.
    func add(_ bytes: Data, name: String, ext: String, person: String) {
        guard let store else { return }
        let ext = Self.cleanExt(ext, bytes)
        let shown = name.isEmpty ? "Dokument" : name
        guard ImportPages.pageCount(bytes) > 0 else { items.append(Item(name: shown, problem: "Det här är inte en PDF eller en bild.")); return }
        let sha = PapersFolder.sha256(bytes)
        if let have = store.data.papers.first(where: { !$0.isRemoved && $0.sha256 == sha }) {
            items.append(Item(name: shown, paperID: have.id, duplicate: true)); return
        }
        let who = store.data.person(person)?.name ?? ""
        guard let file = store.papers.add(bytes, personName: who, day: Day.today, title: shown, ext: ext) else {
            items.append(Item(name: shown, problem: "Filen kunde inte sparas. Inget är ändrat.")); return
        }
        let paper = Paper(meta: Meta(personID: person, provenance: .documentUnconfirmed, origin: "Import", now: Date(), by: store.operatorName),
                          title: shown, kind: "annat", day: "", file: file, originalName: shown + "." + ext, pages: ImportPages.pageCount(bytes),
                          sha256: sha, status: .waiting)
        store.put(paper, in: \.papers, action: "importerad")
        items.append(Item(name: shown, paperID: paper.id))
        enqueue(paper.id)
    }

    static func cleanExt(_ ext: String, _ bytes: Data) -> String {
        if ImportPages.isPDF(bytes) { return "pdf" }
        let e = ext.lowercased()
        return ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif"].contains(e) ? e : "jpg"
    }

    func clearFinished() {
        items.removeAll { item in
            if item.duplicate || !item.problem.isEmpty { return true }
            guard let id = item.paperID, let p = store?.data.paper(id) else { return false }
            return p.status == .filed || p.status == .confirmed
        }
    }

    // MARK: Reading

    func enqueue(_ id: String) {
        guard !queue.contains(id), !reading.contains(id) else { return }
        queue.append(id)
        pump()
    }

    /// "Försök igen" and "Läs väntande": every waiting or failed paper of the shown person(s).
    func retry(_ id: String) { enqueue(id) }
    var waitingIDs: [String] {
        guard let store else { return [] }
        // A paper that could not be masked waits for the person's own choice; one they chose not to send stays unread.
        return store.data.of(store.data.papers, store.personFilter).filter { ($0.status == .waiting || $0.status == .failed) && !$0.couldNotMask && !$0.keptUnread }.map(\.id)
    }
    func readAllWaiting() { waitingIDs.forEach(enqueue) }

    /// "Skicka ändå": the person saw the page and the sentence that the personnummer may be visible.
    func sendAnyway(_ id: String) {
        sendUnmasked.insert(id)
        enqueue(id)
    }
    /// "Läs inte": the paper and its original stay; it is never sent.
    func keepUnread(_ id: String) {
        guard let store, var p = store.data.paper(id) else { return }
        p.status = .failed; p.failure = Paper.keptUnreadNote
        store.put(p, in: \.papers, action: "läses inte")
    }

    private func pump() {
        while reading.count < parallel, !queue.isEmpty {
            let id = queue.removeFirst()
            reading.insert(id)
            Task { await read(id); reading.remove(id); pump() }
        }
    }

    private func read(_ id: String) async {
        guard let store, var paper = store.data.paper(id) else { return }
        // M1: every device's sendings must be counted before the first one of this run.
        if !sentLoaded { await reloadSent() }
        let allowUnmasked = sendUnmasked.remove(id) != nil
        paper.status = .reading; paper.failure = ""
        store.put(paper, in: \.papers, action: "läses")
        guard let bytes = store.papers.read(paper) else { return fail(id, "Originalfilen hittades inte på den här enheten.") }

        // On the device: render, read, black out. Off the main thread.
        let prepared = await Task.detached(priority: .userInitiated) { ImportPages.prepare(bytes) }.value
        guard var p = store.data.paper(id) else { return }
        p.searchText = prepared.text
        p.pages = prepared.pageCount
        guard !prepared.jpegs.isEmpty else { return fail(id, "Sidorna gick inte att visa.", base: p) }

        // L3: fail closed. A page the device could not read is never sent without the person's own choice.
        if !prepared.unreadablePages.isEmpty && !allowUnmasked {
            p.status = .failed; p.failure = Paper.unmaskedNote(pages: prepared.unreadablePages)
            store.put(p, in: \.papers, action: "kunde inte maskeras")
            return
        }

        // Not read without a key, the switch, or with the month's ceiling reached — the paper waits, nothing is lost.
        if !ReadingClient.hasKey { return wait(p, "Inte läst — lägg in en nyckel i Inställningar › Läsning.") }
        if !readingOn { return wait(p, "Inte läst — slå på läsningen i Inställningar › Läsning.") }
        let facts = ReadingFacts.bundled
        let ceiling = store.data.settings.readingCeilingSEK
        let estimate = facts.expectedKronor(pages: prepared.jpegs.count)
        // The sendings not finished yet count with their estimate (their "skickas" lines are in `sent`), so two
        // papers read at the same time cannot pass the ceiling together.
        if SentLine.wouldPass(spent: SentLine.monthKronor(sent, now: Date()), adding: estimate, ceiling: ceiling) {
            return wait(p, "Pausad: månadens tak på \(Sv.kronor(ceiling)) är nått. Läsningen fortsätter nästa månad eller med ett högre tak.")
        }

        // M1: the line is written BEFORE the request (a crash still leaves a trace) and completed after.
        var line = SentLine(at: Date(), paperTitle: p.title, pages: prepared.jpegs.count, model: ReadingPrompt.model, bytes: prepared.jpegs.reduce(0) { $0 + $1.count },
                            masked: prepared.masked, inputTokens: 0, outputTokens: 0, kronor: estimate, device: store.deviceName,
                            personID: p.meta.personID, paperID: p.id, done: false, sentAnyway: allowUnmasked)
        logSent(line)
        let reply = await ReadingClient.read(pages: prepared.jpegs)
        line.inputTokens = reply.usage.input; line.outputTokens = reply.usage.output
        line.kronor = facts.kronor(input: reply.usage.input, output: reply.usage.output)
        line.done = true
        logSent(line)

        // W4: the paper may have been removed or erased during the call — then nothing is written back.
        guard let now = store.data.paper(id) else { return }
        switch reply.result {
        case .failure(let problem):
            var f = now
            f.searchText = prepared.text; f.pages = prepared.pageCount
            fail(id, problem.text, base: f)
        case .success(var result):
            p.meta = now.meta
            if prepared.pageCount > ReadingPrompt.maxPages { result.unclear.append("Bara de första \(ReadingPrompt.maxPages) sidorna lästes.") }
            let out = ReadingMap.map(result, paper: p, people: store.data.livePeople, chosenPersonID: p.meta.personID, existing: store.data, by: store.operatorName)
            store.putAll(out.contacts, in: \.contacts, action: "från dokument")
            store.putAll(out.doses, in: \.doses, action: "läst ur dokument")
            store.putAll(out.labs, in: \.labs, action: "läst ur dokument")
            store.putAll(out.visits, in: \.timeline, action: "läst ur dokument")
            store.put(out.paper, in: \.papers, action: "läst")
        }
    }

    // MARK: One receipt (0.11 Kvitto)

    /// Sends ONE masked receipt picture to Claude, with the same safety as a paper: the key and the switch are checked,
    /// the month's ceiling is respected, and the "skickas" line is written BEFORE the request and completed after.
    /// Returns the reading or one plain sentence. Never throws; the receipt is not a paper (nothing is filed here).
    func readReceipt(jpeg: Data, masked: Int, title: String, person: String) async -> Result<ReceiptReading, ReadingClient.Problem> {
        guard let store else { return .failure(.init(text: "Läsningen är inte klar än.")) }
        guard ReadingClient.hasKey else { return .failure(.init(text: "Ingen nyckel på den här enheten.")) }
        guard readingOn else { return .failure(.init(text: "Läsningen är avstängd.")) }
        if !sentLoaded { await reloadSent() }
        let facts = ReadingFacts.bundled
        let ceiling = store.data.settings.readingCeilingSEK
        let estimate = facts.expectedKronor(pages: 1)
        if SentLine.wouldPass(spent: SentLine.monthKronor(sent, now: Date()), adding: estimate, ceiling: ceiling) {
            return .failure(.init(text: "Månadens tak på \(Sv.kronor(ceiling)) är nått."))
        }
        var line = SentLine(at: Date(), paperTitle: title, pages: 1, model: ReadingPrompt.model, bytes: jpeg.count, masked: masked, inputTokens: 0, outputTokens: 0,
                            kronor: estimate, device: store.deviceName, personID: person, paperID: "", done: false, sentAnyway: false)
        logSent(line)
        let reply = await ReadingClient.readReceipt(jpeg: jpeg)
        line.inputTokens = reply.usage.input; line.outputTokens = reply.usage.output
        line.kronor = facts.kronor(input: reply.usage.input, output: reply.usage.output)
        line.done = true
        logSent(line)
        return reply.result
    }

    /// Two skin photos (older first) to Claude, logged in "Vad har lämnat enheten" like a paper (2 pictures, nothing masked: no text on skin).
    func compareSkin(old: Data, new: Data, oldDay: String, newDay: String, person: String) async -> Result<SkinCompareReply, ReadingClient.Problem> {
        guard let store else { return .failure(.init(text: "Läsningen är inte klar än.")) }
        guard ReadingClient.hasKey else { return .failure(.init(text: "Ingen nyckel på den här enheten.")) }
        guard readingOn else { return .failure(.init(text: "Läsningen är avstängd.")) }
        if !sentLoaded { await reloadSent() }
        let facts = ReadingFacts.bundled
        let ceiling = store.data.settings.readingCeilingSEK
        let estimate = facts.expectedKronor(pages: 2)
        if SentLine.wouldPass(spent: SentLine.monthKronor(sent, now: Date()), adding: estimate, ceiling: ceiling) {
            return .failure(.init(text: "Månadens tak på \(Sv.kronor(ceiling)) är nått."))
        }
        var line = SentLine(at: Date(), paperTitle: "Hudfoton", pages: 2, model: ReadingPrompt.model, bytes: old.count + new.count, masked: 0, inputTokens: 0, outputTokens: 0,
                            kronor: estimate, device: store.deviceName, personID: person, paperID: "", done: false, sentAnyway: false)
        logSent(line)
        let reply = await ReadingClient.compareSkin(old: old, new: new, oldDay: oldDay, newDay: newDay)
        line.inputTokens = reply.usage.input; line.outputTokens = reply.usage.output
        line.kronor = facts.kronor(input: reply.usage.input, output: reply.usage.output)
        line.done = true
        logSent(line)
        return reply.result
    }

    /// One meal photo to Claude, logged in "Vad har lämnat enheten" (1 picture, nothing masked). `plan` = the person's own plan lines (may be empty).
    func readPlate(jpeg: Data, plan: [String], person: String) async -> Result<PlateReply, ReadingClient.Problem> {
        guard let store else { return .failure(.init(text: "Läsningen är inte klar än.")) }
        guard ReadingClient.hasKey else { return .failure(.init(text: "Ingen nyckel på den här enheten.")) }
        guard readingOn else { return .failure(.init(text: "Läsningen är avstängd.")) }
        if !sentLoaded { await reloadSent() }
        let facts = ReadingFacts.bundled
        let ceiling = store.data.settings.readingCeilingSEK
        let estimate = facts.expectedKronor(pages: 1)
        if SentLine.wouldPass(spent: SentLine.monthKronor(sent, now: Date()), adding: estimate, ceiling: ceiling) {
            return .failure(.init(text: "Månadens tak på \(Sv.kronor(ceiling)) är nått."))
        }
        var line = SentLine(at: Date(), paperTitle: "Måltidsfoto", pages: 1, model: ReadingPrompt.model, bytes: jpeg.count, masked: 0, inputTokens: 0, outputTokens: 0,
                            kronor: estimate, device: store.deviceName, personID: person, paperID: "", done: false, sentAnyway: false)
        logSent(line)
        let reply = await ReadingClient.readPlate(jpeg: jpeg, plan: plan)
        line.inputTokens = reply.usage.input; line.outputTokens = reply.usage.output
        line.kronor = facts.kronor(input: reply.usage.input, output: reply.usage.output)
        line.done = true
        logSent(line)
        return reply.result
    }

    private func wait(_ p: Paper, _ why: String) {
        var w = p; w.status = .waiting; w.failure = why
        store?.put(w, in: \.papers, action: "väntar")
    }
    private func fail(_ id: String, _ why: String, base: Paper? = nil) {
        guard let store, store.data.paper(id) != nil, var p = base ?? store.data.paper(id) else { return }
        p.status = .failed; p.failure = why
        store.put(p, in: \.papers, action: "kunde inte läsas")
    }

    // MARK: What has left the device (one file per device and month, next to the data file)

    private var sentFolder: URL? { store.map { $0.home.appendingPathComponent("Skickat") } }

    /// Appends one line (coordinated: another device may write the same folder) and shows it at once.
    private func logSent(_ line: SentLine) {
        if let i = sent.firstIndex(where: { $0.id == line.id }) { sent[i] = line } else { sent.insert(line, at: 0) }
        guard let dir = sentFolder, let bytes = try? JSONEncoder.line.encode(line) else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(SentLine.fileName(device: line.device, at: line.at))
        let row = bytes + Data("\n".utf8)
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &err) { u in
            if let h = try? FileHandle(forWritingTo: u) {
                defer { try? h.close() }
                _ = try? h.seekToEnd(); try? h.write(contentsOf: row)
            } else { try? row.write(to: u, options: .withoutOverwriting) }
        }
    }

    /// Every device's lines, newest first (the other devices' files arrive through iCloud).
    func loadSent() { Task { await reloadSent() } }

    func reloadSent() async {
        guard let dir = sentFolder else { return }
        let fromDisk = await Task.detached(priority: .utility) { () -> [SentLine] in
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            var out: [SentLine] = []
            for f in files where f.pathExtension == "jsonl" {
                try? FileManager.default.startDownloadingUbiquitousItem(at: f)
                var text: String?
                var err: NSError?
                NSFileCoordinator().coordinate(readingItemAt: f, options: [], error: &err) { text = try? String(contentsOf: $0, encoding: .utf8) }
                guard let text else { continue }
                out += text.split(separator: "\n").compactMap { try? JSONDecoder.app.decode(SentLine.self, from: Data($0.utf8)) }
            }
            return out
        }.value
        // Lines written here meanwhile stay (a "skickas" line must keep counting against the ceiling).
        sent = SentLine.deduplicated(fromDisk + sent)
        sentLoaded = true
    }

    /// An erased person's lines leave the list on this device too (the files are cleaned by the erase).
    func forget(personID: String, papers: [Paper]) {
        sent.removeAll { SentLine.belongs($0, to: personID, papers: papers) }
    }

    // MARK: The private accuracy count (this device only)

    /// A person changed a value the reader suggested. Counted once per value.
    func noteCorrection(_ recordID: String) {
        guard !correctedIDs.contains(recordID) else { return }
        correctedIDs.append(recordID)
        defaults?.set(correctedIDs, forKey: Keys.corrected)
    }
    func noteConfirmed(_ n: Int) {
        confirmedCount += n
        defaults?.set(confirmedCount, forKey: Keys.confirmed)
    }
}

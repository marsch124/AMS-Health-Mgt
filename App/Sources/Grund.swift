import SwiftUI
import HealthCore
import UniformTypeIdentifiers

// Shared pieces of the Settings lane: erasing one person everywhere, building the encrypted export, small helpers.

enum Grund {
    private static let stampFormat: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Europe/Stockholm"); return f
    }()
    /// "2026-11-30 14:05" — dates are shown as the papers print them.
    static func when(_ d: Date) -> String { stampFormat.string(from: d) }
    /// The part colours used for Settings headings.
    static func module(_ key: String) -> Module { Modules.module(key) }
}

/// The sealed export as a file the system "save" panel can write.
struct SealedDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct EraseResult {
    var logLines = 0
    var copiesCleaned = 0
    var filesRemoved = 0
    /// Safety copies that could not be read (a newer format) and so were left as they are.
    var copiesLeft = 0
    var seriesFiles = 0
    var sentLines = 0
    var garminKey = false
}

struct ExportResult {
    var data: Data
    var papers: Int
    /// Papers whose file was not on this device (iCloud had not downloaded it), so they are not in the export.
    var missing: [String]
}

/// File work for erasing that is safe next to another device: read and write inside ONE coordinated write, and
/// write only when a line was really removed (never a blind replace of a file someone may be appending to).
enum GrundFiles {
    /// Applies `cut` to a text file; returns how many lines went (0 = the file was not touched).
    static func rewrite(_ f: URL, _ cut: (String) -> (text: String, removed: Int)?) -> Int {
        var removed = 0
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: f, options: .forMerging, error: &err) { u in
            guard let text = try? String(contentsOf: u, encoding: .utf8), let out = cut(text), out.removed > 0 else { return }
            if (try? Data(out.text.utf8).write(to: u, options: .atomic)) != nil { removed = out.removed }
        }
        return removed
    }

    static func read(_ u: URL) -> Data? {
        var out: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: u, options: [], error: &err) { out = try? Data(contentsOf: $0) }
        return out
    }

    static func list(_ dir: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Every file under a folder (also iCloud stand-ins), for the count on the confirmation page.
    static func countFiles(_ dir: URL) -> Int {
        guard let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.isDirectoryKey]) else { return 0 }
        var n = 0
        for case let u as URL in e where (try? u.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory != true && u.lastPathComponent != ".DS_Store" { n += 1 }
        return n
    }
}

extension Store {
    var sentURL: URL { home.appendingPathComponent("Skickat") }

    /// The person's folder in every papers root — only when no other living person has a folder of the same name,
    /// and never the shared "Vi två" folder.
    private func eraseFolders(_ id: String) -> [URL] {
        guard let name = data.people.first(where: { $0.id == id })?.name, !name.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let folder = PapersFolder.safe(name)
        guard folder != PapersFolder.safe("Vi två"), folder != "Namnlös", !data.livePeople.contains(where: { $0.id != id && PapersFolder.safe($0.name) == folder }) else { return [] }
        // Only ever a folder directly inside a papers root — never a root itself or anything above it.
        return zip(papers.personFolders(named: name), papers.searchRoots).filter { PapersFolder.isDirectChild($0.0, of: $0.1) }.map(\.0)
    }

    /// The things a person's erase reaches, counted now: the numbers on the confirmation page.
    func eraseCounts(for personID: String) async -> Erase.Places {
        let dir = copiesURL, sentDir = sentURL, folders = eraseFolders(personID), before = data.papers
        let hudDir = home.appendingPathComponent("Hudfoton").appendingPathComponent(personID)
        let kostDir = home.appendingPathComponent("Kostfoton").appendingPathComponent(personID)
        let series = SeriesFolder(home: home).files(of: personID).count
        let garmin = GarminKeys.isSaved(person: personID)
        let lines = await Task.detached { [self] in Erase.logLines(self.readLog(limit: .max), personID: personID) }.value
        return await Task.detached { () -> Erase.Places in
            let copies = GrundFiles.list(dir).filter { u in
                u.pathExtension == "json" && ((try? Data(contentsOf: u)).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) }).map { Erase.recordCount($0, personID: personID) > 0 } == true
            }.count
            var sent = 0
            for f in GrundFiles.list(sentDir) where f.pathExtension == "jsonl" {
                guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
                sent += SentLine.without(personID, papers: before, in: text)?.removed ?? 0
            }
            let files = folders.reduce(0) { $0 + GrundFiles.countFiles($1) } + GrundFiles.countFiles(hudDir) + GrundFiles.countFiles(kostDir)   // skin photos count inside folderFiles
            return Erase.Places(logLines: lines, safetyCopies: copies, folderFiles: files, seriesFiles: series, sentLines: sent, garminKey: garmin)
        }.value
    }

    /// Radera en persons uppgifter överallt: records, the saved versions in the log, safety copies, original papers
    /// (the whole folder, in every root), device series, the lines in "Vad har lämnat enheten" and the Garmin key here.
    /// No "Före radering" copy is made — it would keep the data.
    func erasePerson(_ id: String) async -> EraseResult {
        var r = EraseResult()
        // Read everything that names the person BEFORE the records are blanked: old sent lines are matched by the paper's id or title.
        let before = data.papers
        let folders = eraseFolders(id)
        let fileURLs = Erase.paperFiles(data, personID: id).flatMap { rel in papers.roots.map { $0.appendingPathComponent(rel) } }
        let sentDir = sentURL
        let hudDir = home.appendingPathComponent("Hudfoton").appendingPathComponent(id)
        let kostDir = home.appendingPathComponent("Kostfoton").appendingPathComponent(id)
        r.sentLines = await Task.detached { () -> Int in
            GrundFiles.list(sentDir).filter { $0.pathExtension == "jsonl" }.reduce(0) { n, f in n + GrundFiles.rewrite(f) { SentLine.without(id, papers: before, in: $0) } }
        }.value
        ImportEngine.shared.forget(personID: id, papers: before)

        applyErasure(Erase.blanked(data, personID: id))
        if device.activePersonID == id { device.activePersonID = data.livePeople.first?.id ?? "" }
        if device.operatorID == id { device.operatorID = data.livePeople.first?.id ?? "" }

        r.garminKey = GarminKeys.isSaved(person: id)
        GarminKeys.remove(person: id)
        r.seriesFiles = SeriesFolder(home: home).remove(person: id)
        EnheterHub.shared.reload()

        let logDir = logURL, copiesDir = copiesURL
        let files = await Task.detached { () -> EraseResult in
            var r = EraseResult()
            let fm = FileManager.default
            for f in GrundFiles.list(logDir) where f.pathExtension == "jsonl" {
                r.logLines += GrundFiles.rewrite(f) { let cut = Erase.filterLog($0, personID: id); return cut.removed > 0 ? cut : nil }
            }
            for f in GrundFiles.list(copiesDir) where f.pathExtension == "json" {
                var err: NSError?
                NSFileCoordinator().coordinate(writingItemAt: f, options: .forMerging, error: &err) { u in
                    guard let raw = try? Data(contentsOf: u) else { return }
                    guard let d = try? JSONDecoder.app.decode(AppData.self, from: raw) else { r.copiesLeft += 1; return }
                    guard Erase.recordCount(d, personID: id) > 0 else { return }
                    if let out = try? JSONEncoder.app.encode(Erase.stripped(d, personID: id)), (try? out.write(to: u, options: .atomic)) != nil { r.copiesCleaned += 1 }
                }
            }
            // The papers the records point to (also in another root), then the whole person folder with any file no record points to.
            for u in fileURLs where fm.fileExists(atPath: u.path) {
                var err: NSError?
                NSFileCoordinator().coordinate(writingItemAt: u, options: .forDeleting, error: &err) { url in
                    if (try? fm.removeItem(at: url)) != nil { r.filesRemoved += 1 }
                }
            }
            for dir in folders where fm.fileExists(atPath: dir.path) {
                let n = GrundFiles.countFiles(dir)
                var err: NSError?
                NSFileCoordinator().coordinate(writingItemAt: dir, options: .forDeleting, error: &err) { url in
                    if (try? fm.removeItem(at: url)) != nil { r.filesRemoved += n }
                }
            }
            // 1.1 Hud: the person's skin photos (Hudfoton/<personID>) — never left behind, counted with the other files.
            if fm.fileExists(atPath: hudDir.path) {
                let n = GrundFiles.countFiles(hudDir)
                var err: NSError?
                NSFileCoordinator().coordinate(writingItemAt: hudDir, options: .forDeleting, error: &err) { url in
                    if (try? fm.removeItem(at: url)) != nil { r.filesRemoved += n }
                }
            }
            // 1.2 Kost: the person's meal photos (Kostfoton/<personID>).
            if fm.fileExists(atPath: kostDir.path) {
                let n = GrundFiles.countFiles(kostDir)
                var err: NSError?
                NSFileCoordinator().coordinate(writingItemAt: kostDir, options: .forDeleting, error: &err) { url in
                    if (try? fm.removeItem(at: url)) != nil { r.filesRemoved += n }
                }
            }
            for u in fileURLs {
                let dir = u.deletingLastPathComponent()
                if fm.fileExists(atPath: dir.path), ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? ["x"]).filter({ !$0.hasPrefix(".") }).isEmpty { try? fm.removeItem(at: dir) }
            }
            return r
        }.value
        r.logLines = files.logLines; r.copiesCleaned = files.copiesCleaned; r.copiesLeft = files.copiesLeft; r.filesRemoved = files.filesRemoved
        refreshCopies()
        return r
    }

    /// Everything in one sealed file: health.json, the change log, the device series, "Vad har lämnat enheten" and the
    /// original papers. Written entry by entry into one buffer (no second copy of every file), then sealed.
    func buildExport(passphrase: String) async throws -> ExportResult {
        let json = try JSONEncoder.app.encode(data)
        let paperList = data.papers.filter { !$0.isRemoved && !$0.file.isEmpty }
        let paperFiles = paperList.map { ($0.file, papers.url(of: $0) ?? papers.root.appendingPathComponent($0.file)) }
        let folders: [(String, URL)] = [("logg/", logURL), ("serier/", home.appendingPathComponent("Serier")), ("skickat/", sentURL)]
        return try await Task.detached {
            let fm = FileManager.default
            var pack = Export.Packer()
            pack.add(path: "health.json", data: json)
            for (prefix, dir) in folders {
                for f in GrundFiles.list(dir) where ["jsonl", "json"].contains(f.pathExtension) && !f.lastPathComponent.hasPrefix(".") {
                    if let d = GrundFiles.read(f) { pack.add(path: prefix + f.lastPathComponent, data: d) }
                }
            }
            var missing: [String] = []
            var added = 0
            for (rel, url) in paperFiles {
                try? fm.startDownloadingUbiquitousItem(at: url)
                if let bytes = GrundFiles.read(url) { pack.add(path: "original/" + rel, data: bytes); added += 1 } else { missing.append(rel) }
            }
            let sealed = try Export.seal(pack.data, passphrase: passphrase)
            return ExportResult(data: sealed, papers: added, missing: missing)
        }.value
    }
}

/// Section header for Settings: the part's colour.
struct SettingsHeader: View {
    let text: String
    let part: String
    var body: some View { PartHeading(text: text, module: Modules.module(part)) }
}

// MARK: - Årligt bevis (1.0)

extension Store {
    /// The yearly proof: a fresh safety copy read back post for post (`proveRestore`), then every original paper read
    /// from the folder and compared with the fingerprint taken when it was filed. Reading happens off the main thread.
    /// A paper iCloud has not fetched to this device is asked for, and counted as "not fetched" — never as missing.
    func runYearlyProof() async -> ProofReport {
        let copyOK = proveRestore()
        let records = data.counts.values.reduce(0, +)
        let list = data.papers.filter { !$0.isRemoved && !$0.file.isEmpty }
            .map { (title: $0.title.isEmpty ? $0.originalName : $0.title, sha: $0.sha256, url: papers.url(of: $0) ?? papers.root.appendingPathComponent($0.file)) }
        let day = Day.today
        let report = await Task.detached { () -> ProofReport in
            var r = ProofReport(day: day, copyReadBack: copyOK, records: records, papers: list.count)
            let fm = FileManager.default
            for p in list {
                let stand = p.url.deletingLastPathComponent().appendingPathComponent("." + p.url.lastPathComponent + ".icloud")
                let here = fm.fileExists(atPath: p.url.path)
                let inCloudOnly = !here && fm.fileExists(atPath: stand.path)
                if inCloudOnly { try? fm.startDownloadingUbiquitousItem(at: p.url) }
                let actual = here ? GrundFiles.read(p.url).map(PapersFolder.sha256) : nil
                switch ProofRules.paperState(expected: p.sha, actual: actual, notDownloaded: inCloudOnly) {
                case .same: r.same += 1
                case .present: r.present += 1
                case .notDownloaded: r.notDownloaded.append(p.title)
                case .changed: r.changed.append(p.title)
                case .missing: r.missing.append(p.title)
                }
            }
            return r
        }.value
        updateSettings { $0.lastRestoreProofNote = ProofRules.note(report) }
        logProof(report)
        return report
    }
}

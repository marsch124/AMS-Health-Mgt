import Foundation
import HealthCore
import CryptoKit

/// Where the original papers live as plain files — a folder the person picks once per device in iCloud Drive
/// (somewhere in their own Documents tree), with one subfolder per person, so
/// every paper opens in the Files app without this app. Until a folder is picked they go to "Original" in the
/// app's own iCloud folder. The lock does NOT protect this folder: anyone at an unlocked device can open it.
@MainActor
final class PapersFolder: ObservableObject {
    @Published private(set) var chosen: URL?
    private let fallback: URL
    private let defaults: UserDefaults
    private static let key = "papersFolderBookmark"

    init(fallback: URL, defaults: UserDefaults, isTestRun: Bool) {
        self.fallback = fallback
        self.defaults = defaults
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        guard !isTestRun, let mark = defaults.data(forKey: Self.key) else { return }
        var stale = false
        #if os(macOS)
        let url = try? URL(resolvingBookmarkData: mark, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale)
        #else
        let url = try? URL(resolvingBookmarkData: mark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        #endif
        if let url, url.startAccessingSecurityScopedResource() || FileManager.default.isReadableFile(atPath: url.path) {
            chosen = url
            if stale { remember(url) }
        }
    }

    /// The folder in use right now.
    var root: URL { chosen ?? fallback }
    var isChosen: Bool { chosen != nil }
    /// The folder as words for Settings ("iCloud Drive › Documents › Hälsa › …").
    var shownPath: String {
        guard let chosen else { return "Appens egen mapp i iCloud (inte vald än)" }
        let parts = chosen.pathComponents
        if let i = parts.firstIndex(of: "com~apple~CloudDocs") { return (["iCloud Drive"] + parts[(i + 1)...]).joined(separator: " › ") }
        return parts.suffix(4).joined(separator: " › ")
    }

    /// What happened to the papers when a new folder was chosen: nothing is skipped or lost in silence.
    struct MoveReport {
        var moved = 0
        /// A file that met a file of the same name got a free name: `Paper.file` must follow (old → new, relative paths).
        var renamed: [(from: String, to: String)] = []
        /// A file that did not move, and why (it stays where it was and is still found there).
        var failed: [(file: String, why: String)] = []
    }

    /// Called with the folder the person picked. Papers already in the old place are moved along — coordinated, never
    /// over another file (a clash gets a free name), and everything that did not move is reported (W2).
    func choose(_ url: URL) -> MoveReport {
        let old = root
        _ = url.startAccessingSecurityScopedResource()
        remember(url)
        chosen = url
        var report = MoveReport()
        guard old.standardizedFileURL != url.standardizedFileURL else { return report }
        let fm = FileManager.default
        for top in (try? fm.contentsOfDirectory(at: old, includingPropertiesForKeys: nil)) ?? [] {
            if (try? top.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                for f in (try? fm.contentsOfDirectory(at: top, includingPropertiesForKeys: nil)) ?? [] {
                    move(f, folder: top.lastPathComponent, into: url, report: &report)
                }
            } else {
                move(top, folder: "", into: url, report: &report)
            }
        }
        return report
    }

    private func move(_ f: URL, folder: String, into newRoot: URL, report: inout MoveReport) {
        let fm = FileManager.default
        var name = f.lastPathComponent
        // iCloud's stand-in for a file that is not on this device: it cannot be moved yet; ask for it.
        if name.hasPrefix("."), name.hasSuffix(".icloud") {
            name = String(name.dropFirst().dropLast(7))
            try? fm.startDownloadingUbiquitousItem(at: f.deletingLastPathComponent().appendingPathComponent(name))
            report.failed.append((Self.join(folder, name), "finns inte på den här enheten än (iCloud har inte hämtat den)"))
            return
        }
        if name.hasPrefix(".") { return }
        let rel = Self.join(folder, name)
        let dir = folder.isEmpty ? newRoot : newRoot.appendingPathComponent(folder)
        do { try fm.createDirectory(at: dir, withIntermediateDirectories: true) } catch {
            report.failed.append((rel, "mappen gick inte att skapa")); return
        }
        let target = Self.freeName(in: dir, wanted: name, tail: nil)
        var err: NSError?
        var problem: String?
        let c = NSFileCoordinator()
        c.coordinate(writingItemAt: f, options: .forMoving, writingItemAt: target, options: .forReplacing, error: &err) { from, to in
            do {
                guard !fm.fileExists(atPath: to.path) else { problem = "en annan fil har samma namn"; return }
                try fm.moveItem(at: from, to: to)
                c.item(at: from, didMoveTo: to)
            } catch { problem = "flytten misslyckades" }
        }
        if err != nil && problem == nil { problem = "filen var upptagen" }
        if let problem { report.failed.append((rel, problem)); return }
        report.moved += 1
        if target.lastPathComponent != name { report.renamed.append((rel, Self.join(folder, target.lastPathComponent))) }
    }

    private static func join(_ folder: String, _ name: String) -> String { folder.isEmpty ? name : folder + "/" + name }

    /// "name.pdf", else "name a1b2.pdf", else "name a1b2 2.pdf" … — the first name nothing (and no iCloud stand-in) uses yet.
    static func freeName(in dir: URL, wanted: String, tail: String?) -> URL {
        let fm = FileManager.default
        let ext = (wanted as NSString).pathExtension
        let base = (wanted as NSString).deletingPathExtension
        func taken(_ n: String) -> Bool {
            fm.fileExists(atPath: dir.appendingPathComponent(n).path) || fm.fileExists(atPath: dir.appendingPathComponent("." + n + ".icloud").path)
        }
        func named(_ b: String) -> String { ext.isEmpty ? b : b + "." + ext }
        if !taken(wanted) { return dir.appendingPathComponent(wanted) }
        let stem = tail.map { base + " " + $0 } ?? base
        if tail != nil, !taken(named(stem)) { return dir.appendingPathComponent(named(stem)) }
        var i = 2
        while taken(named(stem + " \(i)")) { i += 1 }
        return dir.appendingPathComponent(named(stem + " \(i)"))
    }

    /// Every place originals can be: the chosen folder first, then the app's own "Original" folder.
    var roots: [URL] {
        guard let chosen, chosen.standardizedFileURL != fallback.standardizedFileURL else { return [fallback] }
        return [chosen, fallback]
    }

    /// One person's folder in every root ("Erik Testsson"), for erasing everything in it.
    /// The roots `personFolders` looks in, in the same order.
    var searchRoots: [URL] { roots }
    func personFolders(named personName: String) -> [URL] {
        roots.map { $0.appendingPathComponent(Self.safe(personName.isEmpty ? "Vi två" : personName)) }
    }

    private func remember(_ url: URL) {
        #if os(macOS)
        let mark = try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
        #else
        let mark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        #endif
        if let mark { defaults.set(mark, forKey: Self.key) }
    }

    /// The file of a paper, or nil when the paper has no file. Looks in the chosen folder, then in "Original" (W2):
    /// a paper another device filed in the fallback folder is still found here.
    func url(of paper: Paper) -> URL? {
        guard !paper.file.isEmpty else { return nil }
        let fm = FileManager.default
        for r in roots {
            let u = r.appendingPathComponent(paper.file)
            let stand = u.deletingLastPathComponent().appendingPathComponent("." + u.lastPathComponent + ".icloud")
            if fm.fileExists(atPath: u.path) || fm.fileExists(atPath: stand.path) { return u }
        }
        return root.appendingPathComponent(paper.file)
    }

    /// Copies a file in and returns its place inside the folder ("Erik Testsson/2026-11-30 Labbsvar a1b2.pdf").
    /// The name never carries a health word beyond the title the person sees anyway; a clash gets a short tail.
    func add(_ bytes: Data, personName: String, day: String, title: String, ext: String) -> String? {
        let fm = FileManager.default
        let folder = Self.safe(personName.isEmpty ? "Vi två" : personName)
        let dir = root.appendingPathComponent(folder)
        do { try fm.createDirectory(at: dir, withIntermediateDirectories: true) } catch { return nil }
        let base = [day, Self.safe(title.isEmpty ? "Dokument" : title)].filter { !$0.isEmpty }.joined(separator: " ")
        let tail = String(Self.sha256(bytes).prefix(4))
        // W3: a clash takes the next free name, and the write itself refuses to replace a file that appeared meanwhile.
        for _ in 0..<20 {
            let target = Self.freeName(in: dir, wanted: base + "." + ext, tail: tail)
            var err: NSError?
            var ok = false
            NSFileCoordinator().coordinate(writingItemAt: target, options: [], error: &err) { url in
                ok = (try? bytes.write(to: url, options: .withoutOverwriting)) != nil
            }
            if ok { return folder + "/" + target.lastPathComponent }
            if !fm.fileExists(atPath: target.path) { return nil }   // a real write error, not a clash
        }
        return nil
    }

    /// The bytes of a paper's file (asks iCloud for it first when it is not on this device).
    func read(_ paper: Paper) -> Data? {
        guard !paper.file.isEmpty else { return nil }
        for r in roots {
            let url = r.appendingPathComponent(paper.file)
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            var out: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in out = try? Data(contentsOf: u) }
            if let out { return out }
        }
        return nil
    }

    static func sha256(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
    static func safe(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t")
        var out = String(s.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces).prefix(60))
        // Never "", "." or ".." and never a hidden name: as a folder those would be the papers root itself, its
        // parent, or invisible (safety review 2, N5).
        while out.hasPrefix(".") { out.removeFirst() }
        out = out.trimmingCharacters(in: .whitespaces)
        return out.isEmpty ? "Namnlös" : out
    }
    /// True when `dir` is a folder directly INSIDE `root` — the only kind of folder an erase may ever remove.
    static func isDirectChild(_ dir: URL, of root: URL) -> Bool {
        let d = dir.standardizedFileURL, r = root.standardizedFileURL
        return d != r && d.deletingLastPathComponent() == r && !d.lastPathComponent.hasPrefix(".") && d.lastPathComponent != ".."
    }
}

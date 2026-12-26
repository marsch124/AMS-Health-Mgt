import Foundation
import SwiftUI
import HealthCore

/// Everything the app knows, and the only thing allowed to touch disk.
/// One file in the app's iCloud folder (iPhone, iPad and Mac read the same one), merged per record before
/// every write, a safety copy each day (60 kept, each read back before it counts), every change written to
/// a log with its before and after — the pattern proven in AMS FermentLog and AMS Shopping Companion.
/// The original papers are plain files in the papers folder (see `PapersFolder`).
@MainActor
final class Store: ObservableObject {
    @Published private(set) var data = AppData()
    @Published var syncPlace = "Den här enheten"
    @Published private(set) var lastSynced: Date?
    @Published private(set) var safetyCopies: [URL] = []
    /// Copies iCloud had set aside (two devices wrote at the same moment) that this device merged in.
    @Published private(set) var conflictsMerged = 0
    /// The one short message at the bottom of the screen; gone by itself after four seconds.
    @Published var toast: Toast?
    private var toastWork: Task<Void, Never>?
    /// What iCloud says about the shared file right now.
    @Published private(set) var cloudState = ""
    @Published private(set) var syncing = false
    /// Why the last save did not go through; nil once a save works again.
    @Published private(set) var saveProblem: String?
    /// This device's own settings (who uses it, which person is shown, day or night). Never synced.
    @Published var device: DeviceSettings { didSet { if device != oldValue { device.save(to: defaults) } } }
    /// Why reminders of a kind could not be changed the last time (kind → the system's words); a kind goes when it works again.
    @Published var reminderProblems: [String: String] = [:]
    /// The one line for the pages that have reminders; nil when all is well.
    var reminderProblem: String? {
        reminderLine(reminderProblems)
    }
    /// The same for the medicine pages: only what concerns the medicine reminders.
    var medicineReminderProblem: String? {
        reminderLine(reminderProblems.filter { $0.key == LakemedelRules.identifierPrefix || $0.key == "account" })
    }
    private func reminderLine(_ problems: [String: String]) -> String? {
        problems.sorted { $0.key < $1.key }.first.map { "Den senaste ändringen av påminnelserna gick inte igenom: \($0.value) Appen försöker igen nästa gång den öppnas." }
    }
    /// A newer version of the app saved the shared file. This older one does not write it.
    var needsUpdate: Bool { data.format > AppData.currentFormat }

    let isTestRun: Bool
    /// The app's own folder (in iCloud when iCloud Drive is on).
    let home: URL
    let papers: PapersFolder
    private let dataURL: URL
    /// This device's own full copy, outside iCloud. Read first at every start and written at every save, so the app
    /// works offline even when iCloud has moved the shared file off the device — and so nothing typed while the
    /// shared file could not be reached is ever lost.
    private let localURL: URL
    let copiesURL: URL
    let logURL: URL
    let defaults: UserDefaults
    /// Made with the watcher as its presenter, so the app does not wake itself up with its own writes.
    private lazy var coordinator = NSFileCoordinator(filePresenter: watcher)
    private var saveWork: Task<Void, Never>?
    private var watcher: FileWatcher?

    /// Where the shared file stands. Nothing is ever written to it before it has been read (or is known not to exist).
    enum FileState: Equatable {
        /// Read, or known not to exist: the app works normally.
        case ready
        /// iCloud has not said yet whether a file exists. Shown as "Letar efter era uppgifter i iCloud …".
        case looking
        /// The file exists but cannot be read right now (not downloaded, device offline, locked).
        case waiting
        /// The file was read but is damaged. Its bytes are parked under Säkerhetskopior; a person decides what happens.
        case damaged
    }
    @Published private(set) var fileState: FileState = .ready
    /// True once the shared file has been read or is known not to exist. Until then saves go to this device only.
    private var sharedLoaded = false
    /// Changes that are on this device but not yet in the shared file.
    @Published private(set) var waitingToShare = false
    private var startedLooking = Date()

    static let containerID = "iCloud.com.schabbauer.AMSHealthMgt"
    static let fileName = "health.json"

    /// `root` + `local` + `drillDefaults` are for the store drill (StoreDrill.swift): a "device" with its own local
    /// folder and its own settings, working on a shared folder that is an ordinary folder.
    init(root: URL? = nil, local: URL? = nil, drillDefaults: UserDefaults? = nil) {
        let args = ProcessInfo.processInfo.arguments
        isTestRun = args.contains("-uiTesting") && drillDefaults == nil
        let d = drillDefaults ?? (isTestRun ? (UserDefaults(suiteName: "AMSHealthMgt-UITest") ?? .standard) : .standard)
        if isTestRun { d.removePersistentDomain(forName: "AMSHealthMgt-UITest") }
        defaults = d
        device = DeviceSettings.load(from: d)
        home = root ?? Store.defaultRoot(freshForTests: isTestRun)
        let fm = FileManager.default
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
        dataURL = home.appendingPathComponent(Store.fileName)
        let localDir = local ?? ((isTestRun || root != nil) ? home : Store.localRoot())
        try? fm.createDirectory(at: localDir, withIntermediateDirectories: true)
        localURL = localDir.appendingPathComponent("health-local.json")
        copiesURL = home.appendingPathComponent("Säkerhetskopior")
        logURL = home.appendingPathComponent("Logg")
        try? fm.createDirectory(at: copiesURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: logURL, withIntermediateDirectories: true)
        papers = PapersFolder(fallback: home.appendingPathComponent("Original"), defaults: d, isTestRun: isTestRun)
        // Live updates: another device's save shows up here by itself. (Not for tests and not for a given root.)
        if !isTestRun && root == nil {
            watcher = FileWatcher(url: dataURL) { [weak self] in Task { @MainActor in self?.load() } }
        }
        // 1. What this device itself last knew — also everything typed while iCloud was off or out of reach.
        //    But only for the SAME Apple account: after a change of account the old copy is set aside, never merged
        //    into someone else's iCloud.
        if !isTestRun {
            let account = Store.accountMark()
            let last = d.string(forKey: "accountMark")
            if let account, let last, account != last {
                for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where fm.fileExists(atPath: url.path) && url != dataURL {
                    try? fm.moveItem(at: url, to: localDir.appendingPathComponent("Från ett annat iCloud-konto " + Store.stamp() + " " + url.lastPathComponent))
                }
                accountChanged = true
                d.set(true, forKey: AllNotices.oldAccountKey)   // remembered at once, also when the app stops before it has cleared them
            } else {
                for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where url != dataURL {
                    if let raw = try? Data(contentsOf: url), let own = try? JSONDecoder.app.decode(AppData.self, from: raw) { data = AppData.merged(data, own) }
                }
            }
            if let account { d.set(account, forKey: "accountMark") }
        }
        // 2. The shared file.
        load()
        // Tests and guide pictures: invented people and values (HealthCore's Sample).
        if isTestRun && args.contains("-sample") { data = AppData.sample }
        // Pictures and tests: the yearly proof is "just done" in the sample, so the Today strip stays as it was;
        // "-proofDue" makes the line show (last proved 400 days ago).
        if isTestRun && args.contains("-sample") {
            data.settings.lastRestoreProofAt = args.contains("-proofDue") ? Date().addingTimeInterval(-400 * 86_400) : Date()
        }
        // Pictures: "-vaccinTodo" blanks the product of the four newest sample doses, so "Att göra klart" has rows.
        if isTestRun && args.contains("-vaccinTodo") {
            for id in data.doses.filter(\.given).sorted(by: { $0.day > $1.day }).prefix(4).map(\.id) {
                if let i = data.doses.firstIndex(where: { $0.id == id }) { data.doses[i].product = "" }
            }
        }
        if isTestRun && args.contains("-needsUpdate") { data.format = AppData.currentFormat + 1 }
        if isTestRun && args.contains("-saveProblem") { saveProblem = "Filen kunde inte skrivas." }
        if isTestRun && args.contains("-waitingForCloud") { fileState = .waiting; sharedLoaded = false }
        checkPeopleOnThisDevice()
    }

    /// The person shown and the person using this device must exist — also after another device erased someone.
    private func checkPeopleOnThisDevice() {
        if device.activePersonID != DeviceSettings.both, data.person(device.activePersonID) == nil { device.activePersonID = data.livePeople.first?.id ?? "" }
        if data.person(device.operatorID) == nil { device.operatorID = data.livePeople.first?.id ?? "" }
    }

    /// A short mark of the Apple account iCloud is signed in to (nil when signed out or iCloud Drive is off).
    private static func accountMark() -> String? {
        guard let token = FileManager.default.ubiquityIdentityToken,
              let bytes = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false) else { return nil }
        return String(PapersFolder.sha256(bytes).prefix(16))
    }
    /// True when this device was last used with another Apple account: its old local copy was set aside.
    private(set) var accountChanged = false

    /// This device's own folder, outside iCloud.
    private static func localRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMSHealthMgt")
    }

    private static func defaultRoot(freshForTests: Bool) -> URL {
        let fm = FileManager.default
        if freshForTests { return fm.temporaryDirectory.appendingPathComponent("AMSHealthMgt-UITest-\(UUID().uuidString)") }
        if let cloud = fm.url(forUbiquityContainerIdentifier: containerID) {
            // Not in the visible "Documents" part: the records file is the app's own; the papers are what Files shows.
            let dir = cloud.appendingPathComponent("Data")
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        return localRoot()
    }

    // MARK: Load & save

    /// What a look at the shared file can find.
    private enum Found { case read(AppData), damaged(Data), unreadable, absent }

    /// True when the shared file is on this device in its newest version (or we are not in iCloud at all).
    /// When it is not, iCloud is asked to fetch it and the app does NOT wait on the main thread for that.
    private var sharedIsLocal: Bool {
        guard inCloud else { return true }
        guard let v = try? dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let status = v.ubiquitousItemDownloadingStatus else { return true }
        return status == .current
    }

    private func readShared() -> Found {
        let fm = FileManager.default
        if inCloud { try? fm.startDownloadingUbiquitousItem(at: dataURL) }
        let standIn = dataURL.deletingLastPathComponent().appendingPathComponent("." + dataURL.lastPathComponent + ".icloud")
        let here = fm.fileExists(atPath: dataURL.path)
        if !here {
            // Not on this device. In iCloud (an old-style stand-in file, or iCloud's own list says so)? Then: wait.
            return (inCloud && (fm.fileExists(atPath: standIn.path) || watcher?.cloudHasFile == true)) ? .unreadable : .absent
        }
        // There, but iCloud still has to fetch the content: come back when it has (the watcher calls load again).
        guard sharedIsLocal else { return .unreadable }
        var found = Found.unreadable
        var err: NSError?
        coordinator.coordinate(readingItemAt: dataURL, options: [.withoutChanges], error: &err) { url in
            guard let raw = try? Data(contentsOf: url) else { return }
            if raw.isEmpty { found = .absent; return }
            if let d = try? JSONDecoder.app.decode(AppData.self, from: raw) { found = .read(d) } else { found = .damaged(raw) }
        }
        return err == nil ? found : .unreadable
    }

    func load() {
        switch readShared() {
        case .read(let shared):
            // Merge, never a blind replace: anything this device changed that is not saved yet stays.
            data = AppData.merged(data, shared)
            lastSynced = Date()
            let first = !sharedLoaded
            sharedLoaded = true
            fileState = .ready
            if first || waitingToShare { scheduleSave() }       // what this device held back now goes into the shared file
        case .damaged(let raw):
            // Never written over blind: its bytes are parked (once per content), and a person decides.
            park(raw)
            if !sharedLoaded { fileState = .damaged }
        case .unreadable:
            if !sharedLoaded { fileState = .waiting }
        case .absent:
            if sharedLoaded { break }
            if !inCloud || isTestRun {
                sharedLoaded = true; fileState = .ready
            } else if data.holdsNothing {
                // A device with nothing on it: "there is no file" is never decided by a timer or by iCloud's first
                // (often empty) answer. It stays "looking" until the file shows up — or the person says there is none.
                fileState = .looking
            } else if watcher?.cloudListIsKnown == true || Date().timeIntervalSince(startedLooking) > 45 {
                // This device HOLDS records and iCloud lists no file: writing them cannot destroy anything
                // (a file that turns up later is merged, and conflict copies are merged too).
                sharedLoaded = true; fileState = .ready
                scheduleSave()
            } else {
                fileState = .looking
            }
        }
        mergeConflictCopies()
        syncPlace = inCloud ? "iCloud" : "Den här enheten"
        tidy()
        checkPeopleOnThisDevice()
        refreshCopies()
        refreshCloudState()
    }

    /// The person says there is nothing from before (only offered after iCloud has had its time to answer).
    /// A save still merges with the shared file if it turns up, never writes over one it cannot read, and
    /// never writes a file that holds nothing.
    func startWithoutWaiting() {
        guard fileState == .looking else { return }
        sharedLoaded = true
        fileState = .ready
    }

    /// The shared file is damaged and the person chose to go on with what this device holds. The damaged bytes
    /// are parked under Säkerhetskopior first.
    func keepThisDevice() {
        guard fileState == .damaged else { return }
        sharedLoaded = true
        fileState = .ready
        saveNow()
    }

    /// Parks bytes that could not be read, once per content (named by their fingerprint, so they never pile up).
    private func park(_ raw: Data) {
        let url = copiesURL.appendingPathComponent("Kunde inte läsas " + PapersFolder.sha256(raw).prefix(8) + ".json")
        if !FileManager.default.fileExists(atPath: url.path) { try? raw.write(to: url, options: .atomic) }
    }

    /// Erased people stay erased; removed records lose their content after 30 days (the empty tombstone stays for good).
    private func tidy() {
        let e = DataGuard.enforceErased(data)
        let t = DataGuard.blankOldTombstones(e.data)
        if e.changed || t.changed { data = t.data; scheduleSave() }
        // Measurement series of an erased person that an old device wrote again are removed too.
        if !isTestRun { for id in data.erasedPersonIDs where !SeriesFolder(home: home).files(of: id).isEmpty { _ = SeriesFolder(home: home).remove(person: id) } }
    }

    /// One plain line for the first screen when something about saving needs saying; nil when all is well.
    var storageNotice: String? {
        switch fileState {
        case .looking: return "Letar efter era uppgifter i iCloud …"
        case .waiting: return "Väntar på iCloud: era uppgifter finns men har inte hämtats till den här enheten än. Det du ändrar sparas här och förs över så snart filen går att läsa."
        case .damaged: return "Den delade filen gick inte att läsa. Den ligger orörd under Inställningar › Säkerhetskopior. Det du ändrar sparas på den här enheten tills du har återställt en kopia."
        case .ready:
            if !inCloud && !isTestRun { return "Sparas bara på den här enheten: iCloud Drive är inte på för appen. Papper och ändringslogg från den här tiden stannar på enheten." }
            if accountChanged { return "Enheten har bytt iCloud-konto. Det som fanns på enheten från det förra kontot är undanlagt och har inte förts över." }
            if data.unreadableCount > 0 { return "\(data.unreadableCount) poster i filen gick inte att läsa. De ligger orörda kvar i filen och visas inte." }
            if waitingToShare { return "Ändringar väntar på att föras över till iCloud." }
            return nil
        }
    }

    var inCloud: Bool { dataURL.path.contains("Mobile Documents") }

    func refreshCloudState() {
        guard inCloud else { cloudState = "Inte i iCloud — slå på iCloud Drive för appen på varje enhet"; return }
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemIsUploadingKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingErrorKey, .ubiquitousItemUploadingErrorKey]
        guard let v = try? dataURL.resourceValues(forKeys: keys) else { cloudState = "Ingen delad fil än"; return }
        if let e = v.ubiquitousItemUploadingError { cloudState = "Uppladdningen misslyckades: \(e.localizedDescription)"; return }
        if let e = v.ubiquitousItemDownloadingError { cloudState = "Hämtningen misslyckades: \(e.localizedDescription)"; return }
        if v.ubiquitousItemIsDownloading == true { cloudState = "Hämtar…"; return }
        if v.ubiquitousItemIsUploading == true { cloudState = "Laddar upp…"; return }
        if let s = v.ubiquitousItemDownloadingStatus, s != .current { cloudState = "En nyare version väntar i iCloud"; return }
        if v.ubiquitousItemIsUploaded == false { cloudState = "Väntar på uppladdning"; return }
        cloudState = "Uppdaterad"
    }

    private var hasNewestVersion: Bool {
        guard inCloud, let v = try? dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey]) else { return true }
        return v.ubiquitousItemIsDownloading != true && (v.ubiquitousItemDownloadingStatus ?? .current) == .current
    }

    /// When two devices write at the same moment, iCloud keeps one write as the file and sets the other aside
    /// as a "conflict copy" nobody sees. Every copy set aside is merged in here, then cleared.
    private func mergeConflictCopies() {
        guard !isTestRun, inCloud else { return }
        let copies = NSFileVersion.unresolvedConflictVersionsOfItem(at: dataURL) ?? []
        guard !copies.isEmpty else { return }
        var merged = 0
        for v in copies {
            // A copy that cannot be read NOW (not fetched yet) stays where it is — it is another device's save.
            guard let raw = try? Data(contentsOf: v.url) else { continue }
            if let other = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                data = AppData.merged(data, other)
                merged += 1
            } else if !raw.isEmpty {
                park(raw)
            }
            v.isResolved = true
            try? v.remove()
        }
        if merged > 0 { conflictsMerged += merged; scheduleSave() }
    }

    /// Settings › Synka nu (and every return to the app): fetch the newest version, merge it in, write the result back.
    func syncNow() {
        guard !syncing else { return }
        syncing = true
        Task { [weak self] in
            guard let self else { return }
            if inCloud {
                try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
                for _ in 0..<20 where !hasNewestVersion {
                    refreshCloudState()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            saveWork?.cancel()
            load()
            saveNow()
            lastSynced = Date()
            refreshCloudState()
            syncing = false
        }
    }

    func scheduleSave() {
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes this device's own copy (always), then the shared file — merged with what is there, and never over a
    /// file that exists but could not be read.
    func saveNow() {
        data.savedAt = .stamp
        writeLocal()
        guard sharedLoaded else { waitingToShare = true; refreshCloudState(); return }
        // A file that holds nothing is never written: it could only ever replace something.
        guard !data.holdsNothing else { refreshCloudState(); return }
        // iCloud has a newer version that is not on this device yet: fetch it first, write afterwards.
        guard sharedIsLocal else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
            waitingToShare = true; retrySoon(); refreshCloudState(); return
        }
        var toWrite = data
        var err: NSError?
        var problem: String?
        var held = false
        var blocked = false
        let fm = FileManager.default
        coordinator.coordinate(writingItemAt: dataURL, options: .forMerging, error: &err) { url in
            if fm.fileExists(atPath: url.path) {
                guard let raw = try? Data(contentsOf: url) else { blocked = true; return }   // there, but not readable now
                if let onDisk = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                    toWrite = AppData.merged(onDisk, toWrite)
                } else if !raw.isEmpty {
                    // Damaged since this device last read it. Its bytes are parked first; this device holds everything
                    // from its last good read, so writing is safe.
                    park(raw)
                }
            }
            // A file a newer version saved is never written by this older one.
            guard toWrite.format <= AppData.currentFormat else { held = true; return }
            toWrite = DataGuard.enforceErased(toWrite).data
            do { try JSONEncoder.app.encode(toWrite).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen]) } catch { problem = error.localizedDescription }
        }
        if let err { problem = err.localizedDescription }
        if blocked {
            // Not a failure to tell the person about with an alarm: the change IS stored on this device.
            waitingToShare = true
            retrySoon()
            refreshCloudState()
            return
        }
        if held { data = toWrite; refreshCloudState(); return }
        if problem == nil { data = toWrite; waitingToShare = false; writeLocal(); setAsideOfflineFile() } else { waitingToShare = true; retrySoon() }
        noteSave(problem)
        dailySafetyCopy()
        refreshCloudState()
    }

    private func writeLocal() {
        guard !isTestRun, !needsUpdate, localURL != dataURL, let bytes = try? JSONEncoder.app.encode(data) else { return }
        try? bytes.write(to: localURL, options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    /// A file written while iCloud was off has now been merged into the shared file: it is kept as a named copy.
    private func setAsideOfflineFile() {
        let offline = localURL.deletingLastPathComponent().appendingPathComponent(Store.fileName)
        guard offline != dataURL, FileManager.default.fileExists(atPath: offline.path) else { return }
        try? FileManager.default.moveItem(at: offline, to: copiesURL.appendingPathComponent("Sparat utan iCloud " + Store.stamp() + ".json"))
    }

    private var retryWork: Task<Void, Never>?
    private func retrySoon() {
        retryWork?.cancel()
        retryWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self?.load()
            if self?.waitingToShare == true { self?.saveNow() }
        }
    }

    private func noteSave(_ problem: String?) {
        if isTestRun && ProcessInfo.processInfo.arguments.contains("-saveProblem") { return }
        if problem != nil, saveProblem == nil { showToast("Kunde inte föra över till iCloud. Ändringarna finns på den här enheten.") }
        if saveProblem != problem { saveProblem = problem }
    }

    // MARK: Safety copies — each one is read back before it counts

    private func dailySafetyCopy() {
        let url = copiesURL.appendingPathComponent("Daglig " + Day.today + ".json")
        guard !FileManager.default.fileExists(atPath: url.path), !data.isEmpty else { return }
        writeCopy(to: url)
    }

    @discardableResult
    func writeCopy(named: String? = nil, to target: URL? = nil) -> Bool {
        let url = target ?? copiesURL.appendingPathComponent((named ?? "Kopia") + " " + Store.stamp() + ".json")
        guard !needsUpdate else { return false }
        guard let payload = try? JSONEncoder.app.encode(data) else { return false }
        try? payload.write(to: url, options: .atomic)
        // Proved: read back, decoded, and the same number of every kind of record.
        guard let back = try? Data(contentsOf: url), let decoded = try? JSONDecoder.app.decode(AppData.self, from: back), decoded.counts == data.counts else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        pruneCopies()
        refreshCopies()
        return true
    }

    /// "2026-11-09T13.07.08" — a moment that is safe in a file name.
    static func stamp() -> String {
        Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
    }

    /// Daily copies: keep 60. Named copies ("Före återställning"): keep all.
    private func pruneCopies() {
        let all = (try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? []
        let old = all.filter { $0.lastPathComponent.hasPrefix("Daglig ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.dropFirst(60)
        for u in old { try? FileManager.default.removeItem(at: u) }
    }

    func refreshCopies() {
        safetyCopies = ((try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { (mod($0) ?? .distantPast) > (mod($1) ?? .distantPast) }
    }
    func mod(_ u: URL) -> Date? { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }

    func peek(_ url: URL) -> AppData? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) }
    }

    /// Puts everything back as it was in the copy — after keeping a copy of now. The restored records are stamped
    /// "now" so they hold on every device; what exists now but not in the copy is removed with a tombstone.
    @discardableResult
    func restore(from url: URL) -> Bool {
        guard !needsUpdate, let incoming = peek(url) else { return false }
        if !data.isEmpty, !writeCopy(named: "Före återställning") {
            showToast("Kunde inte spara en kopia av nuläget. Inget återställdes.")
            return false
        }
        let r = DataGuard.restored(copy: incoming, current: data, by: operatorName)
        data = r.data
        log(ChangeLine(by: operatorName, device: deviceName, kind: "Säkerhetskopia", recordID: url.lastPathComponent, personID: "", action: "återställd",
                       changes: ["kopia: \(url.deletingPathExtension().lastPathComponent)", "poster tillbaka: \(r.broughtBack)", "poster som kom till efter kopian och togs bort: \(r.removed)"]))
        if fileState == .damaged { sharedLoaded = true; fileState = .ready }     // the person chose what the file shall hold
        checkPeopleOnThisDevice()
        saveNow()
        showToast(r.removed > 0 ? "Återställd. \(r.removed) poster som kom till efter kopian togs bort." : "Återställd.")
        return true
    }

    /// The yearly proof: a fresh copy is written, read back byte for byte, decoded, and counted.
    func proveRestore() -> Bool {
        let url = copiesURL.appendingPathComponent("Bevis " + Store.stamp() + ".json")
        guard writeCopy(to: url), let onDisk = try? Data(contentsOf: url), let expected = try? JSONEncoder.app.encode(data),
              let back = try? JSONDecoder.app.decode(AppData.self, from: onDisk) else { return false }
        let same = onDisk == expected && back.counts == data.counts && back.unreadableCount == data.unreadableCount
        if same { updateSettings { $0.lastRestoreProofAt = .stamp } }
        return same
    }

    /// Settings › "Radera en persons uppgifter": the emptied records are newer than anything else, so a normal merge
    /// keeps them emptied — and keeps what another device saved a moment ago about someone else.
    func applyErasure(_ erased: AppData) {
        guard !needsUpdate else { return }
        data = DataGuard.enforceErased(erased).data
        checkPeopleOnThisDevice()
        saveNow()
    }

    // MARK: Records — one way in for every kind; every change goes to the log

    /// Who is at the keyboard on this device, for the log ("Erik").
    var operatorName: String { data.person(device.operatorID)?.name.components(separatedBy: " ").first ?? "Okänd" }
    var deviceName: String {
        #if os(iOS)
        return UIDevice.current.name
        #else
        return Host.current().localizedName ?? "Mac"
        #endif
    }

    /// Saves a record (new or changed): stamps it, writes the log line, saves.
    func put<T: Record>(_ record: T, in path: WritableKeyPath<AppData, [T]>, action: String? = nil) {
        guard !needsUpdate else { showToast("Uppdatera den här enheten först."); return }
        guard !DataGuard.isErased(record, in: data) else { return }      // an erased person's records are never taken back in
        var r = record
        let now = Date.stamp
        let before = data[keyPath: path].first { $0.id == r.id }
        // Someone else changed this record while it was open in a form here. This version is saved (it is what the
        // person at this device just chose), the other one is in the log as "before" and can be put back from there.
        if let before, before.meta.modifiedAt > record.meta.modifiedAt, before.meta.changedBy != operatorName || before.meta.modifiedAt.timeIntervalSince(record.meta.modifiedAt) > 1, action == nil {
            showToast("Posten ändrades på en annan enhet medan du redigerade. Din version är sparad; den andra finns i Ändringsloggen.")
        }
        r.meta.modifiedAt = now
        r.meta.changedBy = operatorName
        if before == nil, r.meta.createdAt == .distantPast { r.meta.createdAt = now }
        if let i = data[keyPath: path].firstIndex(where: { $0.id == r.id }) { data[keyPath: path][i] = r } else { data[keyPath: path].append(r) }
        log(ChangeLog.line(before: before, after: r, action: action, by: operatorName, device: deviceName, now: now))
        data.savedAt = now
        scheduleSave()
    }

    /// Many records at once (an import): one save, one log line each.
    func putAll<T: Record>(_ records: [T], in path: WritableKeyPath<AppData, [T]>, action: String = "importerad") {
        let records = records.filter { !DataGuard.isErased($0, in: data) }
        guard !needsUpdate, !records.isEmpty else { return }
        let now = Date.stamp
        var lines: [ChangeLine] = []
        var index: [String: Int] = [:]
        for (i, r) in data[keyPath: path].enumerated() { index[r.id] = i }
        for record in records {
            var r = record
            r.meta.modifiedAt = now
            r.meta.changedBy = operatorName
            if r.meta.createdAt == .distantPast { r.meta.createdAt = now }
            let before = index[r.id].map { data[keyPath: path][$0] }
            if let i = index[r.id] { data[keyPath: path][i] = r } else { index[r.id] = data[keyPath: path].count; data[keyPath: path].append(r) }
            if let l = ChangeLog.line(before: before, after: r, action: before == nil ? action : nil, by: operatorName, device: deviceName, now: now) { lines.append(l) }
        }
        log(lines)
        data.savedAt = now
        scheduleSave()
    }

    /// Removes a record with a tombstone, so the removal reaches the other devices too. Undo puts it back.
    func remove<T: Record>(_ id: String, in path: WritableKeyPath<AppData, [T]>, undoWord: String? = nil) {
        guard !needsUpdate, let i = data[keyPath: path].firstIndex(where: { $0.id == id }) else { return }
        let before = data[keyPath: path][i]
        let now = Date.stamp
        data[keyPath: path][i].meta.deletedAt = now
        data[keyPath: path][i].meta.modifiedAt = now
        data[keyPath: path][i].meta.changedBy = operatorName
        log(ChangeLog.line(before: before, after: data[keyPath: path][i], by: operatorName, device: deviceName, now: now))
        data.savedAt = now
        scheduleSave()
        if let undoWord {
            showToast("\(undoWord) " + (undoWord.hasSuffix("et") ? "borttaget" : "borttagen")) { [weak self] in
                var back = before; back.meta.deletedAt = nil
                self?.put(back, in: path, action: "återställd")
            }
        }
    }

    /// "Bekräftad": a person has checked a value read from a paper.
    func confirm<T: Record>(_ id: String, in path: WritableKeyPath<AppData, [T]>) {
        guard var r = data[keyPath: path].first(where: { $0.id == id }), r.meta.provenance == .documentUnconfirmed else { return }
        r.meta.provenance = .documentConfirmed
        r.meta.confirmedAt = .stamp
        put(r, in: path, action: "bekräftad")
    }

    func updateSettings(_ change: (inout AppSettings) -> Void) {
        guard !needsUpdate else { return }
        change(&data.settings)
        data.settings.modifiedAt = .stamp
        scheduleSave()
    }

    // MARK: The change log (one text file per device and month)

    /// The folder of this device's own copy (outside iCloud).
    var localCopyFolder: URL { localURL.deletingLastPathComponent() }

    /// A short id of this device that never changes — iOS calls every iPhone just "iPhone", and two devices must
    /// never write the same log file.
    private var deviceID: String {
        if let have = defaults.string(forKey: "deviceID") { return have }
        let made = String(UUID().uuidString.prefix(6)).lowercased()
        defaults.set(made, forKey: "deviceID")
        return made
    }

    /// Lines that could not be written yet (the file was out of reach); they go out with the next ones.
    private var heldLogLines: [ChangeLine] = []

    /// The yearly proof leaves one line in the change log (1.0).
    func logProof(_ report: ProofReport) {
        log(ChangeLine(by: operatorName, device: deviceName, kind: "Säkerhetskopia", recordID: "bevis-" + report.day, personID: "", action: report.passed ? "bevisad" : "bevis misslyckades",
                       changes: ProofRules.lines(report).map(\.text)))
    }
    private func log(_ line: ChangeLine?) { if let line { log([line]) } }
    private func log(_ newLines: [ChangeLine]) {
        let lines = heldLogLines + newLines
        guard !lines.isEmpty else { return }
        let url = logURL.appendingPathComponent(ChangeLog.fileName(device: deviceName + " " + deviceID))
        let text = lines.compactMap { (try? JSONEncoder.line.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }.joined(separator: "\n") + "\n"
        guard let bytes = text.data(using: .utf8) else { return }
        var written = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &err) { u in
            if FileManager.default.fileExists(atPath: u.path) {
                // Only ever ADDED to. If it cannot be opened now (not fetched, the phone just locked), the lines wait.
                guard let h = try? FileHandle(forWritingTo: u) else { return }
                defer { try? h.close() }
                guard (try? h.seekToEnd()) != nil, (try? h.write(contentsOf: bytes)) != nil else { return }
                written = true
            } else {
                written = (try? bytes.write(to: u, options: [.withoutOverwriting, .completeFileProtectionUnlessOpen])) != nil
            }
        }
        heldLogLines = written ? [] : Array(lines.suffix(5000))
    }

    /// Every log line from every device, newest first. Read in the background by the screen that shows it.
    nonisolated func readLog(limit: Int = 2000) -> [ChangeLine] {
        let files = (try? FileManager.default.contentsOfDirectory(at: logURL, includingPropertiesForKeys: nil)) ?? []
        var out: [ChangeLine] = []
        for f in files where f.pathExtension == "jsonl" {
            guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
            for l in text.split(separator: "\n") {
                if let line = try? JSONDecoder.app.decode(ChangeLine.self, from: Data(l.utf8)) { out.append(line) }
            }
        }
        return Array(out.sorted { $0.at > $1.at }.prefix(limit))
    }

    // MARK: People on this device

    /// Whose records the screens show: a person's id, or `DeviceSettings.both` for "Vi två".
    var activePersonID: String { device.activePersonID }
    var activePerson: Person? { data.person(device.activePersonID) }
    var showsBoth: Bool { device.activePersonID == DeviceSettings.both }
    /// What to hand to `data.of(_:_:)` and friends: "" when both are shown.
    var personFilter: String { showsBoth ? "" : device.activePersonID }
    /// Who a new record belongs to when "Vi två" is shown: the person using this device.
    var personForNew: String { showsBoth ? device.operatorID : device.activePersonID }
    func show(person id: String) { device.activePersonID = id }
    func name(of personID: String) -> String { personID.isEmpty ? "Vi två" : (data.person(personID)?.name.components(separatedBy: " ").first ?? "") }

    // MARK: Toast

    func showToast(_ text: String, undo: (() -> Void)? = nil) {
        toastWork?.cancel()
        withAnimation { toast = Toast(text: text, undo: undo) }
        toastWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation { self?.toast = nil }
        }
    }
    func hideToast() { toastWork?.cancel(); withAnimation { toast = nil } }
}

struct Toast: Equatable, Identifiable {
    let id = UUID()
    let text: String
    let undo: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

/// Tells the store when the shared file changes — written by another device through iCloud.
final class FileWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let query = NSMetadataQuery()
    /// True once iCloud has answered what exists in the app's folder.
    private(set) var cloudListIsKnown = false
    /// True when iCloud's list holds the file (whether or not it is on this device).
    private(set) var cloudHasFile = false

    init(url: URL, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        NSFileCoordinator.addFilePresenter(self)
        if url.path.contains("Mobile Documents") {
            query.searchScopes = [NSMetadataQueryUbiquitousDataScope]
            query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, url.lastPathComponent)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidUpdate, object: query)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidFinishGathering, object: query)
            DispatchQueue.main.async { self.query.start() }
        }
    }
    deinit { NSFileCoordinator.removeFilePresenter(self); query.stop() }
    func presentedItemDidChange() { changed() }
    @objc private func queryUpdated() {
        cloudListIsKnown = true
        cloudHasFile = query.resultCount > 0
        if let url = presentedItemURL { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        changed()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.changed() }
    }
}

// MARK: - Settings of this device only (never synced)

enum AppearanceChoice: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { switch self { case .system: "Som enheten"; case .light: "Dag"; case .dark: "Natt" } }
    var scheme: ColorScheme? { switch self { case .system: nil; case .light: .light; case .dark: .dark } }
}

struct DeviceSettings: Codable, Equatable {
    var appearance: AppearanceChoice = .system
    /// Whose records are on screen: a person's id, or `both`.
    var activePersonID = ""
    static let both = "both"
    /// Who uses the app on this device right now — written into the change log.
    var operatorID = ""
    /// The evening summary is shown on this device.
    var summaryHere = true
    /// 1.1 Hud: the 08:00 note on a strong-sun morning, on this device (default on).
    var uvMorning = true

    private static let key = "deviceSettings"
    static func load(from defaults: UserDefaults = .standard) -> DeviceSettings {
        guard let raw = defaults.data(forKey: key), let s = try? JSONDecoder().decode(DeviceSettings.self, from: raw) else { return DeviceSettings() }
        return s
    }
    func save(to defaults: UserDefaults = .standard) {
        if let raw = try? JSONEncoder().encode(self) { defaults.set(raw, forKey: DeviceSettings.key) }
    }
    init() {}
    enum CodingKeys: String, CodingKey { case appearance, activePersonID, operatorID, summaryHere, uvMorning }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        appearance = try c.get(.appearance, .system); activePersonID = try c.get(.activePersonID, ""); operatorID = try c.get(.operatorID, ""); summaryHere = try c.get(.summaryHere, true); uvMorning = try c.get(.uvMorning, true)
    }
}

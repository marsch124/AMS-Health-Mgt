import Foundation
import SwiftUI
import HealthCore

/// What the import did, for the result page.
struct NotionResult {
    var written: [NotionKind: Int] = [:]
    var changedInNotion = 0
    var untouched = 0
    var papersAdded = 0
    var papersAlreadyThere = 0
    var missingFiles: [String] = []
    var todo: [NotionTodo] = []
    /// Nothing was written and no paper was added.
    var nothingNew: Bool { written.values.reduce(0, +) == 0 && papersAdded == 0 }
}

/// The three steps of Settings › Importera från Notion: pick the folder, say who is who, look, import.
/// Reading is done here; every rule lives in `NotionImport` (HealthCore) and is tested there.
@MainActor
final class NotionImportModel: ObservableObject {
    @Published var export: NotionExport?
    @Published var problem: String?
    @Published var folderName = ""
    /// The export's short name for a person → that person's id in the app.
    @Published var map: [String: String] = [:]
    @Published var result: NotionResult?
    @Published var working = false

    private var folder: URL?
    private var scoped = false

    deinit { if scoped { folder?.stopAccessingSecurityScopedResource() } }

    /// Called with the folder the person picked (it holds notion-export.json and the attached files).
    func load(folder url: URL, people: [Person]) {
        if scoped { folder?.stopAccessingSecurityScopedResource() }
        scoped = url.startAccessingSecurityScopedResource()
        folder = url
        folderName = url.lastPathComponent
        result = nil; problem = nil; export = nil
        let file = url.appendingPathComponent("notion-export.json")
        try? FileManager.default.startDownloadingUbiquitousItem(at: file)
        var bytes: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
        guard let bytes else { problem = "Filen notion-export.json finns inte i den mappen. Välj hela mappen som innehåller den — inte en fil."; return }
        guard let parsed = try? NotionExport.decode(bytes) else { problem = "Filen notion-export.json gick inte att läsa."; return }
        export = parsed
        // Pre-chosen by name where the export's name matches a person in the app, otherwise by order. The person
        // checks it on the page ("Vem är vem?") before anything is imported.
        map = [:]
        var free = people
        for key in parsed.people.keys.sorted() {
            let first = (parsed.people[key] ?? "").split(separator: " ").first.map(String.init)?.lowercased() ?? ""
            if !first.isEmpty, let hit = free.firstIndex(where: { $0.name.lowercased().hasPrefix(first) }) { map[key] = free.remove(at: hit).id }
        }
        for key in parsed.people.keys.sorted() where map[key] == nil { if !free.isEmpty { map[key] = free.removeFirst().id } }
    }

    func plan(_ store: Store) -> NotionPlan? {
        guard let export else { return nil }
        return NotionImport.plan(export, peopleMap: map, existing: store.data, today: Day.today)
    }

    // MARK: Writing

    func run(_ store: Store) {
        guard let export, let plan = plan(store), !working else { return }
        working = true
        defer { working = false }
        _ = export
        var res = NotionResult()
        res.todo = plan.todo
        res.untouched = plan.totalUntouched
        res.changedInNotion = plan.totalChanged
        res.written = [.visit: plan.visits.count, .dose: plan.doses.count, .condition: plan.conditions.count, .medicine: plan.medicines.count,
                       .ownCare: plan.ownCare.count, .page: plan.pagePapers.count]

        store.putAll(plan.conditions, in: \.conditions, action: "importerad")
        store.putAll(plan.medicines, in: \.medicines, action: "importerad")
        store.putAll(plan.ownCare, in: \.ownCare, action: "importerad")
        store.putAll(plan.visits, in: \.timeline, action: "importerad")
        store.putAll(plan.doses, in: \.doses, action: "importerad")

        // Free pages: the text becomes a .txt file in the papers folder.
        var pagePapers: [Paper] = []
        for var paper in plan.pagePapers {
            let text = plan.pageTexts[paper.id] ?? ""
            let bytes = Data(text.utf8)
            let who = store.data.person(paper.meta.personID)?.name ?? ""
            if let rel = store.papers.add(bytes, personName: who, day: paper.day, title: paper.title, ext: "txt") {
                paper.file = rel; paper.sha256 = PapersFolder.sha256(bytes)
                pagePapers.append(paper)
            } else { res.missingFiles.append(paper.title + " (kunde inte sparas som textfil)") }
        }
        store.putAll(pagePapers, in: \.papers, action: "importerad")

        // Attached files: copied once (the same fingerprint is never copied twice), linked to their records.
        var newPapers: [Paper] = []
        var links: [(NotionFileJob, String)] = []
        for job in plan.fileJobs {
            if store.data.papers.contains(where: { $0.id == job.paperID && !$0.isRemoved }) || newPapers.contains(where: { $0.id == job.paperID }) {
                res.papersAlreadyThere += 1; links.append((job, job.paperID)); continue
            }
            guard let bytes = readFile(job.path) else { res.missingFiles.append(job.name); continue }
            let sha = PapersFolder.sha256(bytes)
            if let same = store.data.papers.first(where: { $0.sha256 == sha && !$0.isRemoved }) ?? newPapers.first(where: { $0.sha256 == sha }) {
                res.papersAlreadyThere += 1; links.append((job, same.id)); continue
            }
            let who = store.data.person(job.personID)?.name ?? ""
            let ext = (job.name as NSString).pathExtension.isEmpty ? "bin" : (job.name as NSString).pathExtension
            guard let rel = store.papers.add(bytes, personName: who, day: job.day, title: job.title, ext: ext) else { res.missingFiles.append(job.name + " (kunde inte kopieras)"); continue }
            var m = Meta(personID: job.personID, provenance: .typed, origin: NotionImport.origin, now: .distantPast)
            m.changedBy = ""
            newPapers.append(Paper(id: job.paperID, meta: m, title: job.title, kind: job.paperKind, day: job.day, file: rel, originalName: job.name, pages: 1, sha256: sha, status: .filed))
            links.append((job, job.paperID)); res.papersAdded += 1
        }
        store.putAll(newPapers, in: \.papers, action: "importerad")
        link(links, store)
        store.saveNow()
        res.todo = plan.todo
        result = res
    }

    /// A paper is linked to its owner(s) once; receipts go in `receiptIDs` of the visit.
    private func link(_ links: [(NotionFileJob, String)], _ store: Store) {
        var visits: [String: TimelineEntry] = [:], doses: [String: VaccineDose] = [:], conds: [String: Condition] = [:], meds: [String: Medicine] = [:]
        for (job, paperID) in links {
            for o in job.owners {
                switch o.kind {
                case .visit:
                    guard var v = visits[o.id] ?? store.data.timeline.first(where: { $0.id == o.id }) else { continue }
                    if job.isReceipt { if !v.receiptIDs.contains(paperID) { v.receiptIDs.append(paperID) } } else if !v.paperIDs.contains(paperID) { v.paperIDs.append(paperID) }
                    visits[o.id] = v
                case .dose:
                    guard var d = doses[o.id] ?? store.data.doses.first(where: { $0.id == o.id }) else { continue }
                    if !d.paperIDs.contains(paperID) { d.paperIDs.append(paperID) }
                    doses[o.id] = d
                case .condition:
                    guard var c = conds[o.id] ?? store.data.conditions.first(where: { $0.id == o.id }) else { continue }
                    if !c.paperIDs.contains(paperID) { c.paperIDs.append(paperID) }
                    conds[o.id] = c
                case .medicine:
                    guard var m = meds[o.id] ?? store.data.medicines.first(where: { $0.id == o.id }) else { continue }
                    if !m.paperIDs.contains(paperID) { m.paperIDs.append(paperID) }
                    meds[o.id] = m
                }
            }
        }
        // Only what really gained a link is written again (a second import writes nothing here).
        store.putAll(visits.values.filter { v in store.data.timeline.first { $0.id == v.id } != v }.sorted { $0.id < $1.id }, in: \.timeline, action: "kopplad till bilaga")
        store.putAll(doses.values.filter { v in store.data.doses.first { $0.id == v.id } != v }.sorted { $0.id < $1.id }, in: \.doses, action: "kopplad till bilaga")
        store.putAll(conds.values.filter { v in store.data.conditions.first { $0.id == v.id } != v }.sorted { $0.id < $1.id }, in: \.conditions, action: "kopplad till bilaga")
        store.putAll(meds.values.filter { v in store.data.medicines.first { $0.id == v.id } != v }.sorted { $0.id < $1.id }, in: \.medicines, action: "kopplad till bilaga")
    }

    /// A file inside the picked folder. Paths that climb out of it are refused.
    private func readFile(_ relative: String) -> Data? {
        guard let folder, !relative.contains("..") else { return nil }
        let url = folder.appendingPathComponent(relative)
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
        var out: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in out = try? Data(contentsOf: u) }
        return out
    }

    /// UI tests and guide pictures: an invented export in a temporary folder, so no real folder is needed.
    func loadSample(people: [Person]) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Notion-export-sample")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? Data(NotionSampleExport.json.utf8).write(to: dir.appendingPathComponent("notion-export.json"))
        load(folder: dir, people: people)
    }
}

/// A tiny invented export (Erik and Maria Testsson) for the screen test.
enum NotionSampleExport {
    static let json = #"""
    {"format":1,"people":{"P1":"Erik Testsson","P2":"Maria Testsson"},"aliases":{"P1B":"P1"},
     "visits":[
      {"notionID":"s1","title":"Rygg och nacke","user":"P1","date":"2024-02-05","types":["Kiropraktor - std"],"status":"Done","sek":650,"contact":"Exempel Kiropraktik",
       "files":[{"name":"kvitto.pdf","path":"files/s1/kvitto.pdf","kind":"receipt"}]},
      {"notionID":"s2","title":"Vaccination Bältros 1 (3)","user":"P2","date":"2023-10-12","types":["Vaccine"],"status":"Done","body":"Shingrix\nBatch: AB12345"},
      {"notionID":"s3","title":"TBE-vaccin","user":"P1","date":"2022-08-17","types":["Vaccine"],"status":"Done"},
      {"notionID":"s4","title":"Tandkontroll","user":"P2","date":"2024-03-11","types":["Dentist"],"status":"Done"}],
     "conditions":[{"notionID":"c1","name":"Ryggskott","user":"P1","start":"2024-02-01","status":"Mild - Treatment successful"}],
     "medicines":[{"notionID":"m1","name":"Desloratadin","user":"P1B","format":"Pill","inUse":true}],
     "ownCare":[{"notionID":"o1","title":"Vila och värme","user":"P1","date":"2024-02-02","conditionIDs":["c1"]}],
     "pages":[{"notionID":"p1","title":"Tänder","path":"Friskvård / Tänder","body":"Borsta två gånger om dagen."}]}
    """#
}

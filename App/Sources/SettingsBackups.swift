import SwiftUI
import HealthCore
import UniformTypeIdentifiers

// Säkerhetskopior: the list, restore (with a copy first), a copy now, and the proof that a copy reads back whole.

struct SettingsBackupsSection: View {
    @EnvironmentObject private var store: Store
    @State private var summaries: [URL: String] = [:]
    @State private var showAll = false
    @State private var asking: URL?
    @State private var showProof = false

    private var rows: [URL] { showAll ? store.safetyCopies : Array(store.safetyCopies.prefix(6)) }

    var body: some View {
        Section {
            if store.safetyCopies.isEmpty {
                Text("Ingen kopia än. Den första skapas när du sparat något, och sedan en om dagen.").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(rows, id: \.self) { url in
                VStack(alignment: .leading, spacing: 2) {
                    Text(url.deletingPathExtension().lastPathComponent).font(.headline)
                    Text([store.mod(url).map(Grund.when), summaries[url]].compactMap { $0 }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                    Button("Återställ") { asking = url }.font(.footnote).accessibilityIdentifier("backup-restore-\(url.deletingPathExtension().lastPathComponent)")
                }
            }
            if store.safetyCopies.count > 6 {
                Button(showAll ? "Visa färre" : "Visa alla \(store.safetyCopies.count)") { showAll.toggle() }.font(.footnote).accessibilityIdentifier("backup-showall")
            }
            Button {
                store.showToast(store.writeCopy(named: "Kopia") ? "Kopia sparad och kontrollläst." : "Kopian kunde inte sparas.")
            } label: { Label("Gör en kopia nu", systemImage: "doc.on.doc") }.accessibilityIdentifier("backup-now")
            Button { showProof = true } label: { Label("Årligt bevis: läs tillbaka allt", systemImage: "checkmark.shield") }.accessibilityIdentifier("backup-prove")
            Text(Safety.proofLine(last: store.data.settings.lastRestoreProofAt)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("backup-proof-line")
            if !store.data.settings.lastRestoreProofNote.isEmpty {
                Text(verbatim: store.data.settings.lastRestoreProofNote).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("backup-proof-note")
            }
            if ProofRules.due(store.data) { MissingChip(word: "Dags att bevisa") }
        } header: { SettingsHeader(text: "Säkerhetskopior", part: "vaccin") }
        .task(id: store.safetyCopies) { await loadSummaries() }
        .sheet(isPresented: $showProof) { ArligtBevisView() }
        .alert("Återställa den här kopian?", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }), presenting: asking) { url in
            Button("Återställ") { restore(url) }
            Button("Avbryt", role: .cancel) {}
        } message: { url in
            Text("Allt blir som det var \(store.mod(url).map(Grund.when) ?? "då"). Först sparas en kopia av hur det ser ut nu, med namnet ”Före återställning”.")
        }
    }

    private func restore(_ url: URL) {
        // The store says what happened when it worked (also how many newer records were removed).
        if !store.restore(from: url) { store.showToast("Inget ändrades: kopian gick inte att läsa, eller nuläget gick inte att spara undan först.") }
    }

    /// Read in the background, once per copy — never on a redraw.
    private func loadSummaries() async {
        for url in store.safetyCopies where summaries[url] == nil {
            let line = await Task.detached { () -> String? in
                guard let raw = try? Data(contentsOf: url), let d = try? JSONDecoder.app.decode(AppData.self, from: raw) else { return nil }
                return Safety.summary(d.counts)
            }.value
            summaries[url] = line ?? "kunde inte läsas"
        }
    }
}

// MARK: - Exportera

struct SettingsExportSection: View {
    @EnvironmentObject private var store: Store
    @State private var pass = ""
    @State private var again = ""
    @State private var working = false
    @State private var sealed: Data?
    @State private var saving = false
    @State private var note = ""
    @State private var showSheet = false
    @State private var opening = false
    @State private var vard = false

    private var problem: String? { pass.isEmpty && again.isEmpty ? nil : Export.problem(with: pass, again: again) }

    var body: some View {
        Section {
            Text("En krypterad fil med allt: uppgifterna, ändringsloggen, mätserierna, listan över vad som lämnat enheten och originalpappren. Lösenfrasen skriver du två gånger; utan den går filen aldrig att öppna, inte ens för oss.").font(.footnote).foregroundStyle(.secondary)
            Text("Exporten byggs i enhetens minne och tar ungefär dubbelt så mycket minne som originalpappren tillsammans. Är de många hundra MB, gör exporten på Macen.").font(.footnote).foregroundStyle(.secondary)
            SecureField("Lösenfras (minst \(Export.minimumLength) tecken)", text: $pass).accessibilityIdentifier("export-pass").macTypingRow("Lösenfras (minst \(Export.minimumLength) tecken)")
            SecureField("Lösenfras igen", text: $again).accessibilityIdentifier("export-again").macTypingRow("Lösenfras igen")
            if let problem { Text(problem).font(.footnote) }
            Button { make() } label: { Text(working ? "Krypterar…" : "Skapa krypterad export") }
                .buttonStyle(MainButtonStyle(module: Modules.module("lakemedel")))
                .disabled(working || pass.isEmpty || problem != nil).accessibilityIdentifier("export-make")
            if !note.isEmpty { Text(note).font(.footnote).accessibilityIdentifier("export-note") }
            if let last = store.data.settings.lastExportAt {
                Text("Senast exporterad \(Grund.when(last)).").font(.footnote).foregroundStyle(.secondary)
                Button { showSheet = true } label: { Label("Återställningsblad att skriva ut", systemImage: "printer") }.accessibilityIdentifier("export-sheet")
            }
            Button { opening = true } label: { Label("Öppna ett exportarkiv", systemImage: "lock.open") }.accessibilityIdentifier("export-open")
            Button { vard = true } label: { Label("Exportera för vården (FHIR)", systemImage: "cross.case") }.accessibilityIdentifier("export-vard")
        } header: { SettingsHeader(text: "Exportera", part: "lakemedel") }
        .fileExporter(isPresented: $saving, document: SealedDocument(data: sealed ?? Data()), contentType: .data, defaultFilename: Export.fileName(on: Day.today)) { result in
            switch result {
            case .success:
                store.updateSettings { $0.lastExportAt = Date() }
                sealed = nil; pass = ""; again = ""
                showSheet = true
            case .failure(let e): note = "Filen sparades inte: \(e.localizedDescription)"
            }
        }
        .sheet(isPresented: $showSheet) { RecoverySheetView() }
        .sheet(isPresented: $opening) { ExportOpenView() }
        .sheet(isPresented: $vard) { VardExportView(personID: store.device.operatorID) }
    }

    private func make() {
        working = true; note = ""
        let phrase = pass
        Task {
            do {
                let r = try await store.buildExport(passphrase: phrase)
                sealed = r.data
                note = "Klar: \(r.papers) originalpapper ingår."
                if !r.missing.isEmpty { note += " \(r.missing.count) saknades på den här enheten (iCloud hade inte hämtat dem) och ingår inte — öppna dem i Filer och gör om exporten."}
                saving = true
            } catch { note = "Exporten kunde inte skapas." }
            working = false
        }
    }
}

// MARK: - Återställningsblad (printable)

struct RecoverySheetView: View {
    @EnvironmentObject private var papers: PapersFolder
    @Environment(\.dismiss) private var dismiss
    @State private var pdf: URL?

    var body: some View {
        NavigationStack {
            ScrollView { RecoveryPage(folder: papers.shownPath).padding().frame(maxWidth: 595) }
                .navigationTitle("Återställningsblad")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.accessibilityIdentifier("recovery-done") }
                    ToolbarItem(placement: .primaryAction) {
                        if let pdf { ShareLink(item: pdf) { Label("Skriv ut eller spara PDF", systemImage: "printer") }.accessibilityIdentifier("recovery-print") }
                    }
                }
                .task { pdf = render() }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 560, minHeight: 620)
        #endif
    }

    @MainActor private func render() -> URL? {
        let renderer = ImageRenderer(content: RecoveryPage(folder: papers.shownPath).padding(28).frame(width: 595).background(Color.white).environment(\.colorScheme, .light))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Återställningsblad.pdf")
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            ctx.beginPDFPage(nil); draw(ctx); ctx.endPDFPage(); ctx.closePDF(); ok = true
        }
        return ok ? url : nil
    }
}

/// The sheet itself. It never contains the passphrase — there is a line to write it by hand.
struct RecoveryPage: View {
    let folder: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Återställningsblad — AMS Health Mgt").font(.title2.bold())
            Text("Skapat \(Day.today). Förvara det på ett annat ställe än exporten.").font(.footnote)
            block("Var uppgifterna finns", "Uppgifterna (filen health.json) och ändringsloggen ligger i appens mapp i iCloud. Originalpappren ligger som vanliga filer i: \(folder).")
            block("Hur exporten öppnas", "Exporten är en fil som heter ”AMS Health Mgt export ….amshx”. I appen: Inställningar › Exportera › Öppna ett exportarkiv. Utan appen: skriptet open-export.py i appens kodförråd på GitHub, mappen Tools. Det behöver Python 3 och tilläggspaketet ”cryptography”, som inte följer med Python: installera det först med pip install cryptography. Formatet är beskrivet i Docs/EXPORT-FORMAT.md.")
            block("Lösenfrasen", "Skriv den här, för hand. Utan den går exporten aldrig att öppna.")
            VStack(alignment: .leading, spacing: 18) {
                ForEach(0..<2, id: \.self) { _ in Rectangle().fill(Color.primary).frame(height: 1) }
            }.padding(.top, 14)
            Text("Appen visar era egna uppgifter och ger aldrig personliga medicinska råd.").font(.footnote).padding(.top, 8)
        }
    }
    private func block(_ head: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) { Text(head).font(.headline); Text(text).font(.body) }
    }
}

// MARK: - Öppna ett exportarkiv

struct ExportOpenView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pickFile = false
    @State private var pickFolder = false
    @State private var sealed: Data?
    @State private var fileName = ""
    @State private var pass = ""
    @State private var message = ""
    @State private var working = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { pickFile = true } label: { Label(sealed == nil ? "Välj exportfilen" : fileName, systemImage: "doc") }.accessibilityIdentifier("open-file")
                    SecureField("Lösenfras", text: $pass).accessibilityIdentifier("open-pass").macTypingRow("Lösenfras")
                    Button { pickFolder = true } label: { Text(working ? "Öppnar…" : "Öppna och spara i en mapp…") }
                        .buttonStyle(MainButtonStyle(module: Modules.module("lakemedel")))
                        .disabled(sealed == nil || pass.isEmpty || working).accessibilityIdentifier("open-go")
                    Text("Innehållet läggs i en ny mapp som du väljer var den ska ligga. Inget i appen ändras.").font(.footnote).foregroundStyle(.secondary)
                }
                if !message.isEmpty { Section { Text(message).accessibilityIdentifier("open-message") } }
            }
            .groupedFormLook()
            .navigationTitle("Öppna ett exportarkiv")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() } } }
            .fileImporter(isPresented: $pickFile, allowedContentTypes: [.data]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                sealed = try? Data(contentsOf: url); fileName = url.lastPathComponent
                message = sealed == nil ? "Filen gick inte att läsa." : ""
            }
            .fileImporter(isPresented: $pickFolder, allowedContentTypes: [.folder]) { result in
                guard case .success(let folder) = result, let sealed else { return }
                unpack(sealed, into: folder)
            }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 480, minHeight: 320)
        #endif
    }

    private func unpack(_ sealed: Data, into folder: URL) {
        working = true; message = ""
        let phrase = pass
        Task {
            let text = await Task.detached { () -> String in
                do {
                    let entries = try Export.unpack(try Export.open(sealed, passphrase: phrase))
                    let scoped = folder.startAccessingSecurityScopedResource()
                    defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
                    let out = folder.appendingPathComponent("AMS Health Mgt återställd \(Day.today)")
                    var n = 0
                    for e in entries {
                        guard let rel = Export.safePath(e.path) else { continue }
                        let target = out.appendingPathComponent(rel)
                        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try e.data.write(to: target, options: .atomic); n += 1
                    }
                    return "Klart: \(n) filer ligger i mappen ”\(out.lastPathComponent)”."
                } catch Export.Failure.notAnExport { return "Det här är ingen exportfil från appen."
                } catch Export.Failure.wrongPassphraseOrChanged { return "Fel lösenfras, eller så har filen ändrats."
                } catch { return "Det gick inte att spara i mappen." }
            }.value
            message = text; working = false
        }
    }
}

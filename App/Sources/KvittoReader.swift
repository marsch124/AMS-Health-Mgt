import SwiftUI
import UniformTypeIdentifiers
import HealthCore
#if os(iOS)
import UIKit
import VisionKit
import PhotosUI
#else
import AppKit
#endif

// 0.11 Kvitto — the shared pieces both lanes use. Signatures are FIXED (LANE-RULES-11.md); lane "kvitto" fills the bodies.

/// Reads one receipt: on the device first; Claude only when the device is unsure, the person allowed it (`allowClaude`),
/// a key is on this device and reading is switched on. Only a masked picture is ever sent (`ImportPages`).
enum KvittoReader {
    struct Outcome {
        var reading: ReceiptReading
        /// One plain sentence when something went wrong or Claude was not asked ("Läst på enheten — kontrollera beloppet.").
        var note: String?
        /// The first page as a picture, for the review sheet (never written anywhere).
        var image: CGImage?
    }

    /// Never throws. Runs off the main thread.
    static func read(_ bytes: Data, allowClaude: Bool = true) async -> Outcome {
        // 1. On the device: render the first page, read it with Apple's text reader, parse.
        let local = await Task.detached(priority: .userInitiated) { () -> (image: CGImage?, reading: ReceiptReading?) in
            guard let page = ImportPages.render(bytes, pages: 1...1).first else { return (nil, nil) }
            guard let boxes = ImportPages.textBoxes(page) else { return (page, nil) }
            return (page, ReceiptParser.parse(boxes))
        }.value
        guard let image = local.image else { return Outcome(reading: ReceiptReading(), note: "Filen gick inte att visa som en bild. Fyll i själv.", image: nil) }
        guard var reading = local.reading else { return Outcome(reading: ReceiptReading(), note: "Kvittot gick inte att läsa på enheten. Fyll i själv.", image: image) }
        reading.readBy = "enheten"
        let deviceNote = "Läst på enheten — kontrollera dag och belopp mot kvittot."
        if reading.sure { return Outcome(reading: reading, note: deviceNote, image: image) }

        // 2. The device is unsure: Claude, only when allowed, a key is here and reading is on.
        guard allowClaude else { return Outcome(reading: reading, note: deviceNote, image: image) }
        guard ReadingClient.hasKey else {
            return Outcome(reading: reading, note: deviceNote + " Lägg in en nyckel i Inställningar › Läsning så kan Claude hjälpa till.", image: image)
        }
        guard await ImportEngine.shared.readingOn else {
            return Outcome(reading: reading, note: deviceNote + " Läsningen är avstängd i Inställningar › Läsning.", image: image)
        }
        // Only a masked picture leaves the device: personnummer and the like are painted black first. A page the
        // device could not read is never sent (masking fails closed).
        let masked = await Task.detached(priority: .userInitiated) { () -> (jpeg: Data?, count: Int) in
            let seen = ImportPages.recognize(image)
            guard seen.readable else { return (nil, 0) }
            return (ImportPages.jpeg(ImportPages.blackOut(image, boxes: seen.boxes)), seen.boxes.count)
        }.value
        guard let jpeg = masked.jpeg else {
            return Outcome(reading: reading, note: deviceNote + " Kvittot kunde inte döljas säkert och skickades därför inte.", image: image)
        }
        switch await ImportEngine.shared.readReceipt(jpeg: jpeg, masked: masked.count, title: "Kvitto", person: "") {
        case .failure(let problem):
            return Outcome(reading: reading, note: problem.text + " " + deviceNote, image: image)
        case .success(var claude):
            // What Claude left blank, the device may have found: never throw a found value away.
            if claude.day.isEmpty, !reading.day.isEmpty { claude.day = reading.day; claude.spots["day"] = reading.spots["day"] }
            if claude.place.isEmpty, !reading.place.isEmpty { claude.place = reading.place; claude.spots["place"] = reading.spots["place"] }
            if claude.total == nil, reading.total != nil { claude.total = reading.total; claude.spots["total"] = reading.spots["total"] }
            if claude.pharmacyTotal == nil, reading.pharmacyTotal != nil { claude.pharmacyTotal = reading.pharmacyTotal; claude.spots["pharmacyTotal"] = reading.spots["pharmacyTotal"] }
            if claude.lines.isEmpty { claude.lines = reading.lines; for (k, v) in reading.spots where k.hasPrefix("line:") { claude.spots[k] = v } }
            return Outcome(reading: claude, note: "Läst av Claude (bara en dold bild skickades, ungefär 50 öre) — kontrollera mot kvittot.", image: image)
        }
    }

    /// Files the receipt untouched in the papers folder as "2026-12-01 Apotek Hjärtat 245 kr.<ext>" (Paper kind "kvitto")
    /// and returns the new Paper's id, or nil when the folder could not be written.
    @MainActor static func file(_ bytes: Data, ext: String, reading: ReceiptReading, person: String, store: Store) -> String? {
        guard ImportPages.pageCount(bytes) > 0 else { return nil }
        let sha = PapersFolder.sha256(bytes)
        // The very same photo is never filed twice: the paper that is there is used.
        if let have = store.data.papers.first(where: { !$0.isRemoved && $0.sha256 == sha }) { return have.id }
        let e = ImportEngine.cleanExt(ext, bytes)
        let title = KvittoRules.fileTitle(day: reading.day, place: reading.place, amount: reading.total)
        let shown = title.isEmpty ? "Kvitto" : title
        let owner = store.data.person(person)?.name ?? ""
        // The day is already in the title, so the folder's own day prefix stays empty (no "2026-12-01 2026-12-01 …").
        guard let file = store.papers.add(bytes, personName: owner, day: "", title: shown, ext: e) else { return nil }
        let paper = Paper(meta: Meta(personID: person, provenance: .typed, now: Date(), by: store.operatorName), title: shown, kind: "kvitto",
                          day: Day.isExact(reading.day) ? reading.day : Day.today, file: file, originalName: shown + "." + e,
                          pages: ImportPages.pageCount(bytes), sha256: sha, status: .filed, module: "kostnader")
        store.put(paper, in: \.papers, action: "tillagd")
        return paper.id
    }
}

// MARK: - Bringing receipts in

/// One receipt as the person picked it: the bytes and the file extension.
struct KvittoFile { var bytes: Data; var ext: String }

/// Receipts handed to the Kostnader page (a file opened into the app, dropped on the page, picked): the page opens the review.
struct KvittoBatch: Identifiable { let id = UUID(); var files: [KvittoFile] }

@MainActor
final class KvittoInbox: ObservableObject {
    static let shared = KvittoInbox()
    @Published var pending: KvittoBatch?
    func hand(_ files: [KvittoFile]) { if !files.isEmpty { pending = KvittoBatch(files: files) } }
    func take() -> KvittoBatch? { defer { pending = nil }; return pending }
}

@MainActor enum KvittoFiles {
    /// Security-scoped URLs are opened just long enough to copy. A file that is not a picture or a PDF is left out.
    static func read(urls: [URL]) -> [KvittoFile] {
        urls.compactMap { url in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var bytes: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
            guard let bytes, ImportPages.pageCount(bytes) > 0 else { return nil }
            return KvittoFile(bytes: bytes, ext: ImportEngine.cleanExt(url.pathExtension, bytes))
        }
    }

    /// Dropped items (file URLs, or a picture/PDF dragged out of another app).
    static func read(providers: [NSItemProvider]) async -> [KvittoFile] {
        var out: [KvittoFile] = []
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                let url: URL? = await withCheckedContinuation { c in _ = p.loadObject(ofClass: URL.self) { u, _ in c.resume(returning: u) } }
                if let url { out += read(urls: [url]) }
                continue
            }
            let type = p.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) ? UTType.pdf : UTType.image
            let data: Data? = await withCheckedContinuation { c in p.loadDataRepresentation(forTypeIdentifier: type.identifier) { d, _ in c.resume(returning: d) } }
            if let data, ImportPages.pageCount(data) > 0 { out.append(KvittoFile(bytes: data, ext: ImportEngine.cleanExt(type == .pdf ? "pdf" : "jpg", data))) }
        }
        return out
    }
}

/// One small button "Läs kvitto" (symbol `Mark.fromReceipt.symbol`) that lets the person take or pick a receipt:
/// iPhone = Skanna kvitto (camera) · Välj bild · Välj fil; Mac = Välj fil (⌘O is the page's, not this) · Ta bild med iPhone.
/// Hands back the bytes and file extension of EACH picked receipt (a scan of several pages = several receipts).
struct KvittoPickButton: View {
    enum Style { case small, outlined }
    var module: Module
    var word: String = "Läs kvitto"
    var id: String = "kvitto-pick"
    /// `.outlined` is the big page button beside "Nytt apoteksköp"; `.small` is the small one inside a form.
    var style: Style = .small
    var onPicked: ([(bytes: Data, ext: String)]) -> Void

    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var store: Store
    @State private var pickingFile = false
    #if os(iOS)
    @State private var scanning = false
    @State private var pickingPhoto = false
    @State private var photos: [PhotosPickerItem] = []
    #endif

    private func hand(_ files: [KvittoFile]) { if !files.isEmpty { onPicked(files.map { ($0.bytes, $0.ext) }) } }

    var body: some View {
        Menu {
            #if os(iOS)
            if VNDocumentCameraViewController.isSupported {
                Button { scanning = true } label: { Label("Skanna kvitto", systemImage: "doc.viewfinder") }.accessibilityIdentifier(id + "-scan")
            }
            Button { pickingPhoto = true } label: { Label("Välj bild", systemImage: "photo.on.rectangle") }.accessibilityIdentifier(id + "-photo")
            #endif
            Button { pickingFile = true } label: { Label("Välj fil", systemImage: "doc.badge.plus") }.accessibilityIdentifier(id + "-file")
            #if os(macOS)
            Button { if !Self.openDeviceMenu() { store.showToast("Välj Arkiv › Importera från iPhone eller iPad.") } } label: {
                Label("Ta bild med iPhone", systemImage: "iphone")
            }.accessibilityIdentifier(id + "-iphone")
            #endif
        } label: { label }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .accessibilityLabel(word)
        .accessibilityIdentifier(id)
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { hand(KvittoFiles.read(urls: urls)) }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $scanning) {
            KvittoScanner { pages in scanning = false; hand(pages.map { KvittoFile(bytes: $0, ext: "jpg") }) }.ignoresSafeArea()
        }
        .photosPicker(isPresented: $pickingPhoto, selection: $photos, maxSelectionCount: 10, matching: .images)
        .onChange(of: photos) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var got: [KvittoFile] = []
                for item in items { if let d = try? await item.loadTransferable(type: Data.self) { got.append(KvittoFile(bytes: d, ext: ImportEngine.cleanExt("jpg", d))) } }
                photos = []
                hand(got)
            }
        }
        #else
        // Continuity Camera: the system's "Importera från iPhone eller iPad" in the Arkiv menu delivers a photo or a scan here.
        .importsItemProviders([.image, .pdf]) { providers in
            Task { hand(await KvittoFiles.read(providers: providers)) }
            return true
        }
        #endif
    }

    @ViewBuilder private var label: some View {
        switch style {
        case .small:
            Label(word, systemImage: Mark.fromReceipt.symbol)
                .font(.footnote.weight(.semibold)).foregroundStyle(module.ink(scheme))
                .padding(.horizontal, 10).padding(.vertical, 3)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(module.ink(scheme)))
                .contentShape(Rectangle())
        case .outlined:
            Label(word, systemImage: Mark.fromReceipt.symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(module.ink(scheme)).padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(module.ink(scheme)))
                .contentShape(Rectangle())
        }
    }

    #if os(macOS)
    /// Opens the system's "Importera från iPhone eller iPad" menu (put there by `ImportFromDevicesCommands`) where the pointer is.
    static func openDeviceMenu() -> Bool {
        func find(_ menu: NSMenu) -> NSMenu? {
            for item in menu.items {
                guard let sub = item.submenu else { continue }
                if item.title.localizedCaseInsensitiveContains("iPhone") && !sub.items.isEmpty { return sub }
                if let deeper = find(sub) { return deeper }
            }
            return nil
        }
        guard let main = NSApp.mainMenu, let m = find(main) else { return false }
        m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        return true
    }
    #endif
}

#if os(iOS)
/// Apple's document camera for receipts: every page becomes ONE receipt (a picture each), never one PDF.
struct KvittoScanner: UIViewControllerRepresentable {
    let done: ([Data]) -> Void
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController(); vc.delegate = context.coordinator; return vc
    }
    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let done: ([Data]) -> Void
        init(done: @escaping ([Data]) -> Void) { self.done = done }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            done((0..<scan.pageCount).compactMap { scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.9) })
        }
        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { done([]) }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError error: Error) { done([]) }
    }
}
#endif

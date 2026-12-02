import SwiftUI
import UniformTypeIdentifiers
import HealthCore
#if canImport(UIKit)
import UIKit
typealias HudImage = UIImage
#else
import AppKit
typealias HudImage = NSImage
#endif

// 1.1 Hud — the pieces both lanes use. SIGNATURES FIXED; lane "foto" fills the bodies, lane "sida" only calls them.
// Photos live in `store.home/Hudfoton/<personID>/<photoID>.jpg` — the app's own iCloud folder (not the visible papers
// folder, never Apple Photos). Sample photos ("sample/…") are invented marks drawn in code (HudPix).

@MainActor
enum HudPhotos {
    static func folder(_ store: Store) -> URL { store.home.appendingPathComponent("Hudfoton") }

    /// Stores a picture (JPEG/HEIC/PNG bytes) as a JPEG and returns the photo record to `store.put` — or nil when it failed.
    /// Longest side at most 2400 px, JPEG 0.85, sha256 as the paper fingerprint, written coordinated (iCloud may read the folder).
    static func save(_ bytes: Data, person: String, markID: String = "", flareID: String = "", sunburnID: String = "",
                     day: String = Day.today, ghost: Bool = false, store: Store) -> SkinPhoto? {
        guard let cg = HudPix.decode(bytes, maxPixel: 2400), let jpeg = HudPix.encode(cg, quality: 0.85) else { return nil }
        let id = newID("skinphoto")
        let rel = "\(person)/\(id).jpg"
        let url = folder(store).appendingPathComponent(rel)
        do { try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true) } catch { return nil }
        var wrote = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in wrote = (try? jpeg.write(to: u, options: .atomic)) != nil }
        guard wrote else { return nil }
        return SkinPhoto(id: id, meta: Meta(personID: person, provenance: .typed, now: Date(), by: store.operatorName), day: day,
                         markID: markID, flareID: flareID, sunburnID: sunburnID, file: rel, sha256: PapersFolder.sha256(jpeg),
                         width: cg.width, height: cg.height, ghost: ghost)
    }

    /// The picture, or nil while iCloud still fetches it (then show a placeholder with "Hämtas från iCloud").
    static func image(_ photo: SkinPhoto, store: Store) -> HudImage? {
        HudPix.load(file: photo.file, home: store.home, maxPixel: 2400).map(HudPix.make)
    }

    /// JPEG bytes (for Claude and the PDF).
    static func jpeg(_ photo: SkinPhoto, store: Store, maxSide: CGFloat = 1600) -> Data? {
        guard let cg = HudPix.load(file: photo.file, home: store.home, maxPixel: Int(maxSide)) else { return nil }
        return HudPix.encode(cg, quality: 0.85)
    }

    /// Removes the record (store.put with isRemoved) and the file.
    static func remove(_ photo: SkinPhoto, store: Store) {
        store.remove(photo.id, in: \.skinPhotos)
        guard !photo.file.hasPrefix("sample/"), !photo.file.isEmpty else { return }
        let url = folder(store).appendingPathComponent(photo.file)
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &err) { u in try? FileManager.default.removeItem(at: u) }
    }

    /// Sends the two photos (older first) to Claude; on success writes the result onto `new` with store.put.
    static func compare(old: SkinPhoto, new: SkinPhoto, store: Store) async -> Result<SkinPhoto, ReadingClient.Problem> {
        guard let o = jpeg(old, store: store), let n = jpeg(new, store: store) else {
            return .failure(.init(text: "Ett av fotona hämtas från iCloud. Försök igen om en stund."))
        }
        switch await ImportEngine.shared.compareSkin(old: o, new: n, oldDay: old.day, newDay: new.day, person: new.meta.personID) {
        case .failure(let problem): return .failure(problem)
        case .success(let reply):
            // Re-read the newest record: it may have changed while Claude was thinking.
            let base = store.data.skinPhotos.first { $0.id == new.id } ?? new
            let done = reply.applied(to: base, comparedTo: old.id)
            store.put(done, in: \.skinPhotos, action: "jämförd")
            return .success(done)
        }
    }
}

/// One photo, scaled to fit, with its day under it. A placeholder when the file is not here yet.
struct HudPhotoView: View {
    let photo: SkinPhoto
    var showDay = true
    @EnvironmentObject private var store: Store
    @State private var picture: HudImage?

    var body: some View {
        VStack(spacing: 2) {
            Group {
                if let picture {
                    Image(hud: picture).resizable().scaledToFit()
                } else {
                    Color.secondary.opacity(0.15).aspectRatio(1, contentMode: .fit)
                        .overlay { Label("Hämtas från iCloud", systemImage: "icloud.and.arrow.down").font(.caption).foregroundStyle(.secondary) }
                }
            }
            if showDay { Text(verbatim: photo.day).font(.caption).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Foto från \(photo.day)")
        .task(id: photo.file) {
            // iCloud may take a while: look again every few seconds for a minute.
            let home = store.home, file = photo.file
            for attempt in 0..<20 {
                if let cg = await Task.detached(priority: .userInitiated, operation: { HudPix.load(file: file, home: home, maxPixel: 900) }).value {
                    picture = HudPix.make(cg); return
                }
                if attempt == 19 || Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }
}

/// "Ta foto": on iPhone the camera with the ghost of `ghost` on top (opacity slider, "Spöke på/av"); on the Mac
/// "Välj fil", drop, and "Ta bild med iPhone". Calls `onSaved` with a record that is ALREADY stored (store.put done).
struct HudPhotoButton: View {
    let word: String
    let person: String
    var markID = ""
    var flareID = ""
    var sunburnID = ""
    var ghost: SkinPhoto? = nil
    var id = "hud-photo"
    /// true = the page's main button: full colour, full width.
    var prominent = false
    var onSaved: (SkinPhoto) -> Void = { _ in }

    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var store: Store
    @State private var pickingFile = false
    @State private var targeted = false
    #if os(iOS)
    @State private var camera = false
    #endif
    private let module = Modules.module("hud")

    /// Files, stores and reports one picture. A picture that cannot be read says so in words.
    private func take(_ bytes: Data, ghostUsed: Bool) {
        guard let photo = HudPhotos.save(bytes, person: person, markID: markID, flareID: flareID, sunburnID: sunburnID, ghost: ghostUsed, store: store) else {
            store.showToast("Bilden gick inte att läsa."); return
        }
        store.put(photo, in: \.skinPhotos, action: "tillagd")
        onSaved(photo)
    }

    private func take(urls: [URL]) {
        for url in urls {
            if let bytes = HudPix.readFile(url) { take(bytes, ghostUsed: false) } else { store.showToast("Filen gick inte att öppna.") }
        }
    }

    var body: some View {
        content
            .accessibilityIdentifier(id)
            .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { take(urls: urls) }
            }
            .onDrop(of: [.fileURL, .image], isTargeted: $targeted) { providers in
                Task { await drop(providers) }
                return true
            }
            .overlay { if targeted { RoundedRectangle(cornerRadius: 8).strokeBorder(module.ink(scheme), style: StrokeStyle(lineWidth: 2, dash: [4])) } }
    }

    private func drop(_ providers: [NSItemProvider]) async {
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                let url: URL? = await withCheckedContinuation { c in _ = p.loadObject(ofClass: URL.self) { u, _ in c.resume(returning: u) } }
                if let url, let bytes = HudPix.readFile(url) { take(bytes, ghostUsed: false) }
            } else if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                let data: Data? = await withCheckedContinuation { c in p.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { d, _ in c.resume(returning: d) } }
                if let data { take(data, ghostUsed: false) }
            }
        }
    }

    @ViewBuilder private var label: some View {
        if prominent {
            Label(word, systemImage: "camera.fill")
                .font(.headline).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(module.fill, in: RoundedRectangle(cornerRadius: Look.corner))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        } else {
            Label(word, systemImage: "camera")
                .font(.footnote.weight(.semibold)).foregroundStyle(module.ink(scheme))
                .padding(.horizontal, 10).padding(.vertical, 3)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(module.ink(scheme)))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    #if os(iOS)
    private var content: some View {
        Button { camera = true } label: { label }
            .buttonStyle(.plain)
            .accessibilityLabel(word)
            .fullScreenCover(isPresented: $camera) {
                GhostCamera(ghost: ghost, onPhoto: { bytes, used in camera = false; take(bytes, ghostUsed: used) },
                            onFiles: { urls in camera = false; take(urls: urls) },
                            onCancel: { camera = false })
                    .environmentObject(store)
            }
    }
    #else
    private var content: some View {
        Menu {
            Button { pickingFile = true } label: { Label("Välj fil", systemImage: "doc.badge.plus") }.accessibilityIdentifier(id + "-file")
            Button { if !KvittoPickButton.openDeviceMenu() { store.showToast("Välj Arkiv › Importera från iPhone eller iPad.") } } label: {
                Label("Ta bild med iPhone", systemImage: "iphone")
            }.accessibilityIdentifier(id + "-iphone")
        } label: { label }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .accessibilityLabel(word)
        // Continuity Camera: "Importera från iPhone eller iPad" in the Arkiv menu delivers the picture here.
        .importsItemProviders([.image]) { providers in
            Task { await drop(providers) }
            return true
        }
    }
    #endif
}

/// UV today where the device is (Open-Meteo), level word, advice, and the attribution line. Shown on the Hud page.
struct UVCard: View {
    @StateObject private var client = UVClient.shared
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("hud")

    private var shown: (forecast: [UVDay], place: String, fetched: String?) {
        if UVClient.offline { return (UVClient.sampleForecast(), "Norrköping (ingen plats vald)", "2026-12-02 08:00") }
        return (client.forecast, client.place, client.fetched.map { UVClient.stamp($0) })
    }

    var body: some View {
        let s = shown
        let today = Day.today
        let todayUV = s.forecast.first { $0.day == today }
        let facts = HudFacts.shared
        VaccinCard(module: module, symbol: "sun.max", title: "UV-index idag", titleID: "hud-uv-title") {
            VStack(alignment: .leading, spacing: 6) {
                if let d = todayUV {
                    HStack(spacing: 8) {
                        Text(verbatim: UVRules.line(d.max)).font(.headline).accessibilityIdentifier("hud-uv-today")
                        if UVRules.isStrong(d.max) { MarkLabel(mark: .strongSun) }
                    }
                    if let advice = UVRules.level(d.max)?.advice, !advice.isEmpty, UVRules.needsProtection(d.max) {
                        Text(verbatim: advice).font(.footnote)
                    }
                } else {
                    Text("Ingen UV-prognos just nu.").font(.body).accessibilityIdentifier("hud-uv-today")
                }
                if !s.place.isEmpty { Label { Text(verbatim: s.place) } icon: { Image(systemName: "location") }.font(.footnote).foregroundStyle(.secondary) }
                if let next = s.forecast.filter({ $0.day > today && UVRules.isStrong($0.max) }).sorted(by: { $0.day < $1.day }).first {
                    Text("Nästa dag med stark sol: \(next.day) · \(UVRules.line(next.max))").font(.footnote).accessibilityIdentifier("hud-uv-next")
                } else if todayUV != nil {
                    Text("Ingen dag med stark sol i prognosen de närmaste sju dagarna.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("hud-uv-next")
                }
                Text(verbatim: facts.uvSource.attribution + (s.fetched.map { " · hämtad \($0)" } ?? ""))
                    .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("hud-uv-source")
                if let url = URL(string: facts.uvSource.url), !facts.uvSource.url.isEmpty {
                    PartLink(destination: url) { Text(verbatim: "open-meteo.com") }.font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 8)
        }
        .task { await client.load(askPlace: true) }
    }
}

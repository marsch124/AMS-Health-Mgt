import SwiftUI
import UniformTypeIdentifiers
import HealthCore
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// 1.2 Kost — the pieces the page lane calls. Photos live in `store.home/Kostfoton/<personID>/<mealID>.jpg` (the app's own
// iCloud folder, never Apple Photos). Same code pattern as HudPhotos: downscale 2400 px, JPEG 0.85, sha256, coordinated write.
// A meal keeps its picture in MealNote.file / sha256 (no separate photo record), so the button reports (file, sha256) and the
// form puts them on the meal when it is saved.

struct KostSavedPhoto: Equatable {
    let file: String
    let sha256: String
}

@MainActor
enum KostPhotos {
    static func folder(_ store: Store) -> URL { KostPix.folder(home: store.home) }
    static let costLine = "Att läsa ett foto kostar ungefär 0,15 kr."

    /// Stores a picture (JPEG/HEIC/PNG bytes) as a JPEG named after the meal; nil when it failed. A second photo for the same meal replaces the first.
    static func save(_ bytes: Data, person: String, mealID: String, store: Store) -> KostSavedPhoto? {
        guard let cg = HudPix.decode(bytes, maxPixel: 2400), let jpeg = HudPix.encode(cg, quality: 0.85) else { return nil }
        let rel = "\(person)/\(mealID).jpg"
        let url = folder(store).appendingPathComponent(rel)
        do { try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true) } catch { return nil }
        var wrote = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in wrote = (try? jpeg.write(to: u, options: .atomic)) != nil }
        guard wrote else { return nil }
        return KostSavedPhoto(file: rel, sha256: PapersFolder.sha256(jpeg))
    }

    /// The picture, or nil while iCloud still fetches it (then show a placeholder with "Hämtas från iCloud").
    static func image(_ meal: MealNote, store: Store) -> HudImage? {
        KostPix.load(file: meal.file, home: store.home, maxPixel: 2400).map(HudPix.make)
    }

    /// JPEG bytes (for Claude and the PDF).
    static func jpeg(_ meal: MealNote, store: Store, maxSide: CGFloat = 1600) -> Data? {
        guard let cg = KostPix.load(file: meal.file, home: store.home, maxPixel: Int(maxSide)) else { return nil }
        return HudPix.encode(cg, quality: 0.85)
    }

    /// Deletes the file and clears the picture (and Claude's reading of it) on the meal, if the meal is stored. Returns the cleared meal.
    @discardableResult
    static func remove(_ meal: MealNote, store: Store) -> MealNote {
        var m = store.data.meals.first { $0.id == meal.id } ?? meal
        if !m.file.hasPrefix("sample/"), !m.file.isEmpty {
            let url = folder(store).appendingPathComponent(m.file)
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &err) { u in try? FileManager.default.removeItem(at: u) }
        }
        m.file = ""; m.sha256 = ""; m.foods = []; m.sweet = ""; m.planCheck = []; m.readAt = nil
        if store.data.meals.contains(where: { $0.id == m.id }) { store.put(m, in: \.meals, action: "foto borttaget") }
        return m
    }

    /// Whether "Läs fotot med Claude" can be offered at all (key set and reading on).
    static func canRead(_ engine: ImportEngine) -> Bool { engine.hasKey && engine.readingOn }

    /// Sends the meal's photo to Claude with the person's current plan lines; on success writes the reading onto the newest copy of the meal.
    /// The caller shows `costLine` and asks first. Never called in a test run (no key there).
    static func read(_ meal: MealNote, store: Store) async -> Result<MealNote, ReadingClient.Problem> {
        guard let jpeg = jpeg(meal, store: store) else { return .failure(.init(text: "Fotot hämtas från iCloud. Försök igen om en stund.")) }
        let plan = KostRules.plan(store.data, person: meal.meta.personID)?.lines ?? []
        switch await ImportEngine.shared.readPlate(jpeg: jpeg, plan: plan, person: meal.meta.personID) {
        case .failure(let problem): return .failure(problem)
        case .success(let reply):
            // Re-read the newest record: it may have changed while Claude was thinking.
            let base = store.data.meals.first { $0.id == meal.id } ?? meal
            let done = reply.applied(to: base)
            store.put(done, in: \.meals, action: "foto läst")
            return .success(done)
        }
    }
}

/// One meal photo, scaled to fit. A placeholder when the file is not here yet.
struct KostPhotoView: View {
    let meal: MealNote
    @EnvironmentObject private var store: Store
    @State private var picture: HudImage?

    var body: some View {
        Group {
            if let picture {
                Image(hud: picture).resizable().scaledToFit()
            } else {
                Color.secondary.opacity(0.15).aspectRatio(1, contentMode: .fit)
                    .overlay { Label("Hämtas från iCloud", systemImage: "icloud.and.arrow.down").font(.caption).foregroundStyle(.secondary) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Foto av måltiden")
        .task(id: meal.file) {
            // iCloud may take a while: look again every few seconds for a minute.
            let home = store.home, file = meal.file
            for attempt in 0..<20 {
                if let cg = await Task.detached(priority: .userInitiated, operation: { KostPix.load(file: file, home: home, maxPixel: 900) }).value {
                    picture = HudPix.make(cg); return
                }
                if attempt == 19 || Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }
}

/// "Ta foto": on iPhone the camera (no ghost); on the Mac "Välj fil", drop, and "Ta bild med iPhone". The picture is filed under
/// `<person>/<mealID>.jpg` and reported through `onSaved` (file + sha256) — the meal record is the caller's (the form saves it).
struct KostPhotoButton: View {
    let person: String
    let mealID: String
    var word = "Ta foto"
    var id = "kost-photo"
    /// true = full colour, full width.
    var prominent = false
    var onSaved: (KostSavedPhoto) -> Void = { _ in }

    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var store: Store
    @State private var pickingFile = false
    @State private var targeted = false
    #if os(iOS)
    @State private var camera = false
    #endif
    private let module = Modules.module("kost")

    private func take(_ bytes: Data) {
        guard let saved = KostPhotos.save(bytes, person: person, mealID: mealID, store: store) else {
            store.showToast("Bilden gick inte att läsa."); return
        }
        onSaved(saved)
    }

    private func take(urls: [URL]) {
        // One photo per meal: the first readable one is used.
        for url in urls {
            if let bytes = HudPix.readFile(url) { take(bytes); return }
        }
        store.showToast("Filen gick inte att öppna.")
    }

    var body: some View {
        content
            .accessibilityIdentifier(id)
            .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.image], allowsMultipleSelection: false) { result in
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
                if let url, let bytes = HudPix.readFile(url) { take(bytes); return }
            } else if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                let data: Data? = await withCheckedContinuation { c in p.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { d, _ in c.resume(returning: d) } }
                if let data { take(data); return }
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
                // The existing camera without a ghost (ghost: nil).
                GhostCamera(ghost: nil,
                            onPhoto: { bytes, _ in camera = false; take(bytes) },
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

/// What Claude listed on the plate, in plain words: foods, the sweet word, each plan line with "stämmer / stämmer inte / kan inte ses",
/// and the fixed footer. No colour, no score, no verdict: all lines share one calm style, every one is a symbol AND a word.
struct PlateResultCard: View {
    let meal: MealNote
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("kost")

    private static func symbol(_ status: String) -> String {
        switch status { case "stämmer": return "checkmark"; case "stämmer inte": return "xmark"; default: return "questionmark" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label { Text("Det här syns på fotot").font(.headline) } icon: { Image(systemName: "list.bullet") }
                .foregroundStyle(module.ink(scheme))
            if meal.foods.isEmpty {
                Text("Claude listade ingenting.").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("kost-plate-foods")
            } else {
                Text(verbatim: meal.foods.joined(separator: ", ")).font(.subheadline).accessibilityIdentifier("kost-plate-foods")
            }
            if !meal.sweet.isEmpty {
                Text(verbatim: "Socker: \(meal.sweet)").font(.subheadline).accessibilityIdentifier("kost-plate-sweet")
            }
            if !meal.planCheck.isEmpty {
                Text("Mot din matplan").font(.subheadline.weight(.semibold)).foregroundStyle(module.ink(scheme)).padding(.top, 2)
                ForEach(Array(meal.planCheck.enumerated()), id: \.offset) { _, c in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: Self.symbol(c.status)).font(.footnote).foregroundStyle(module.ink(scheme)).frame(width: 16)
                        Text(verbatim: "\(c.line) – \(c.status)").font(.subheadline)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(c.line): \(c.status)")
                }
                .accessibilityIdentifier("kost-plate-plan")
            }
            if let at = meal.readAt {
                Text(verbatim: "Läst av Claude \(Day.text(at))").font(.caption).foregroundStyle(.secondary)
            }
            Text(verbatim: PlatePrompt.footer).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kost-plate-footer")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(module.ink(scheme).opacity(0.07), in: RoundedRectangle(cornerRadius: Look.corner))
        .accessibilityIdentifier("kost-plate-card")
    }
}

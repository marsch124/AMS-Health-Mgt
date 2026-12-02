import SwiftUI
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
// folder, never Apple Photos). Sample photos ("sample/…") are invented marks drawn in code.

@MainActor
enum HudPhotos {
    static func folder(_ store: Store) -> URL { store.home.appendingPathComponent("Hudfoton") }
    /// Stores a picture (JPEG/HEIC/PNG bytes) as a JPEG and returns the photo record to `store.put` — or nil when it failed.
    static func save(_ bytes: Data, person: String, markID: String = "", flareID: String = "", sunburnID: String = "",
                     day: String = Day.today, ghost: Bool = false, store: Store) -> SkinPhoto? { nil }
    /// The picture, or nil while iCloud still fetches it (then show a placeholder with "Hämtas från iCloud").
    static func image(_ photo: SkinPhoto, store: Store) -> HudImage? { nil }
    /// JPEG bytes (for Claude and the PDF).
    static func jpeg(_ photo: SkinPhoto, store: Store, maxSide: CGFloat = 1600) -> Data? { nil }
    /// Removes the record (store.put with isRemoved) and the file.
    static func remove(_ photo: SkinPhoto, store: Store) {}
    /// Sends the two photos (older first) to Claude; on success writes the result onto `new` with store.put.
    static func compare(old: SkinPhoto, new: SkinPhoto, store: Store) async -> Result<SkinPhoto, ReadingClient.Problem> { .failure(.init(text: "Inte byggt än")) }
}

/// One photo, scaled to fit, with its day under it. A placeholder when the file is not here yet.
struct HudPhotoView: View {
    let photo: SkinPhoto
    var showDay = true
    var body: some View { Color.secondary.opacity(0.15).aspectRatio(1, contentMode: .fit) }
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
    var onSaved: (SkinPhoto) -> Void = { _ in }
    var body: some View { SmallButton(word: word, module: Modules.module("hud"), symbol: "camera") {} .accessibilityIdentifier(id) }
}

/// UV today where the device is (Open-Meteo), level word, advice, and the attribution line. Shown on the Hud page.
struct UVCard: View {
    var body: some View { EmptyView() }
}

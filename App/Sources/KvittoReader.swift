import SwiftUI
import HealthCore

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
        Outcome(reading: ReceiptReading(), note: "Inte byggt än.", image: nil)
    }

    /// Files the receipt untouched in the papers folder as "2026-12-01 Apotek Hjärtat 245 kr.<ext>" (Paper kind "kvitto")
    /// and returns the new Paper's id, or nil when the folder could not be written.
    @MainActor static func file(_ bytes: Data, ext: String, reading: ReceiptReading, person: String, store: Store) -> String? { nil }
}

/// One small button "Läs kvitto" (symbol `Mark.fromReceipt.symbol`) that lets the person take or pick a receipt:
/// iPhone = Skanna kvitto (camera) · Välj bild · Välj fil; Mac = Välj fil (⌘O is the page's, not this) · Ta bild med iPhone.
/// Hands back the bytes and file extension of EACH picked receipt (a scan of several pages = several receipts).
struct KvittoPickButton: View {
    var module: Module
    var word: String = "Läs kvitto"
    var id: String = "kvitto-pick"
    var onPicked: ([(bytes: Data, ext: String)]) -> Void
    var body: some View { SmallButton(word: word, module: module, symbol: Mark.fromReceipt.symbol) {}.accessibilityIdentifier(id) }
}

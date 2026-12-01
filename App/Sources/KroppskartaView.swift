import SwiftUI
import HealthCore

/// The body map of ONE person (0.7, the owner's pick "Zoner") — drawn by the lead. STUB until then; keep the signature.
/// Front and back side by side; each `BodyZone` is a button coloured by its `ZoneShade`.
struct KroppskartaView: View {
    /// `KroppsvardRules.map(data, person:)`.
    let shades: [String: ZoneShade]
    /// The page's way: one zone; a second tap lets go.
    @Binding var selected: String?
    /// The form's way: a tap adds a zone, a second tap takes it away. nil = the page's way.
    var picked: Binding<Set<String>>? = nil
    /// Smaller and without the legend — inside a form.
    var compact = false
    var body: some View {
        HStack {
            ForEach(BodyZone.all.prefix(4)) { z in
                Button(z.fullWord) {
                    if let picked { if picked.wrappedValue.contains(z.key) { picked.wrappedValue.remove(z.key) } else { picked.wrappedValue.insert(z.key) } }
                    else { selected = selected == z.key ? nil : z.key }
                }.accessibilityIdentifier("zone-" + z.key)
            }
        }
    }
}

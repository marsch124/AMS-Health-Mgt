import SwiftUI
import HealthCore

// STUBS — replaced by the "kort" lane. Keep these signatures exactly.
/// The emergency card of one person. `locked` = opened from the lock page: a dead end with only "Klar".
struct NodkortView: View {
    let personID: String
    var locked: Bool = false
    var body: some View { Text("Nödkort") }
}
/// The step-by-step guide to Apple's Medical ID.
struct MedicalIDGuide: View {
    let personID: String
    var body: some View { Text("Medicinskt ID") }
}

import SwiftUI
import HealthCore

// STUB — the "sida" lane replaces this file whole (see Docs/LANE-RULES-10.md). Signature is fixed.
struct PaymentForm: View {
    var existing: Payment? = nil
    var personID: String = ""
    @Environment(\.dismiss) private var dismiss
    var body: some View { Button("Avbryt") { dismiss() } }
}

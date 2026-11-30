import SwiftUI
import HealthCore

// STUB — replaced by the "tandform" lane (0.6). The three sheets of Tandvård. The "tandvard" lane's page opens them
// exactly like this (`.sheet { … }`), so these three signatures must stay.

/// "Ny åtgärd" / "Ändra åtgärd": one thing done at the dentist's. `existing` nil = a new one for `store.personForNew`
/// (or `personID` when given), with these teeth and this visit filled in from the start.
struct TandvardWorkForm: View {
    var existing: DentalWork? = nil
    var personID: String = ""
    var presetTeeth: [Int] = []
    var presetVisitID: String = ""
    var body: some View { Text("Åtgärd") }
}

/// "Tand 36": what is known about one tooth of one person (its state and a note).
struct TandvardToothSheet: View {
    let personID: String
    let fdi: Int
    var body: some View { Text("Tand \(fdi)") }
}

/// "Mitt tandvårdsstöd": the first day of the person's period and whether they have dental care at a fixed price.
struct TandvardSupportSheet: View {
    let personID: String
    var body: some View { Text("Mitt tandvårdsstöd") }
}

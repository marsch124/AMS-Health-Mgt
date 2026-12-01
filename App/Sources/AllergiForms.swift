import SwiftUI
import HealthCore

// STUBS — replaced by the "form" lane. Keep these four signatures exactly.
struct AllergiForm: View {
    var existing: Allergy? = nil
    var personID: String = ""
    var body: some View { Text("Överkänslighet") }
}
struct AllergiPenForm: View {
    var existing: RescuePen? = nil
    var personID: String = ""
    var body: some View { Text("Adrenalinpenna") }
}
struct AllergiPlanSheet: View {
    let personID: String
    var body: some View { Text("Läkarens plan") }
}
struct AllergiCardEditForm: View {
    let personID: String
    var body: some View { Text("Ändra nödkortet") }
}

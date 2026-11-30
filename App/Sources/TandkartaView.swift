import SwiftUI
import HealthCore

// STUB — replaced by the "tandkarta" lane (0.6). The tooth chart of ONE person: 32 teeth as the dentist sees them.
// The "tandvard" lane's page calls it exactly like this and shows the picked tooth's history under it.
struct TandkartaView: View {
    /// All 32 teeth of one person, from `TandvardRules.chart`.
    let teeth: [ToothInfo]
    /// The tooth the person tapped (nil = none). A second tap on the same tooth clears it.
    @Binding var selected: Int?
    var body: some View { Text(TandvardRules.chartLine(teeth)) }
}

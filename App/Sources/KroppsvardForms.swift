import SwiftUI
import HealthCore

// STUB — the "kroppform" lane replaces this file whole. Keep these signatures exactly.

/// New or changed body treatment (a `TimelineEntry` of a `KroppsvardRules.treatmentKinds` kind).
struct KroppsvardTreatmentForm: View {
    var existing: TimelineEntry? = nil
    var personID: String? = nil
    var presetZones: [String] = []
    var body: some View { Text("Behandling") }
}
/// A pain figure for one zone today (or another day).
struct KroppsvardPainSheet: View {
    var personID: String? = nil
    var zone: String? = nil
    var existing: PainNote? = nil
    var body: some View { Text("Smärta") }
}
/// New or changed home exercise.
struct KroppsvardExerciseForm: View {
    var existing: Exercise? = nil
    var personID: String? = nil
    var presetZones: [String] = []
    var body: some View { Text("Övning") }
}
/// The one daily reminder time for a person's exercises.
struct KroppsvardReminderSheet: View {
    var personID: String
    var body: some View { Text("Påminnelse") }
}
/// The Today strip's question the day after a treatment: "Hur kändes det efter …?" with the three `NextDay` buttons.
struct KroppsvardNextDayCard: View {
    let visit: TimelineEntry
    var body: some View { Text("Dagen efter") }
}

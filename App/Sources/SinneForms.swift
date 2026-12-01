import SwiftUI
import HealthCore

// Sinne (0.8) sheets. STUBS with fixed signatures — the forms lane fills them in.

/// New / change one Mind line. `kind`: "dagbok", "stress", "lugn" or "kansla" (a feeling: change its word or add words, or remove it).
struct SinneNoteForm: View {
    var existing: MindNote? = nil
    var personID: String = ""
    var kind: String = "dagbok"
    var body: some View { Text("Kommer") }
}

/// New / change a questionnaire total (PHQ-9, GAD-7, MADRS-S or another name).
struct SinneFormScoreForm: View {
    var existing: FormScore? = nil
    var personID: String = ""
    var body: some View { Text("Kommer") }
}

/// New / change a therapy talk (a Tidslinje row of kind "samtal").
struct SinneTalkForm: View {
    var existing: TimelineEntry? = nil
    var personID: String = ""
    var body: some View { Text("Kommer") }
}

/// "Inför samtalet": since the last talk — feelings as words, diary lines — and the next booked talk. Read only, Klar.
struct SinnePrepView: View {
    let personID: String
    var body: some View { Text("Kommer") }
}

/// "För vården": the questionnaire totals by form, number + date + place. No colours, no verdict words. Klar.
struct SinneForCareView: View {
    let personID: String
    var body: some View { Text("Kommer") }
}

/// What a sheet of the Sinne page shows. One `sheet(item:)` for all of them.
enum SinnePageSheet: Identifiable {
    case note(existing: MindNote?, person: String, kind: String)
    case score(existing: FormScore?, person: String)
    case talk(existing: TimelineEntry?, person: String)
    case prep(person: String)
    case forCare(person: String)
    case visit(String)
    case editVisit(TimelineEntry)
    var id: String {
        switch self {
        case .note(let e, let p, let k): return "note-\(e?.id ?? "new")-\(p)-\(k)"
        case .score(let e, let p): return "score-\(e?.id ?? "new")-\(p)"
        case .talk(let e, let p): return "talk-\(e?.id ?? "new")-\(p)"
        case .prep(let p): return "prep-\(p)"
        case .forCare(let p): return "care-\(p)"
        case .visit(let i): return "visit-\(i)"
        case .editVisit(let e): return "edit-\(e.id)"
        }
    }
}

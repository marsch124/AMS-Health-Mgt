import SwiftUI
import HealthCore

// Small things the visa lane's screens share: the person a single-person screen shows, sheet sizes, one
// line of provenance, and a paragraph that is only there when it has words.

/// A sheet that sits well on the Mac too.
extension View {
    func visaSheetFrame() -> some View {
        #if os(macOS)
        return self.frame(minWidth: 480, minHeight: 560)
        #else
        return self
        #endif
    }
}

/// The ONE person a single-person screen (profile, "Visa på mottagningen") shows: the person on screen, or — when
/// "Vi två" is on screen — the one the reader picks (the operator of this device to begin with).
@MainActor
func visaPerson(_ store: Store, picked: String) -> Person? {
    if !store.showsBoth, let p = store.activePerson { return p }
    return store.data.person(picked) ?? store.data.person(store.device.operatorID) ?? store.data.livePeople.first
}

/// First names of both people, to pick one when "Vi två" is on screen.
struct VisaPersonPicker: View {
    @EnvironmentObject private var store: Store
    @Binding var picked: String
    var body: some View {
        if store.showsBoth, store.data.livePeople.count > 1 {
            Picker("Person", selection: Binding(get: { visaPerson(store, picked: picked)?.id ?? "" }, set: { picked = $0 })) {
                ForEach(store.data.livePeople) { p in Text(p.name.components(separatedBy: " ").first ?? p.name).tag(p.id) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("visa-person-picker")
        }
    }
}

/// "Skrivet av mig · Notion" — the provenance mark with its word and origin.
struct VisaProvenance: View {
    let meta: Meta
    var body: some View {
        MarkLabel(mark: meta.provenance.mark, word: meta.origin.isEmpty ? meta.provenance.label : meta.provenance.label + " · " + meta.origin)
    }
}

/// A heading for a plain list under the visits.
struct VisaListHeading: View {
    let text: String
    let count: Int
    let module: Module
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text(verbatim: "\(text) · \(count)").font(.headline).foregroundStyle(module.ink(scheme)).accessibilityAddTraits(.isHeader)
    }
}

/// The cancel / save pair every editing sheet carries (Escape cancels on the Mac).
struct VisaEditToolbar: ToolbarContent {
    let canSave: Bool
    /// A list with a search is open over the page: Escape and ⌘Return belong to it.
    var waiting = false
    let cancel: () -> Void
    let save: () -> Void
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Avbryt", action: cancel).keyboardShortcut(.cancelAction).disabled(waiting).accessibilityIdentifier("visa-cancel")
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Spara", action: save).disabled(!canSave || waiting).saveKey().accessibilityIdentifier("visa-save")
        }
    }
}

enum VisaStatus {
    static let all: [(key: String, word: String)] = [("planerad", "Planerad"), ("bokad", "Bokad"), ("pagar", "Pågår"), ("klar", "Klar")]
    static func word(_ key: String) -> String { all.first { $0.key == key }?.word ?? key.prefix(1).uppercased() + key.dropFirst() }
}

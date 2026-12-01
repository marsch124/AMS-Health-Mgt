import SwiftUI
import HealthCore

/// 0.11 "ersattning": the "Läs kvitto" flow of a form that has ONE receipt (a visit's fee, a piece of dental work).
/// Reading fills only what the form lets it; nothing is saved or filed before the form's own Spara.
@MainActor final class ReceiptFill: ObservableObject {
    @Published var busy = false
    @Published var note: String?
    @Published private(set) var reading: ReceiptReading?
    private(set) var bytes: Data?
    private(set) var ext = ""
    /// Called once with the reading of the first receipt (on the main thread).
    var onRead: ((ReceiptReading) -> Void)?

    func pick(_ files: [(bytes: Data, ext: String)]) {
        guard let first = files.first else { return }
        bytes = first.bytes; ext = first.ext; busy = true; reading = nil
        let more = files.count > 1 ? "Bara det första kvittot läses här." : nil
        note = more
        Task {
            let o = await KvittoReader.read(first.bytes)
            busy = false
            reading = o.reading
            note = [more, o.note].compactMap { $0 }.joined(separator: " ")
            if note?.isEmpty == true { note = nil }
            onRead?(o.reading)
        }
    }

    /// Files the picked receipt untouched (on Spara only) and returns the paper's id.
    func file(person: String, store: Store) -> String? {
        guard let bytes, let reading else { return nil }
        let id = KvittoReader.file(bytes, ext: ext, reading: reading, person: person, store: store)
        if id == nil { store.showToast("Sparat, men kvittots foto kunde inte sparas i Dokument.") }
        return id
    }
}

/// Under the "Läs kvitto" button: what is going on, and the note from the reading.
struct ReceiptFillStatus: View {
    @ObservedObject var fill: ReceiptFill
    var body: some View {
        if fill.busy {
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Läser kvittot …").font(.footnote).foregroundStyle(.secondary) }
        }
        if let n = fill.note {
            Text(verbatim: n).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kvitto-fill-note")
        }
    }
}

/// "Kvittot visar 650 kr. Använd" — shown when the field already holds something else, so nothing typed is overwritten unseen.
struct ReceiptOffer: View {
    let word: String
    let use: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: word).font(.footnote).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button("Använd", action: use).buttonStyle(.borderless).font(.footnote.weight(.semibold))
        }
    }
}

import SwiftUI
import ImageIO
import HealthCore

/// The card "Hemövningar" of ONE person: today's tick per exercise, the reminder, and the ended ones folded away.
struct KroppsvardPageExercisesCard: View {
    let person: Person
    let title: String
    let open: (KroppsvardPageSheet) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var showEnded = false
    private let m = Modules.module("kroppsvard")

    var body: some View {
        let active = KroppsvardRules.active(store.data, person: person.id)
        let ended = KroppsvardRules.ended(store.data, person: person.id)
        let reminder = KroppsvardRules.time(person.exerciseReminder) == nil ? "av" : person.exerciseReminder
        VaccinCard(module: m, symbol: "figure.flexibility", title: "\(title) · \(active.count)", titleID: "kroppsvard-exercises") {
            VStack(alignment: .leading, spacing: 0) {
                if active.isEmpty {
                    CardLine { Text("Ingen övning i gång.").font(.subheadline).foregroundStyle(.secondary) }
                }
                ForEach(active) { exerciseRow($0) }
                HStack(spacing: 8) {
                    SmallButton(word: "Lägg till övning", module: m, symbol: "plus") { open(.exercise(existing: nil, person: person.id)) }
                        .accessibilityIdentifier("kroppsvard-add-exercise")
                    SmallButton(word: "Påminnelse: " + reminder, module: m, symbol: "bell") { open(.reminder(person: person.id)) }
                        .accessibilityIdentifier("kroppsvard-reminder")
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                if !ended.isEmpty {
                    Divider()
                    DisclosureGroup(isExpanded: $showEnded) {
                        VStack(spacing: 0) { ForEach(ended) { endedRow($0) } }
                    } label: {
                        Text("Avslutade övningar · \(ended.count)").font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6).accessibilityIdentifier("kroppsvard-ended")
                }
            }
        }
    }

    private func exerciseRow(_ e: Exercise) -> some View {
        let done = KroppsvardRules.isDone(e, day: Day.today)
        return CardLine {
            HStack(alignment: .top, spacing: 10) {
                Button { store.put(KroppsvardRules.toggled(e, day: Day.today), in: \.exercises) } label: {
                    Label(done ? "Gjord idag" : "Bocka av", systemImage: done ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline).foregroundStyle(done ? m.ink(scheme) : Color.primary).labelStyle(.titleAndIcon)
                        .frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-ex-tick-\(e.id)")
                Button { open(.exercise(existing: e, person: person.id)) } label: {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: e.name).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                            Text(verbatim: [KroppsvardRules.amountLine(e), BodyZone.words(e.zones)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                            Text(verbatim: KroppsvardRules.weekLine(e)).font(.footnote).foregroundStyle(.secondary)
                            if !e.howTo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                RichNoteView(text: e.howTo, module: m, maxLines: 3).font(.footnote).padding(.top, 2)
                            }
                        }
                        Spacer(minLength: 4)
                        if let id = e.paperIDs.first { KroppsvardPageThumb(paperID: id) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-ex-\(e.id)")
            }
        }
    }

    private func endedRow(_ e: Exercise) -> some View {
        Button { open(.exercise(existing: e, person: person.id)) } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: e.name).font(.subheadline)
                Text(verbatim: [e.startDay.isEmpty ? "" : Day.shown(e.startDay), e.endDay.isEmpty ? "" : "–" + Day.shown(e.endDay)].joined()).font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("kroppsvard-ex-\(e.id)")
    }
}

/// A small picture of an exercise's first paper; a plain paperclip when it is not an image the system can read.
struct KroppsvardPageThumb: View {
    let paperID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Group {
            if let paper = store.data.paper(paperID), let data = store.papers.read(paper), let img = Self.thumbnail(data) {
                Image(decorative: img, scale: 1).resizable().scaledToFill().frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: Mark.original.symbol).foregroundStyle(Modules.module("kroppsvard").ink(scheme)).frame(width: 44, height: 44)
            }
        }
        .accessibilityLabel("Bild till övningen")
    }
    static func thumbnail(_ data: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 132, kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
}

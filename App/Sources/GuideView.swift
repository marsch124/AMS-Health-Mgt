import SwiftUI
import HealthCore

/// "Så fungerar det": one card per part — its picture (a tap shows it bigger) and a few one-sentence lines.
/// The texts are in HealthCore's `Guide.parts`; a part that is not ready is not shown.
struct GuideView: View {
    @State private var big: Guide.Part?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                // 1.5.7: the first line opens the course in the browser.
                Link("Kurs: lär dig appen på en övningsskärm", destination: URL(string: "https://claude.ai/artifact/3ojFo1fqx25Jr979TQY2nK")!)
                    .font(.headline).foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("guide-course")
                Text("Appen i korthet. Varje del har en bild av den riktiga skärmen och några korta rader.").font(.subheadline).foregroundStyle(.secondary)
                ForEach(Guide.shownParts) { part in
                    GuidePartCard(part: part) { big = $0 }
                }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.vertical, 12)
            #if os(macOS)
            .frame(maxWidth: 640, alignment: .leading)
            #endif
        }
        .pictureScroll()
        .frame(maxWidth: .infinity)   // the ground reaches the window's edges also where the column is narrower
        .pageGround()
        .navigationTitle("Så fungerar det")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $big) { GuideViewer(part: $0) }
        .accessibilityIdentifier("guide-view")
    }
}

struct GuidePartCard: View {
    let part: Guide.Part
    var open: (Guide.Part) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(part.title, systemImage: part.symbol).font(.headline).foregroundStyle(part.tint(scheme))
                .accessibilityAddTraits(.isHeader)
            if part.hasPicture {
                let shown = GuideAssets.name(part, scheme) != nil
                VStack(alignment: .leading, spacing: 4) {
                    Button { open(part) } label: { GuidePicture(part: part) }
                        .buttonStyle(.plain)
                        .disabled(!shown)
                        .accessibilityLabel("Bild av \(part.title)")
                        .accessibilityHint(shown ? "Visar bilden större" : "")
                        .accessibilityIdentifier("guide-picture-\(part.key)")
                    if shown {
                        Text(GuidePartCard.biggerWords).font(.footnote.weight(.semibold)).foregroundStyle(part.tint(scheme))
                    }
                }
            }
            GuideLines(part: part)
            if part.kind == .signs { GuideSignsList().padding(.top, 4) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lifted()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guide-part-\(part.key)")
    }

    #if os(macOS)
    static let biggerWords = "Klicka på bilden för att se den större."
    #else
    static let biggerWords = "Tryck på bilden för att se den större."
    #endif
}

/// The part bigger: the picture as wide as the window, its circles and its lines. "Klar" (Escape on the Mac) closes it.
struct GuideViewer: View {
    let part: Guide.Part
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if part.hasPicture { GuidePicture(part: part, fill: true) }
                    GuideLines(part: part, big: true)
                }
                .padding(Look.side)
            }
            .navigationTitle(part.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("guide-viewer-done")
                }
            }
        }
        .accessibilityIdentifier("guide-viewer")
        #if os(macOS)
        .macSheetFrame(minWidth: 520, minHeight: 520)
        #endif
    }
}

/// "Tecken i appen": every mark with its word and meaning, then every colour with its name.
struct GuideSignsList: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PartHeadingPlain(text: "Tecken")
            ForEach(Guide.signs.filter { $0.kind == .mark }) { row($0) }
            PartHeadingPlain(text: "Färger")
            ForEach(Guide.signs.filter { $0.kind == .colour }) { row($0) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guide-signs")
    }

    @ViewBuilder private func row(_ s: Guide.Sign) -> some View {
        let tint = s.mark == .overdue ? Look.overdue(scheme) : Color.primary
        let symbol = Image(systemName: s.symbol ?? "circle").frame(width: 24)
        let words = VStack(alignment: .leading, spacing: 1) {
            Text(s.name).font(.subheadline.weight(.semibold))
            Text(s.meaning).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        HStack(alignment: .top, spacing: 8) {
            if s.kind == .colour, let day = s.dayHex, let night = s.nightHex {
                // A colour is shown as a round swatch, with its word beside it (never the colour alone).
                Circle().fill(Color(hex: scheme == .dark ? night : day)).frame(width: 18, height: 18).frame(width: 24, height: 22)
            } else {
                symbol.foregroundStyle(tint).frame(minHeight: 22)
            }
            words
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(s.name). \(s.meaning)")
        .accessibilityIdentifier("sign-\(s.id)")
    }
}

/// A small neutral heading inside a card.
struct PartHeadingPlain: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }
}

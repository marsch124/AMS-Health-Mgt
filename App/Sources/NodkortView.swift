import SwiftUI
import HealthCore

/// The emergency card of one person — look 2 "Kort" (the owner's pick, 1 Dec 2026): a full-colour band with the name,
/// the allergies as the LARGEST text, then small cards in the order an ambulance crew reads them.
/// Built ONLY from `AllergiRules.card` (the dead-end contract). `locked` = opened from the lock page: the same card,
/// but the foot holds only "Klar" — no print, no guide, no way into the app.
struct NodkortView: View {
    let personID: String
    var locked: Bool = false
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var showGuide = false

    var body: some View {
        let card = AllergiRules.card(store.data, person: personID)
        if locked {
            // Belt and braces: a person who turned "open without unlocking" off is never shown while locked.
            let allowed = store.data.person(personID)?.cardOpen ?? false
            NodkortSheet(card: card, allowed: allowed, locked: true, print: {}, guide: {}, done: { dismiss() })
        } else {
            NodkortSheet(card: card, allowed: true, locked: false, print: { printCard(card) }, guide: { showGuide = true }, done: { dismiss() })
                .sheet(isPresented: $showGuide) { MedicalIDGuide(personID: personID) }
                #if DEBUG
                // Check of the printed page without a print panel: "-nodkortPDF:/path/file.pdf" writes the page there.
                .onAppear {
                    if let path = RunMode.value("nodkortPDF"), let pdf = NodkortPDF.make(card) { try? pdf.write(to: URL(fileURLWithPath: path)) }
                }
                #endif
        }
    }

    /// One A4 page, then the system print panel (it also offers "Spara som PDF").
    private func printCard(_ card: EmergencyCard) {
        guard let pdf = NodkortPDF.make(card) else { return }
        _ = SummaryPDF.print(pdf, jobName: "Nödkort \(card.name) \(Day.today)")
    }
}

/// The card itself. It is handed the finished card and three actions and knows nothing of the store, so the locked
/// card can never reach anything but what it is given.
private struct NodkortSheet: View {
    let card: EmergencyCard
    let allowed: Bool
    let locked: Bool
    let print: () -> Void
    let guide: () -> Void
    let done: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 620
    private let m = Modules.module("allergier")
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    /// The band: day = the part's full colour with white text; night = the light night colour with dark text.
    private var onBand: Color { scheme == .dark ? Color(hex: "1D1D1F") : .white }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    band
                    if allowed { content.padding(.horizontal, Look.side).padding(.top, 10).padding(.bottom, 16) }
                    else {
                        Text("Nödkortet öppnas bara när appen är upplåst.").font(.body).foregroundStyle(.secondary).padding(Look.side)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            foot
        }
        .background(.background)
        .macSheetFrame(minWidth: 620, minHeight: 640)
        .accessibilityIdentifier(locked ? "nodkort-locked" : "nodkort")
    }

    private var band: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("NÖDKORT", systemImage: "cross.case").font(.caption.weight(.bold)).tracking(1).opacity(0.85)
                .accessibilityIdentifier("nodkort-screen")
            Text(verbatim: card.name.isEmpty ? EmergencyCard.notFilled : card.name).font(.title.weight(.bold)).padding(.top, 2)
                .accessibilityIdentifier("nodkort-name")
            if allowed {
                ForEach(NodkortLayout.headLines(card), id: \.self) { Text(verbatim: $0).font(.subheadline).opacity(0.9) }
            }
        }
        .foregroundStyle(onBand)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18).padding(.vertical, 14)
        .background(m.ink(scheme))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading("Överkänslighet", symbol: "allergens")
            allergies
            let boxes = NodkortLayout.boxes(card)
            if wide {
                let cols = NodkortLayout.columns(boxes)
                HStack(alignment: .top, spacing: 8) {
                    VStack(spacing: 8) { ForEach(cols.left) { box($0) } }.frame(maxWidth: .infinity, alignment: .top)
                    VStack(spacing: 8) { ForEach(cols.right) { box($0) } }.frame(maxWidth: .infinity, alignment: .top)
                }
            } else {
                VStack(spacing: 8) { ForEach(boxes) { box($0) } }
            }
        }
    }

    private func heading(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme)).accessibilityAddTraits(.isHeader)
    }

    /// The largest text on the page: the substance large and bold, the rest in normal size beside it.
    private var allergies: some View {
        VStack(alignment: .leading, spacing: 6) {
            if card.allergies.isEmpty && !card.noKnownDrugAllergies {
                Text(EmergencyCard.notFilled).font(.title2).foregroundStyle(.secondary)
            }
            ForEach(card.allergies) { a in
                let detail = NodkortLayout.allergyDetail(a)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { allergyName(a); Text(verbatim: detail).font(.body) }
                    VStack(alignment: .leading, spacing: 0) { allergyName(a); Text(verbatim: detail).font(.body).fixedSize(horizontal: false, vertical: true) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("nodkort-allergy-\(a.id)")
            }
            if card.noKnownDrugAllergies {
                Text(EmergencyCard.noDrugAllergies).font(.title2.weight(.semibold))
            }
        }
        .padding(.bottom, 4)
        .accessibilityIdentifier("nodkort-allergies")
    }

    private func allergyName(_ a: CardAllergy) -> some View {
        // "ANAFYLAXI" in bold words, never red: red means only "Försenad" in this app.
        let name = Text(verbatim: a.substance).font(.title.weight(.bold))
        return a.anaphylaxis ? Text("\(Text("ANAFYLAXI").font(.title2.weight(.heavy))) \(name)") : name
    }

    private func box(_ b: NodkortBox) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            heading(b.heading, symbol: b.symbol)
            ForEach(Array(b.items.enumerated()), id: \.offset) { _, item in line(item, small: b.small) }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .vaccinCardLook()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nodkort-box-\(b.key)")
    }

    private func line(_ item: NodkortItem, small: Bool) -> some View {
        let font: Font = small ? .subheadline : .body
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: item.main).font(item.bold ? font.weight(.semibold) : font).foregroundStyle(item.grey ? .secondary : .primary)
                if !item.detail.isEmpty { Text(verbatim: item.detail).font(font).foregroundStyle(.secondary) }
            }
            if !item.phone.isEmpty {
                if let url = NodkortLayout.phoneURL(item.phone) {
                    Link(destination: url) { Text(verbatim: item.phone).font(font) }
                        .foregroundStyle(m.ink(scheme))
                        .accessibilityLabel(Text(verbatim: "Ring \(item.main), \(item.phone)"))
                } else {
                    Text(verbatim: item.phone).font(font)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(EmergencyCard.footer).font(.footnote).foregroundStyle(.secondary)
            // Side by side; stacked at the largest text sizes and on a narrow iPhone when three would not fit.
            if typeSize.isAccessibilitySize || (!locked && width < 440) { VStack(spacing: 8) { buttons } }
            else { HStack(spacing: 8) { buttons } }
        }
        .padding(.horizontal, Look.side).padding(.top, 10).padding(.bottom, 14)
        .background(.background)
        .overlay(alignment: .top) { Divider() }
    }

    /// All the same width and height, SF Symbol + word. Locked: only "Klar".
    @ViewBuilder private var buttons: some View {
        if !locked {
            Button(action: print) { Label("Skriv ut", systemImage: "printer") }
                .buttonStyle(NodkortButtonStyle(module: m, main: false)).accessibilityIdentifier("nodkort-print")
            Button(action: guide) { Label("Medicinskt ID …", systemImage: "heart.text.square") }
                .buttonStyle(NodkortButtonStyle(module: m, main: false)).accessibilityIdentifier("nodkort-medicalid")
        }
        Button(action: done) { Label("Klar", systemImage: "checkmark") }
            .buttonStyle(NodkortButtonStyle(module: m, main: true))
            .keyboardShortcut(.cancelAction)     // Escape closes too
            .accessibilityIdentifier("nodkort-done")
    }
}

/// The card's foot buttons: the main one full colour (night: the light night colour with dark text, like the band),
/// the others outlined in the part's colour — all the same size.
struct NodkortButtonStyle: ButtonStyle {
    let module: Module
    let main: Bool
    @Environment(\.colorScheme) private var scheme
    func makeBody(configuration: Configuration) -> some View {
        let ink = module.ink(scheme)
        configuration.label
            .font(.headline)
            .lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(main ? (scheme == .dark ? Color(hex: "1D1D1F") : .white) : ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(main ? ink.opacity(configuration.isPressed ? 0.8 : 1) : Color.clear, in: RoundedRectangle(cornerRadius: Look.corner))
            .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(ink, lineWidth: main ? 0 : 1))
            .contentShape(RoundedRectangle(cornerRadius: Look.corner))
    }
}

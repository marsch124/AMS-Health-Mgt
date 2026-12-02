import SwiftUI
import HealthCore

/// "Visa för audionomen": one calm page to show an audiologist or doctor — the latest clinic test per ear with its values, the first test and the change since,
/// hearing aids, ear problems and loud days. Facts as written, nothing judged, no colour for a value (never red or amber).
/// "Skriv ut" and "Dela som PDF" make the same page as A4.
struct HorselDoctorView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var pdfURL: URL?
    private let m = Modules.module("horsel")

    var body: some View {
        let page = HearingRules.doctorPage(store.data, person: personID, today: Day.today)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // In the page, not the toolbar: a Mac sheet does not show a primary toolbar item.
                        SmallButton(word: "Skriv ut", module: m, symbol: "printer") { printPage(page) }.accessibilityIdentifier("horsel-doctor-print")
                        if let pdfURL {
                            ShareLink(item: pdfURL) {
                                Label("Dela som PDF", systemImage: "square.and.arrow.up").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme)))
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("horsel-doctor-share")
                        }
                    }
                    card("Senaste hörseltest" + (page.latest.isEmpty ? "" : " · " + page.latest), "ear.fill", page.latestRows, "Inget hörseltest från kliniken inskrivet.", id: "horsel-doctor-latest")
                    if !page.first.isEmpty {
                        card("Första hörseltestet · " + page.first, "clock.arrow.circlepath", page.firstRows + page.changes, "", id: "horsel-doctor-first")
                    }
                    card("Hörapparater", "ear.badge.waveform", page.aids, "Inga hörapparater inskrivna.", id: "horsel-doctor-aids")
                    card("Tinnitus och öronbesvär", "waveform", page.problems, "Inga öronbesvär inskrivna.", id: "horsel-doctor-problems")
                    card("Buller och hörselskydd", "speaker.wave.3.fill", page.noise.isEmpty ? [] : [page.noise], "Inga höga dagar inskrivna.", id: "horsel-doctor-noise")
                    Text(HearingRules.footer).font(.footnote).foregroundStyle(.secondary)
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Visa för audionomen")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("horsel-doctor-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 640)
        .task { pdfURL = makeFile(page) }
        .accessibilityIdentifier("horsel-doctor")
        #if DEBUG
        // Check of the printed pages without a print panel: "-horselPDF:/path/file.pdf" writes the PDF there.
        .onAppear {
            if let path = RunMode.value("horselPDF"), let pdf = HorselDoctorPDF.make(page, person: store.name(of: personID)) { try? pdf.write(to: URL(fileURLWithPath: path)) }
        }
        #endif
    }

    private func card(_ title: String, _ symbol: String, _ lines: [String], _ none: String, id: String) -> some View {
        VaccinCard(module: m, symbol: symbol, title: title, titleID: id) {
            VStack(alignment: .leading, spacing: 4) {
                if lines.isEmpty { Text(verbatim: none).font(.subheadline).foregroundStyle(.secondary) }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in Text(verbatim: l).font(.subheadline) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    private func makeFile(_ page: HearingDoctorPage) -> URL? {
        guard let data = HorselDoctorPDF.make(page, person: store.name(of: personID)) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Hörsel för audionomen \(store.name(of: personID)) \(Day.today).pdf")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    private func printPage(_ page: HearingDoctorPage) {
        let name = store.name(of: personID)
        guard let pdf = HorselDoctorPDF.make(page, person: name) else { return }
        _ = SummaryPDF.print(pdf, jobName: "Hörsel — för audionomen \(name) \(Day.today)")
    }
}

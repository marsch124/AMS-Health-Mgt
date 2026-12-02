import SwiftUI
import HealthCore

/// "Visa för läkaren": one calm page to show a doctor — the last 30 nights in plain figures, sleep problems and what was tried,
/// snoring and breathing, aids and studies, and the sleep medicines in use. Facts as written, nothing judged, no colour for a night.
/// "Skriv ut" and "Dela som PDF" make the same page as A4.
struct SomnDoctorView: View {
    let personID: String
    /// The nights read from Garmin when the page opened (never stored).
    let nights: [SleepNight]
    /// Nights from the Morning app (Martin only): only their dream count reaches the page.
    var morning: [MorningNight] = []
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var pdfURL: URL?
    private let m = Modules.module("somn")

    var body: some View {
        let page = SleepRules.doctorPage(store.data, person: personID, nights: nights, today: Day.today, morning: morning)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // In the page, not the toolbar: a Mac sheet does not show a primary toolbar item.
                        SmallButton(word: "Skriv ut", module: m, symbol: "printer") { printPage(page) }.accessibilityIdentifier("somn-doctor-print")
                        if let pdfURL {
                            ShareLink(item: pdfURL) {
                                Label("Dela som PDF", systemImage: "square.and.arrow.up").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme)))
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("somn-doctor-share")
                        }
                    }
                    card("Sömn, senaste 30 nätterna" + (page.nights > 0 ? " · \(page.nights) nätter" : ""), "moon.zzz.fill", page.summary, "Inga nätter från Garmin att visa.", id: "somn-doctor-summary")
                    card("Sömnproblem och vad jag provat", "bed.double.fill", page.problems, "Inga sömnproblem inskrivna.", id: "somn-doctor-problems")
                    card("Snarkning och andning", "waveform", page.snoring, "Inga anteckningar om snarkning.", id: "somn-doctor-snoring")
                    card("Hjälpmedel och utredningar", "lungs.fill", page.aids, "Inga hjälpmedel inskrivna.", id: "somn-doctor-aids")
                    card("Läkemedel för sömn i bruk", "pills", page.medicines, "Inga läkemedel för sömn i bruk.", id: "somn-doctor-meds")
                    Text(SleepRules.footer).font(.footnote).foregroundStyle(.secondary)
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Visa för läkaren")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("somn-doctor-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 640)
        .task { pdfURL = makeFile(page) }
        .accessibilityIdentifier("somn-doctor")
        #if DEBUG
        // Check of the printed pages without a print panel: "-somnPDF:/path/file.pdf" writes the PDF there.
        .onAppear {
            if let path = RunMode.value("somnPDF"), let pdf = SomnDoctorPDF.make(page, person: store.name(of: personID)) { try? pdf.write(to: URL(fileURLWithPath: path)) }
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

    private func makeFile(_ page: SleepDoctorPage) -> URL? {
        guard let data = SomnDoctorPDF.make(page, person: store.name(of: personID)) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Sömn för läkaren \(store.name(of: personID)) \(Day.today).pdf")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    private func printPage(_ page: SleepDoctorPage) {
        let name = store.name(of: personID)
        guard let pdf = SomnDoctorPDF.make(page, person: name) else { return }
        _ = SummaryPDF.print(pdf, jobName: "Sömn — för läkaren \(name) \(Day.today)")
    }
}

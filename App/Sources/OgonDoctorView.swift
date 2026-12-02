import SwiftUI
import HealthCore

/// "Visa för optikern": one calm page to show an audiologist or doctor — the latest clinic eye test with its values, the first test and the change since,
/// glasses and lenses, eye problems and screen days. Facts as written, nothing judged, no colour for a value (never red or amber).
/// "Skriv ut" and "Dela som PDF" make the same page as A4.
struct OgonDoctorView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var pdfURL: URL?
    private let m = Modules.module("ogon")

    var body: some View {
        let page = EyeRules.doctorPage(store.data, person: personID, today: Day.today)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // In the page, not the toolbar: a Mac sheet does not show a primary toolbar item.
                        SmallButton(word: "Skriv ut", module: m, symbol: "printer") { printPage(page) }.accessibilityIdentifier("ogon-doctor-print")
                        if let pdfURL {
                            ShareLink(item: pdfURL) {
                                Label("Dela som PDF", systemImage: "square.and.arrow.up").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme)))
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("ogon-doctor-share")
                        }
                    }
                    card("Senaste synprov" + (page.latest.isEmpty ? "" : " · " + page.latest), "eye.fill", page.latestRows, "Inget synprov från optikern inskrivet.", id: "ogon-doctor-latest")
                    if !page.first.isEmpty {
                        card("Första synprovet · " + page.first, "clock.arrow.circlepath", page.firstRows + page.changes, "", id: "ogon-doctor-first")
                    }
                    card("Glasögon och linser", "eyeglasses", page.glasses, "Inga glasögon inskrivna.", id: "ogon-doctor-glasses")
                    card("Ögonbesvär", "eye.trianglebadge.exclamationmark", page.problems, "Inga ögonbesvär inskrivna.", id: "ogon-doctor-problems")
                    card("Skärm och vila", "display", page.screen.isEmpty ? [] : [page.screen], "Inga skärmdagar inskrivna.", id: "ogon-doctor-screen")
                    Text(EyeRules.footer).font(.footnote).foregroundStyle(.secondary)
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Visa för optikern")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("ogon-doctor-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 640)
        .task { pdfURL = makeFile(page) }
        .accessibilityIdentifier("ogon-doctor")
        #if DEBUG
        // Check of the printed pages without a print panel: "-ogonPDF:/path/file.pdf" writes the PDF there.
        .onAppear {
            if let path = RunMode.value("ogonPDF"), let pdf = OgonDoctorPDF.make(page, person: store.name(of: personID)) { try? pdf.write(to: URL(fileURLWithPath: path)) }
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

    private func makeFile(_ page: EyeDoctorPage) -> URL? {
        guard let data = OgonDoctorPDF.make(page, person: store.name(of: personID)) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Ögon för optikern \(store.name(of: personID)) \(Day.today).pdf")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    private func printPage(_ page: EyeDoctorPage) {
        let name = store.name(of: personID)
        guard let pdf = OgonDoctorPDF.make(page, person: name) else { return }
        _ = SummaryPDF.print(pdf, jobName: "Ögon — för optikern \(name) \(Day.today)")
    }
}

import SwiftUI
import HealthCore

/// "Visa för dietisten": one calm page to show a dietitian or doctor — the plan, diets, supplements, nutrient values, weight and
/// the last 14 days of the diary with the symptom line. Facts as written, nothing judged, no colour for what was eaten.
/// "Skriv ut" and "Dela som PDF" make the same page as A4.
struct KostDoctorView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var pdfURL: URL?
    private let m = Modules.module("kost")

    var body: some View {
        let page = KostRules.doctorPage(store.data, person: personID, today: Day.today)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // In the page, not the toolbar: a Mac sheet does not show a primary toolbar item.
                        SmallButton(word: "Skriv ut", module: m, symbol: "printer") { printPage(page) }.accessibilityIdentifier("kost-doctor-print")
                        if let pdfURL {
                            ShareLink(item: pdfURL) {
                                Label("Dela som PDF", systemImage: "square.and.arrow.up").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme)))
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("kost-doctor-share")
                        }
                    }
                    card("Min matplan" + (page.planSince.isEmpty ? "" : " · sedan " + Day.shown(page.planSince)), "list.bullet.clipboard", page.plan, "Ingen matplan inskriven.", id: "kost-doctor-plan")
                    card("Kost på ordination", "stethoscope", page.diets, "Ingen kost på ordination inskriven.", id: "kost-doctor-diets")
                    card("Kosttillskott", "pills", page.supplements, "Inga kosttillskott inskrivna.", id: "kost-doctor-supps")
                    card("Näringsvärden", "drop", page.nutrients, "Inga näringsvärden i blodproverna.", id: "kost-doctor-nutrients")
                    card("Vikt", "scalemass", [page.weight], "", id: "kost-doctor-weight")
                    card("Dagbok, senaste 14 dagarna", "fork.knife", page.diary, "Inga måltider skrivna.", id: "kost-doctor-diary")
                    if !page.symptomLine.isEmpty {
                        Text(verbatim: "Det jag skrivit efter maten: " + page.symptomLine).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kost-doctor-symptoms")
                    }
                    Text(KostRules.planFooter).font(.footnote).foregroundStyle(.secondary)
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Visa för dietisten")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("kost-doctor-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 640)
        .task { pdfURL = makeFile(page) }
        .accessibilityIdentifier("kost-doctor")
        #if DEBUG
        // Check of the printed pages without a print panel: "-kostPDF:/path/file.pdf" writes the PDF there.
        .onAppear {
            if let path = RunMode.value("kostPDF"), let pdf = KostDoctorPDF.make(page, person: store.name(of: personID)) { try? pdf.write(to: URL(fileURLWithPath: path)) }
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

    private func makeFile(_ page: KostDoctorPage) -> URL? {
        guard let data = KostDoctorPDF.make(page, person: store.name(of: personID)) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Kost för dietisten \(store.name(of: personID)) \(Day.today).pdf")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    private func printPage(_ page: KostDoctorPage) {
        let name = store.name(of: personID)
        guard let pdf = KostDoctorPDF.make(page, person: name) else { return }
        _ = SummaryPDF.print(pdf, jobName: "Kost — för dietisten \(name) \(Day.today)")
    }
}

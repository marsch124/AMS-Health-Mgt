import SwiftUI
import HealthCore

/// "Visa för hudläkaren": one calm screen to show a skin doctor — every followed mark, the first photo beside the latest
/// with Claude's notes when there are any, sunburns by year with the skin type, and the flare-ups of the last 12 months with
/// what helped. Facts as written, nothing judged. "Skriv ut" and "Dela som PDF" make as many A4 pages as the photos need.
struct HudDoctorView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var pdfURL: URL?
    private let m = Modules.module("hud")

    var body: some View {
        let page = HudRules.doctorPage(store.data, person: personID)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(verbatim: store.name(of: personID)).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        // In the page, not the toolbar: a Mac sheet does not show a primary toolbar item.
                        SmallButton(word: "Skriv ut", module: m, symbol: "printer") { printPage(page) }.accessibilityIdentifier("hud-doctor-print")
                        if let pdfURL {
                            ShareLink(item: pdfURL) {
                                Label("Dela som PDF", systemImage: "square.and.arrow.up").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                                    .padding(.horizontal, 10).padding(.vertical, 3).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme)))
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("hud-doctor-share")
                        }
                    }
                    summaryCard(page)
                    marksCard(page)
                    burnsCard(page)
                    flaresCard(page)
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .navigationTitle("Visa för hudläkaren")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-doctor-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 640)
        .task { pdfURL = makeFile(page) }
        .accessibilityIdentifier("hud-doctor")
        #if DEBUG
        // Check of the printed pages without a print panel: "-hudPDF:/path/file.pdf" writes the PDF there.
        .onAppear {
            if let path = RunMode.value("hudPDF"), let pdf = HudDoctorPDF.make(page, person: store.name(of: personID), store: store) { try? pdf.write(to: URL(fileURLWithPath: path)) }
        }
        #endif
    }

    private func summaryCard(_ page: HudDoctorPage) -> some View {
        VaccinCard(module: m, symbol: "person.text.rectangle", title: "Sammanfattning", titleID: "hud-doctor-summary") {
            VStack(alignment: .leading, spacing: 4) {
                line("Hudtyp", page.skinType.replacingOccurrences(of: "Hudtyp ", with: ""))
                line("Märken som följs", String(page.marks.count))
                line("Senaste hudläkarbesök", page.lastDoctor.isEmpty ? "Inget inskrivet" : Day.shown(page.lastDoctor))
            }
            .padding(12)
        }
    }
    private func line(_ k: String, _ v: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) { Text(verbatim: k + ":").font(.subheadline).foregroundStyle(.secondary); Text(verbatim: v).font(.subheadline.weight(.semibold)) }
    }

    private func marksCard(_ page: HudDoctorPage) -> some View {
        VaccinCard(module: m, symbol: "circle.dotted", title: "Märken · \(page.marks.count)", titleID: "hud-doctor-marks") {
            VStack(spacing: 0) {
                if page.marks.isEmpty { Text("Inga märken inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(page.marks) { row($0) }
            }
        }
    }

    private func row(_ r: HudDoctorPage.MarkRow) -> some View {
        CardLine {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: r.mark.name).font(.subheadline.weight(.semibold))
                Text(verbatim: HudRules.placeLine(r.mark) + " · följs sedan " + Day.shown(r.mark.firstDay)).font(.footnote).foregroundStyle(.secondary)
                if let first = r.first {
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
                    layout {
                        photo(first, caption: "Första · " + Day.shown(first.day))
                        if let latest = r.latest { photo(latest, caption: "Senaste · " + Day.shown(latest.day)) }
                    }
                    if r.latest == nil { Text("Bara ett foto än.").font(.footnote).foregroundStyle(.secondary) }
                } else {
                    Text("Inget foto än.").font(.footnote).foregroundStyle(.secondary)
                }
                if let c = r.compared {
                    VStack(alignment: .leading, spacing: 3) {
                        MarkLabel(mark: .compared)
                        ForEach(Array(c.changes.enumerated()), id: \.offset) { _, t in Text(verbatim: "• " + t).font(.footnote) }
                        Text(verbatim: ["a", "b", "c", "d", "e"].map { k in "\(k.uppercased()): \(c.abcde[k] ?? "kan inte ses")" }.joined(separator: " · ")).font(.footnote)
                        Text(verbatim: SkinComparePrompt.footer).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityIdentifier("hud-doctor-mark-\(r.mark.id)")
        }
    }

    private func photo(_ p: SkinPhoto, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HudPhotoView(photo: p, showDay: false).frame(maxWidth: 240).clipShape(RoundedRectangle(cornerRadius: 8))
            Text(verbatim: caption).font(.caption).monospacedDigit().foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func burnsCard(_ page: HudDoctorPage) -> some View {
        VaccinCard(module: m, symbol: "sun.max", title: "Solbrännor per år", titleID: "hud-doctor-burns") {
            VStack(alignment: .leading, spacing: 4) {
                if page.sunburnsByYear.isEmpty { Text("Inga solbrännor inskrivna.").font(.subheadline).foregroundStyle(.secondary) }
                ForEach(page.sunburnsByYear, id: \.self) { Text(verbatim: $0).font(.subheadline) }
                Text(verbatim: page.skinType).font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    private func flaresCard(_ page: HudDoctorPage) -> some View {
        VaccinCard(module: m, symbol: "waveform.path.ecg", title: "Besvär senaste 12 månaderna · \(page.flares.count)", titleID: "hud-doctor-flares") {
            VStack(spacing: 0) {
                if page.flares.isEmpty { Text("Inga besvär inskrivna senaste 12 månaderna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(page.flares) { f in
                    CardLine {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: f.line).font(.subheadline.weight(.semibold))
                            if !f.flare.zones.isEmpty { Text(verbatim: BodyZone.words(f.flare.zones)).font(.footnote).foregroundStyle(.secondary) }
                            if !f.used.isEmpty { Text(verbatim: "Använt: " + f.used).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    // MARK: PDF

    private func makeFile(_ page: HudDoctorPage) -> URL? {
        guard let data = HudDoctorPDF.make(page, person: store.name(of: personID), store: store) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Hud för hudläkaren \(store.name(of: personID)) \(Day.today).pdf")
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    private func printPage(_ page: HudDoctorPage) {
        let name = store.name(of: personID)
        guard let pdf = HudDoctorPDF.make(page, person: name, store: store) else { return }
        _ = SummaryPDF.print(pdf, jobName: "Hud — för hudläkaren \(name) \(Day.today)")
    }
}

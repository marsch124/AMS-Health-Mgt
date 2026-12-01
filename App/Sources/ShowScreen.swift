import SwiftUI
import HealthCore
#if os(iOS)
import UIKit
#endif

/// "Visa på mottagningen": a clean, large, calm view of ONE person, to hold up at the clinic. No editing,
/// works offline, shows nothing but this person's own things — each with its day and where it came from.
struct ShowScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("tidslinje")
    @State private var picked = ""
    @State private var pdfURL: URL?
    @State private var printProblem = false

    var body: some View {
        let person = visaPerson(store, picked: picked)
        let summary = person.map { Summary.build(store.data, person: $0.id, today: Day.today) }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VisaPersonPicker(picked: $picked)
                if let s = summary {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.fullName).font(.largeTitle.weight(.bold)).accessibilityIdentifier("visa-name")
                        if !s.ageLine.isEmpty { Text(s.ageLine).font(.title3).foregroundStyle(.secondary) }
                        if s.hasPersonnummer { Text(s.personnummer).font(.title3).foregroundStyle(.secondary) }
                    }
                    // 0.10: the order a GP reads — problems, then the strip (medicines and hypersensitivity, where Swedish
                    // records put "Uppmärksamhetsinformation"), then blood values, what changed, my questions, vaccinations.
                    if let b = s.section("besvar") { block(b, strip: false).accessibilityIdentifier("visa-problems") }
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(["lakemedel", "overkanslighet"], id: \.self) { k in if let sec = s.section(k) { block(sec, strip: true) } }
                    }
                    .padding(14)
                    .background(module.ink(scheme).opacity(0.12), in: RoundedRectangle(cornerRadius: Look.corner))
                    .overlay(RoundedRectangle(cornerRadius: Look.corner).stroke(module.ink(scheme), lineWidth: 2))
                    .accessibilityIdentifier("visa-strip")
                    if let sec = s.section("blodprov") { block(sec, strip: false).accessibilityIdentifier("visa-labs") }
                    if let sec = s.section("andrat") { block(sec, strip: false).accessibilityIdentifier("visa-changed") }
                    if let sec = s.section("fragor") { block(sec, strip: false).accessibilityIdentifier("visa-questions") }
                    if let sec = s.section("vaccin") { block(sec, strip: false).accessibilityIdentifier("visa-vaccines") }
                    Text(Summary.heredityLine).font(.title3)
                    Text(Disclaimer.line).font(.callout).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Button { printPage(s) } label: { Label("Skriv ut", systemImage: "printer").frame(maxWidth: .infinity, minHeight: 44) }
                            .buttonStyle(MainButtonStyle(module: module)).frame(maxWidth: .infinity).keyboardShortcut("p", modifiers: .command).accessibilityIdentifier("visa-print")
                        if let url = pdfURL {
                            ShareLink(item: url) { Label("Dela som PDF", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 44) }
                                .buttonStyle(MainButtonStyle(module: module)).frame(maxWidth: .infinity).accessibilityIdentifier("visa-share")
                        }
                    }
                    .padding(.top, 4)
                } else {
                    ContentUnavailableView("Ingen person än", systemImage: "person")
                }
            }
            .padding(Look.side)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        // Large and calm: never smaller than "xLarge", also when the reader's own size is smaller.
        .dynamicTypeSize(DynamicTypeSize.xLarge...)
        .pictureScroll()
        .navigationTitle("Visa på mottagningen")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #endif
        .task(id: summary) { pdfURL = summary.flatMap { SummaryPDF.file(for: $0) } }
        .onDisappear { if let u = pdfURL { try? FileManager.default.removeItem(at: u) } }
        .alert("Utskriften gick inte att göra", isPresented: $printProblem) { Button("Klar", role: .cancel) {} }
    }

    private func block(_ section: SummarySection, strip: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(section.title).font(strip ? .headline : .title2.weight(.semibold)).foregroundStyle(module.ink(scheme)).accessibilityAddTraits(.isHeader)
            if section.lines.isEmpty { Text(section.emptyNote).font(.title3).foregroundStyle(.secondary) }
            ForEach(Array(section.lines.enumerated()), id: \.offset) { _, l in
                VStack(alignment: .leading, spacing: 0) {
                    Text(l.text).font(.title3.weight(strip ? .semibold : .regular))
                    Text(l.detail).font(.callout).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func printPage(_ s: Summary) {
        guard let data = SummaryPDF.data(for: s), SummaryPDF.print(data, jobName: "Sammanställning") else { printProblem = true; return }
    }
}

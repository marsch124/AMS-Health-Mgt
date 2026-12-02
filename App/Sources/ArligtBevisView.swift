import SwiftUI
import HealthCore

/// "Årligt bevis" (1.0): once a year the app writes a fresh safety copy, reads it back and compares every original paper
/// with its fingerprint. Nothing in the records is changed. `preset` shows a ready-made report (pictures only).
struct ArligtBevisView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("dokument")

    @State private var report: ProofReport?
    @State private var running = false

    init(preset: ProofReport? = nil) { _report = State(initialValue: preset) }

    var body: some View {
        NavigationStack {
            Form {
                if let report {
                    Section {
                        Text(verbatim: ProofRules.headline(report)).font(.headline).accessibilityIdentifier("bevis-headline")
                        ForEach(ProofRules.lines(report)) { line in row(line) }
                        let advice = ProofRules.advice(report)
                        if !advice.isEmpty { Text(verbatim: advice).font(.subheadline).accessibilityIdentifier("bevis-advice") }
                    }
                } else {
                    Section {
                        Text("En ny säkerhetskopia skrivs och läses tillbaka, post för post.")
                        Text("Varje originalpapper läses och jämförs med avtrycket från när det sparades.")
                        Text("Inget ändras i dina uppgifter.")
                    }
                    .font(.subheadline)
                    Section {
                        Text(verbatim: Safety.proofLine(last: store.data.settings.lastRestoreProofAt)).font(.footnote).foregroundStyle(.secondary)
                        if !store.data.settings.lastRestoreProofNote.isEmpty {
                            Text(verbatim: store.data.settings.lastRestoreProofNote).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    if running {
                        HStack(spacing: 8) { ProgressView(); Text("Läser tillbaka…").font(.subheadline) }
                            .accessibilityElement(children: .combine).accessibilityIdentifier("bevis-running")
                    }
                    Button { Task { await run() } } label: {
                        Label(report == nil ? "Kör beviset" : "Kör igen", systemImage: "checkmark.shield").frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(MainButtonStyle(module: m)).disabled(running)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    .accessibilityIdentifier("bevis-run")
                }
                if report != nil {
                    let export = ProofRules.exportLine(last: store.data.settings.lastExportAt)
                    Section("Kopian utanför iCloud") {
                        Text(verbatim: export.text).font(.subheadline).foregroundStyle(export.old ? Look.missing(scheme) : Color.primary)
                            .accessibilityIdentifier("bevis-export-line")
                        SmallButton(word: "Gör en krypterad export", module: m, symbol: "lock.doc") {
                            dismiss()
                            store.showToast("Exporten finns längre ned under Exportera.")
                        }
                        .accessibilityIdentifier("bevis-export")
                    }
                }
            }
            .formStyle(.grouped).navigationTitle("Årligt bevis")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("bevis-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 520)
        .accessibilityIdentifier("bevis-sheet")
    }

    private func row(_ line: ProofRules.Line) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(verbatim: line.text).font(.subheadline)
            } icon: {
                switch line.tone {
                case .good: Image(systemName: Mark.done.symbol).foregroundStyle(m.ink(scheme))
                case .missing: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Look.missing(scheme))
                case .plain: Image(systemName: "info.circle").foregroundStyle(.secondary)
                }
            }
            if !line.titles.isEmpty {
                ForEach(Array(line.titles.prefix(8)), id: \.self) { Text(verbatim: $0).font(.footnote).foregroundStyle(.secondary).padding(.leading, 28) }
                if line.titles.count > 8 { Text("och \(line.titles.count - 8) till").font(.footnote).foregroundStyle(.secondary).padding(.leading, 28) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func run() async {
        running = true
        report = await store.runYearlyProof()
        running = false
    }
}

import SwiftUI
import ImageIO
import HealthCore

/// The two choices for a paper that could not be masked: "Skicka ändå" (only after seeing the page) or "Läs inte".
/// Shown in the import tray and under Dokument › Att göra klart.
struct SafetyUnmaskedChoice: View {
    let paperID: String
    @ObservedObject private var engine = ImportEngine.shared
    @State private var looking = false

    var body: some View {
        HStack(spacing: 16) {
            Button("Se sidan och skicka ändå…") { looking = true }
                .buttonStyle(.borderless).frame(minHeight: 44).accessibilityIdentifier("unmasked-look")
            Button("Läs inte") { engine.keepUnread(paperID) }
                .buttonStyle(.borderless).frame(minHeight: 44).accessibilityIdentifier("unmasked-keep")
        }
        .font(.footnote)
        .sheet(isPresented: $looking) { SafetyUnmaskedSheet(paperID: paperID) }
    }
}

/// The pages exactly as they would be sent (with whatever black boxes the device could place), a plain sentence
/// about the risk, and the choice. Nothing is sent from here until "Skicka ändå".
struct SafetyUnmaskedSheet: View {
    let paperID: String
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared
    @Environment(\.dismiss) private var dismiss
    @State private var pages: [CGImage] = []
    @State private var loading = true
    private let m = Modules.module("dokument")

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MarkLabel(mark: .unmasked)
                    Text("Personnumret kan synas på sidan när den skickas för läsning. Titta på sidan nedan innan du väljer.")
                        .font(.body)
                        .accessibilityIdentifier("unmasked-warning")
                    Text("Svarta rutor är det enheten hittade och döljer. Det som inte är svart skickas som det står.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section {
                    if loading { ProgressView() }
                    else if pages.isEmpty { Text("Sidan gick inte att visa. Inget skickas.").foregroundStyle(.secondary) }
                    ForEach(pages.indices, id: \.self) { i in
                        Image(decorative: pages[i], scale: 1)
                            .resizable().scaledToFit()
                            .accessibilityLabel("Sida \(i + 1) som den skulle skickas")
                    }
                } header: { PartHeading(text: store.data.paper(paperID)?.title ?? "Dokument", module: m) }
                Section {
                    Button { engine.sendAnyway(paperID); dismiss() } label: { Text("Skicka ändå") }
                        .buttonStyle(MainButtonStyle(module: m))
                        .disabled(pages.isEmpty)
                        .accessibilityIdentifier("unmasked-send")
                    Button("Läs inte") { engine.keepUnread(paperID); dismiss() }
                        .frame(minHeight: 44).accessibilityIdentifier("unmasked-keep-sheet")
                }
            }
            .navigationTitle("Kunde inte maskeras")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("unmasked-cancel") } }
            .task { await load() }
        }
        .accessibilityIdentifier("unmasked-sheet")
        #if os(macOS)
        .macSheetFrame(minWidth: 560, minHeight: 640)
        #endif
    }

    private func load() async {
        guard let paper = store.data.paper(paperID), let bytes = store.papers.read(paper) else { loading = false; return }
        let jpegs = await Task.detached(priority: .userInitiated) { ImportPages.prepare(bytes).jpegs }.value
        pages = jpegs.compactMap { d in CGImageSourceCreateWithData(d as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
        loading = false
    }
}

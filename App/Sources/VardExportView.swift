import SwiftUI
import UniformTypeIdentifiers
import HealthCore

/// "Exportera för vården": one person's records as an international patient summary file (FHIR / IPS, JSON).
/// Nothing is stored; the file is made when "Spara fil" is tapped.
struct VardExportView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("lakemedel")

    @State private var person: String
    @State private var withNumber = false
    @State private var saving = false
    @State private var file = VardJSONDocument(data: Data())
    @State private var fileName = "patientsammanfattning.json"
    @State private var problem = ""

    init(personID: String) { _person = State(initialValue: personID) }

    private var parts: [Fhir.Part] { Fhir.parts(store.data, person: person) }
    private var hasNumber: Bool { !(store.data.person(person)?.personnummer ?? "").isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                if store.data.livePeople.count > 1 {
                    Picker("Person", selection: $person) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }
                        .accessibilityIdentifier("vardexport-person")
                }
                Section {
                    Text("En patientsammanfattning i vårdens internationella format (FHIR, International Patient Summary). Filen kan läsas in av vårdsystem och appar som kan formatet — den är inte gjord för att läsas av en människa; till det finns Skriv ut och PDF.").font(.footnote).foregroundStyle(.secondary)
                    Text(Fhir.statement).font(.footnote).foregroundStyle(.secondary)
                }
                Section("Det här kommer med") {
                    ForEach(parts) { p in
                        HStack(spacing: 6) {
                            Text(verbatim: p.title).font(.subheadline)
                            if p.count > 0 { Text(verbatim: "· \(p.count)").font(.subheadline.weight(.semibold)).monospacedDigit() }
                            else { Text(verbatim: "· \(p.emptyWord)").font(.subheadline).foregroundStyle(.secondary) }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Section("Kommer inte med") {
                    Text(verbatim: Fhir.leftOut.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                }
                Section {
                    Toggle("Ta med personnummer", isOn: $withNumber).disabled(!hasNumber)
                        .accessibilityIdentifier("vardexport-personnummer")
                } footer: {
                    if !hasNumber { Text("Inget personnummer sparat i appen.") }
                }
                Section {
                    Label(Fhir.notEncrypted + " Spara den där du har koll på den.", systemImage: "lock.open")
                        .font(.footnote).foregroundStyle(Look.missing(scheme))
                    if !problem.isEmpty { Text(verbatim: problem).font(.footnote).accessibilityIdentifier("vardexport-problem") }
                }
            }
            .formStyle(.grouped).navigationTitle("Exportera för vården")
            // The two buttons stay in sight under the list, however long it is.
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 8) {
                    Button { dismiss() } label: { Text("Avbryt").frame(maxWidth: .infinity, minHeight: 28) }
                        .buttonStyle(.bordered).tint(m.ink(scheme)).keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("vardexport-cancel")
                    Button { make() } label: {
                        Label("Spara fil", systemImage: "square.and.arrow.down").labelStyle(.titleAndIcon).frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("vardexport-save")
                }
                .padding(.horizontal, 16).padding(.vertical, 10).background(.bar)
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .onChange(of: person) { _, _ in withNumber = false; problem = "" }
            .fileExporter(isPresented: $saving, document: file, contentType: .json, defaultFilename: fileName) { result in
                switch result {
                case .success: store.showToast("Sparad: \(fileName)"); dismiss()
                case .failure(let e): problem = "Filen sparades inte: \(e.localizedDescription)"
                }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 520, minHeight: 560)
        .accessibilityIdentifier("vardexport-sheet")
    }

    private func make() {
        problem = ""
        guard let doc = Fhir.document(store.data, person: person, options: Fhir.Options(personnummer: withNumber && hasNumber)) else {
            problem = "Filen kunde inte göras. Inget är ändrat."; return
        }
        file = VardJSONDocument(data: doc.json); fileName = doc.fileName; saving = true
    }
}

/// The patient summary as a JSON file the system "save" panel can write.
struct VardJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

import SwiftUI
import UniformTypeIdentifiers
import HealthCore
#if os(iOS)
import PhotosUI
#endif

// Small pieces shared by the four Allergier sheets (0.9, "form" lane).

func afTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
func afFirst(_ name: String) -> String { name.components(separatedBy: " ").first ?? name }

/// Days are Swedish calendar days everywhere in the app; Apple's calendar must count the same way.
private let afStockholm = TimeZone(identifier: "Europe/Stockholm") ?? .current
private var afCalendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = afStockholm; c.locale = Locale(identifier: "sv_SE"); return c }

/// A whole day picked in Apple's calendar: the day reads as everywhere in the app (2026-12-01); a tap opens the calendar under the row.
struct AllergiCalendarDay: View {
    let label: String
    @Binding var date: Date
    let fieldID: String
    let module: Module
    @Environment(\.colorScheme) private var scheme
    @State private var open = false
    var body: some View {
        LabeledContent(label) {
            Button { withAnimation { open.toggle() } } label: {
                Text(verbatim: Day.text(date)).monospacedDigit()
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain).foregroundStyle(open ? module.ink(scheme) : Color.primary)
            .accessibilityIdentifier(fieldID)
        }
        if open {
            DatePicker(label, selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden()
                .environment(\.locale, Locale(identifier: "sv_SE")).environment(\.timeZone, afStockholm).environment(\.calendar, afCalendar)
                .accessibilityIdentifier(fieldID + "-calendar")
        }
    }
}

/// A typed day that may be only a year or a month ("2019", "2019-06") — an invalid text says why under the field.
struct AllergiDayText: View {
    let label: String
    @Binding var text: String
    let fieldID: String
    static func isOK(_ t: String) -> Bool { afTrim(t).isEmpty || Day.isValid(afTrim(t)) }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            TypingRow(label) {
                TextField("", text: $text, prompt: Text(verbatim: "ÅÅÅÅ, ÅÅÅÅ-MM eller ÅÅÅÅ-MM-DD")).multilineTextAlignment(.leading)
                    .autocorrectionDisabled().accessibilityIdentifier(fieldID)
                    #if os(iOS)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
            }
            if !Self.isOK(text) { Text("Skriv ÅÅÅÅ, ÅÅÅÅ-MM eller ÅÅÅÅ-MM-DD.").font(.footnote).foregroundStyle(.secondary) }
        }
    }
}

/// The papers of an entry or of the plan: add a photo or a PDF, see it, take it off. Nothing is read or sent anywhere.
struct AllergiPapers: View {
    @Binding var paperIDs: [String]
    let personID: String
    let idPrefix: String
    var header = "Papper"
    var footer = "Ett foto eller en PDF av pappret. Det stannar i Dokument och läses inte av någon."

    @EnvironmentObject private var store: Store
    @State private var picking = false
    @State private var problem = ""
    #if os(iOS)
    @State private var photos: [PhotosPickerItem] = []
    #endif

    var body: some View {
        Section {
            ForEach(paperIDs, id: \.self) { id in
                HStack(spacing: 10) {
                    KroppsvardThumb(paperID: id)
                    Text(store.data.paper(id).map { $0.title.isEmpty ? "Papper" : $0.title } ?? "Papper").lineLimit(1)
                    Spacer()
                    Button("Ta bort", role: .destructive) { paperIDs.removeAll { $0 == id } }
                        .buttonStyle(.borderless).accessibilityIdentifier("\(idPrefix)-paper-remove-\(id)")
                }
            }
            Button { picking = true } label: { Label("Lägg till papper", systemImage: "paperclip") }
                .accessibilityIdentifier("\(idPrefix)-paper-add")
            #if os(iOS)
            PhotosPicker(selection: $photos, maxSelectionCount: 4, matching: .images) { Label("Välj ur Bilder", systemImage: "photo.on.rectangle") }
                .accessibilityIdentifier("\(idPrefix)-paper-photos")
            #endif
            if !problem.isEmpty { Text(problem).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text(header) } footer: { Text(footer) }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.image, .pdf], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                var bytes: Data?
                var err: NSError?
                NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
                if let bytes { attach(bytes, name: url.deletingPathExtension().lastPathComponent, ext: url.pathExtension) } else { problem = "Filen gick inte att öppna." }
            }
        }
        #if os(iOS)
        .onChange(of: photos) { _, items in
            Task {
                for (i, item) in items.enumerated() {
                    if let bytes = try? await item.loadTransferable(type: Data.self) { attach(bytes, name: "Papper \(i + 1)", ext: "jpg") }
                }
                photos = []
            }
        }
        #endif
    }

    /// A paper is filed as it is (never sent to the reading service); its id goes into the list.
    private func attach(_ bytes: Data, name: String, ext: String) {
        guard ImportPages.pageCount(bytes) > 0 else { problem = "Det här är inte en PDF eller en bild."; return }
        let sha = PapersFolder.sha256(bytes)
        if let have = store.data.papers.first(where: { !$0.isRemoved && $0.sha256 == sha }) {
            if !paperIDs.contains(have.id) { paperIDs.append(have.id) }
            problem = ""
            return
        }
        let e = ImportEngine.cleanExt(ext, bytes)
        let shown = name.isEmpty ? "Papper" : name
        let owner = store.data.person(personID)?.name ?? ""
        guard let file = store.papers.add(bytes, personName: owner, day: Day.today, title: shown, ext: e) else { problem = "Filen kunde inte sparas. Inget är ändrat."; return }
        let paper = Paper(meta: Meta(personID: personID, provenance: .typed, now: Date(), by: store.operatorName), title: shown, kind: "annat", day: Day.today, file: file,
                          originalName: shown + "." + e, pages: ImportPages.pageCount(bytes), sha256: sha, status: .filed, module: "allergier")
        store.put(paper, in: \.papers, action: "tillagd")
        paperIDs.append(paper.id)
        problem = ""
    }
}

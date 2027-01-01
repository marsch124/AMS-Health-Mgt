import SwiftUI
import CoreText
import PDFKit
import HealthCore

/// "Läs kvitto": one or several receipts (a queue "Kvitto 1 av 4") read and laid out beside their photo. Nothing is saved
/// before Spara; Avbryt throws all of it away. The photo is filed untouched in Dokument when the purchase is saved.
struct KvittoReview: View {
    let batch: KvittoBatch
    /// Test-only (`-show:kvittoReview`): readings already made, so the picture needs no photo file and no reading.
    var preview: [KvittoReader.Outcome]? = nil
    var startHighlight: String? = nil

    /// One receipt of the queue: its file, how it was read, and the purchase being written.
    struct Item: Identifiable {
        let id = UUID()
        var file: KvittoFile
        var loading = true
        var note: String?
        var image: CGImage?
        var reading = ReceiptReading()
        var payment = Payment()
        var date = Date()
        var skip = false
        /// Pages when the file is a PDF (0 for a picture); more than one offers "Dela upp".
        var pdfPages = 0
    }

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kostnader")
    @State private var items: [Item] = []
    @State private var index = 0
    @State private var who = ""
    @State private var highlight: String?
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var started = false

    private var current: Binding<Item>? { items.indices.contains(index) ? $items[index] : nil }
    private var medicines: [Medicine] { store.data.medicines.filter { !$0.isRemoved && $0.meta.personID == who }.sorted { $0.name < $1.name } }
    private func ready(_ i: Item) -> Payment { var p = i.payment; p.day = Day.text(i.date); p.meta.personID = who; return p }
    private var toSave: [Item] { items.filter { !$0.skip } }
    private var anyLoading: Bool { items.contains { $0.loading } }
    private var canSave: Bool { !anyLoading && !toSave.isEmpty && toSave.allSatisfy { KostnaderRules.canSave(ready($0)) } }
    private var saveWord: String { toSave.count > 1 ? "Spara alla (\(toSave.count))" : "Spara" }

    var body: some View {
        NavigationStack {
            Group {
                if let item = current {
                    #if os(macOS)
                    HStack(alignment: .top, spacing: 0) {
                        ScrollView { photo(item.wrappedValue).padding(12) }.frame(minWidth: 280, idealWidth: 340, maxWidth: 400)
                        Divider()
                        form(item)
                    }
                    #else
                    form(item)
                    #endif
                } else {
                    ProgressView("Läser kvittot …").padding()
                }
            }
            .navigationTitle(items.count > 1 ? "Läs kvitton" : "Läs kvitto")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).disabled(listOpen).accessibilityIdentifier("kvitto-review-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button(saveWord, action: saveAll).saveKey().disabled(!canSave || listOpen).accessibilityIdentifier("kvitto-review-save") }
            }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 880, minHeight: 640)
        .accessibilityIdentifier("kvitto-review")
        .task { await start() }
        .onChange(of: who) { _, _ in personChanged() }
        .onChange(of: index) { _, _ in highlight = nil }
    }

    // MARK: Layout

    private func photo(_ item: Item) -> some View {
        KvittoPhoto(image: item.image, spot: highlight.flatMap { item.payment.spots[$0] }, module: m)
    }

    @ViewBuilder private func form(_ item: Binding<Item>) -> some View {
        let it = item.wrappedValue
        let p = ready(it)
        let reading = it.reading
        Form {
            if store.data.livePeople.count > 1 {
                Picker("Person", selection: $who) { ForEach(store.data.livePeople) { Text($0.name).tag($0.id) } }.accessibilityIdentifier("kvitto-review-person")
            }
            if items.count > 1 { queueRow }
            #if os(iOS)
            Section { photo(it).frame(maxHeight: 280) }
            #endif
            if it.loading {
                Section { HStack { ProgressView(); Text("Läser kvittot …").foregroundStyle(.secondary) }.accessibilityIdentifier("kvitto-review-loading") }
            } else {
                if let note = it.note {
                    Section { Label(note, systemImage: Mark.fromReceipt.symbol).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kvitto-review-note") }
                }
                duplicateSection(it, item)
                splitSection(it)
                Section {
                    HStack {
                        AllergiCalendarDay(label: "Dag", date: item.date, fieldID: "kvitto-review-day", module: m)
                        KvittoMark(key: "day", spots: p.spots, isRead: reading.day == p.day, highlight: $highlight)
                    }
                    if !Day.isExact(reading.day) && reading.spots["day"] == nil { MissingChip(word: "Dag saknas på kvittot — kontrollera dagen") }
                    Picker("Typ", selection: item.payment.kind) {
                        Label("Apotek", systemImage: "pills").tag("apotek")
                        Label("Annat", systemImage: "ellipsis.circle").tag("annat")
                    }.pickerStyle(.segmented).accessibilityIdentifier("kvitto-review-kind")
                    HStack(alignment: .firstTextBaseline) {
                        KvittoAmountField(label: "Belopp", value: item.payment.amount, id: "kvitto-review-amount")
                        KvittoMark(key: "amount", spots: p.spots, isRead: reading.total == p.amount, highlight: $highlight)
                    }
                    if (p.amount ?? 0) <= 0 { MissingChip(word: "Belopp saknas") }
                    HStack(alignment: .firstTextBaseline) {
                        TypingRow(p.kind == "apotek" ? "Apotek" : "Plats") { TextField("", text: item.payment.place).multilineTextAlignment(.leading).accessibilityIdentifier("kvitto-review-place") }
                        KvittoMark(key: "place", spots: p.spots, isRead: reading.place == p.place, highlight: $highlight)
                    }
                    if p.kind == "apotek" {
                        HStack(alignment: .firstTextBaseline) {
                            KvittoAmountField(label: "Apotekets summa hittills", value: item.payment.pharmacyTotal, id: "kvitto-review-pharmacy-total")
                            KvittoMark(key: "pharmacyTotal", spots: p.spots, isRead: reading.pharmacyTotal == p.pharmacyTotal, highlight: $highlight)
                        }
                        KvittoPharmacyLine(printed: p.pharmacyTotal, appFigure: KvittoSave.appFigure(for: p, store: store))
                    }
                } header: { PartHeading(text: "Köpet", module: m) }
                Section {
                    Picker("Räknas mot högkostnadsskyddet", selection: item.payment.counts) {
                        Text("Enligt typ").tag("")
                        Text("Ja").tag("ja")
                        Text("Nej").tag("nej")
                    }.accessibilityIdentifier("kvitto-review-counts")
                } footer: { Text(KvittoRules.countsFooter(kind: p.kind, counts: p.counts)) }
                if p.kind == "apotek" {
                    Section {
                        KvittoLinesEditor(lines: item.payment.lines, original: reading.lines, spots: p.spots, highlight: $highlight, medicines: medicines, idPrefix: "kvitto-review", module: m, listOpen: $listOpen)
                    } header: { PartHeading(text: "Rader", module: m) } footer: {
                        Text(rowsFooter(p))
                    }
                }
                if !isDuplicate(it) {
                    Section {
                        Button { item.skip.wrappedValue.toggle() } label: {
                            Label(it.skip ? "Ta med kvittot igen" : "Hoppa över det här kvittot", systemImage: it.skip ? "arrow.uturn.backward" : "forward")
                        }.frame(minHeight: 44).accessibilityIdentifier("kvitto-review-skip")
                    }
                }
            }
        }
        .groupedFormLook()
    }

    @ViewBuilder private func splitSection(_ it: Item) -> some View {
        if KvittoRules.splitOffer(pages: it.pdfPages) {
            Section {
                // Text first, the button BELOW it on iPhone: beside it the line was cut at large text sizes.
                let line = Text(KvittoRules.splitLine(pages: it.pdfPages)).font(.footnote).foregroundStyle(.secondary).lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("kvitto-review-pdf-line")
                let split = Button { splitCurrent() } label: { Label(KvittoRules.splitButton(pages: it.pdfPages), systemImage: "rectangle.split.3x1") }
                    .buttonStyle(.bordered).controlSize(.small).frame(minHeight: 44).accessibilityIdentifier("kvitto-review-split")
                #if os(iOS)
                VStack(alignment: .leading, spacing: 6) { line; split }
                #else
                HStack { line; Spacer(); split }
                #endif
            }
        }
    }

    /// One single-page PDF per page (PDFKit keeps the page as it was, no re-rendering); nil when the file cannot be cut.
    private static func pagePDFs(_ data: Data) -> [KvittoFile]? {
        guard let doc = PDFDocument(data: data), doc.pageCount > 1 else { return nil }
        var out: [KvittoFile] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i)?.copy() as? PDFPage else { return nil }
            let one = PDFDocument(); one.insert(page, at: 0)
            guard let d = one.dataRepresentation() else { return nil }
            out.append(KvittoFile(bytes: d, ext: "pdf"))
        }
        return out
    }

    /// The current PDF item becomes one item per page, each read again like a fresh file. Nothing is saved here.
    private func splitCurrent() {
        guard items.indices.contains(index), let files = Self.pagePDFs(items[index].file.bytes) else {
            store.showToast("PDF-filen kunde inte delas upp.")
            return
        }
        let fresh = files.map { Item(file: $0) }
        items.replaceSubrange(index...index, with: fresh)
        highlight = nil
        Task { await read(fresh) }
    }

    /// Reads each item and finds it again by id, so a split while others still load cannot mix them up.
    private func read(_ list: [Item]) async {
        for it in list {
            let o = await KvittoReader.read(it.file.bytes)
            if let i = items.firstIndex(where: { $0.id == it.id }) { apply(o, at: i) }
        }
    }

    private func rowsFooter(_ p: Payment) -> String {
        var s = "Bara receptrader räknas mot högkostnadsskyddet för läkemedel, ungefär. Receptfritt räknas inte."
        if let rx = KvittoRules.prescriptionSum(p.lines) { s += " Receptrader: \(Sv.kronor(rx))." }
        return s
    }

    private var queueRow: some View {
        Section {
            HStack {
                Button { index = max(0, index - 1) } label: { Label("Föregående", systemImage: "chevron.left").labelStyle(.titleAndIcon).lineLimit(1).fixedSize() }.disabled(index == 0).accessibilityIdentifier("kvitto-review-prev")
                Spacer()
                Text("Kvitto \(index + 1) av \(items.count)").font(.headline).lineLimit(1).minimumScaleFactor(0.8).accessibilityIdentifier("kvitto-review-queue")
                Spacer()
                Button { index = min(items.count - 1, index + 1) } label: { Label("Nästa", systemImage: "chevron.right").labelStyle(.titleAndIcon).lineLimit(1).fixedSize() }
                    .disabled(index >= items.count - 1).accessibilityIdentifier("kvitto-review-next")
            }.frame(minHeight: 44)
        }
    }

    // MARK: Duplicates

    /// The same purchase already saved, or already earlier in this queue.
    private func isDuplicate(_ it: Item) -> Bool {
        guard !it.loading else { return false }
        let p = ready(it)
        if KvittoRules.duplicate(of: p, in: store.data) != nil { return true }
        guard let a = p.amount else { return false }
        return items.prefix { $0.id != it.id }.contains { o in
            let q = ready(o)
            return !o.loading && !o.skip && q.day == p.day && abs((q.amount ?? -1) - a) < 0.5 && (q.place.isEmpty || p.place.isEmpty || q.place.lowercased() == p.place.lowercased())
        }
    }

    @ViewBuilder private func duplicateSection(_ it: Item, _ item: Binding<Item>) -> some View {
        if isDuplicate(it) {
            Section {
                Label(KvittoRules.duplicateLine, systemImage: "doc.on.doc").font(.headline).accessibilityIdentifier("kvitto-review-duplicate")
                Text(it.skip ? "Kvittot sparas inte." : "Kvittot sparas en gång till.").font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    choice("Hoppa över", symbol: "forward", on: it.skip, id: "kvitto-review-dup-skip") { item.skip.wrappedValue = true }
                    choice("Spara ändå", symbol: "tray.and.arrow.down", on: !it.skip, id: "kvitto-review-dup-keep") { item.skip.wrappedValue = false }
                }
            }
        }
    }

    /// Two side-by-side buttons of the same width and height; the chosen one is full colour.
    private func choice(_ word: String, symbol: String, on: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(word, systemImage: symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(on ? Color.white : m.ink(scheme))
                .background(on ? m.fill : Color.clear, in: RoundedRectangle(cornerRadius: Look.corner))
                .secondLook(m.ink(scheme))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }

    // MARK: Reading and saving

    private func start() async {
        guard !started else { return }
        started = true
        who = store.personForNew.isEmpty ? (store.data.livePeople.first?.id ?? "") : store.personForNew
        ImportEngine.shared.attach(store)
        if let preview {
            items = batch.files.indices.map { Item(file: batch.files[$0], loading: false) }
            for (i, o) in preview.enumerated() where items.indices.contains(i) { apply(o, at: i) }
            highlight = startHighlight
            return
        }
        items = batch.files.map { Item(file: $0, pdfPages: ImportPages.isPDF($0.bytes) ? ImportPages.pageCount($0.bytes) : 0) }
        await read(items)
    }

    /// The reading becomes a draft purchase. Spots are filed under the names a saved purchase uses ("amount", not "total").
    private func apply(_ o: KvittoReader.Outcome, at i: Int) {
        guard items.indices.contains(i) else { return }
        var p = KvittoRules.draft(from: o.reading, person: who, medicines: store.data.medicines)
        p.meta = Meta(personID: who, provenance: .typed, now: Date(), by: store.operatorName)
        if let t = p.spots.removeValue(forKey: "total") { p.spots["amount"] = t }
        items[i].reading = o.reading
        items[i].note = o.note
        items[i].image = o.image
        items[i].payment = p
        items[i].date = Day.date(o.reading.day) ?? Day.date(Day.today) ?? Date()
        items[i].loading = false
        items[i].skip = isDuplicate(items[i])
    }

    /// Another person: the rows are matched again against that person's medicines (never against the other's).
    private func personChanged() {
        let ids = Set(medicines.map(\.id))
        for i in items.indices where !items[i].loading {
            items[i].payment.meta.personID = who
            let cleared = items[i].payment.lines.map { l -> PaymentLine in var x = l; if !ids.contains(x.medicineID) { x.medicineID = "" }; return x }
            items[i].payment.lines = KvittoRules.matchLines(cleared, medicines: medicines)
        }
    }

    private func saveAll() {
        let list = toSave
        guard canSave else { return }
        for it in list { KvittoSave.save(ready(it), photo: it.file, store: store) }
        store.showToast(list.count == 1 ? "Köpet sparades." : "\(list.count) kvitton sparades.")
        dismiss()
    }
}

// MARK: - An invented receipt for the picture (`-show:kvittoReview`) — drawn in code, never a real one

enum KvittoSample {
    static let rows: [(text: String, y: Double, key: String)] = [
        ("EXEMPELAPOTEKET", 0.06, "place"),
        ("Datum 2026-11-28", 0.11, "day"),
        ("Desloratadin 5 mg 100 st   412,00", 0.22, "line:1"),
        ("Exempelsalva 30 g           56,00", 0.27, "line:2"),
        ("Att betala                 468,00", 0.38, "amount"),
        ("Ackumulerat hittills     1 120,00", 0.44, "pharmacyTotal"),
    ]

    static func outcomes() -> [KvittoReader.Outcome] {
        let (image, spots) = draw()
        var r = ReceiptReading()
        r.readBy = "enheten"; r.kind = "apotek"; r.place = "Exempelapoteket"; r.day = "2026-11-28"; r.total = 468; r.pharmacyTotal = 1120
        r.lines = [PaymentLine(id: "1", text: "Desloratadin 5 mg 100 st", amount: 412, type: "recept"), PaymentLine(id: "2", text: "Exempelsalva 30 g", amount: 56, type: "handkop")]
        r.spots = ["day": spots["day"], "place": spots["place"], "total": spots["amount"], "pharmacyTotal": spots["pharmacyTotal"],
                   "line:1": spots["line:1"], "line:2": spots["line:2"]].compactMapValues { $0 }
        var second = ReceiptReading()
        second.kind = "annat"; second.place = "Exempel Ortopedteknik"; second.day = "2026-11-20"; second.total = 349
        return [KvittoReader.Outcome(reading: r, note: "Läst på enheten — kontrollera dag och belopp mot kvittot.", image: image),
                KvittoReader.Outcome(reading: second, note: "Läst på enheten — kontrollera dag och belopp mot kvittot.", image: nil)]
    }

    /// A plain white receipt with monospaced lines; each line's spot is measured from the drawing.
    private static func draw() -> (CGImage?, [String: ReadSpot]) {
        let w = 600, h = 800
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return (nil, [:]) }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let font = CTFontCreateWithName("Menlo" as CFString, 24, nil)
        var spots: [String: ReadSpot] = [:]
        for row in rows {
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: row.text, attributes: attrs))
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            let top = row.y * Double(h)
            ctx.textPosition = CGPoint(x: 30, y: Double(h) - top - 24)
            CTLineDraw(line, ctx)
            spots[row.key] = ReadSpot(page: 1, x: 24 / Double(w), y: (top - 4) / Double(h), w: (width + 12) / Double(w), h: 34 / Double(h))
        }
        return (ctx.makeImage(), spots)
    }
}

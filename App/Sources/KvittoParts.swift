import SwiftUI
import HealthCore

// 0.11 Kvitto — the pieces the review sheet and the purchase form share: the photo with its highlight box, the mark
// "Från kvittot" that points at a spot, the rows with Recept / Receptfritt, and the one save that files the photo.

/// The receipt photo, with a box drawn at the spot of the value the person tapped (0…1, origin top-left).
struct KvittoPhoto: View {
    let image: CGImage?
    let spot: ReadSpot?
    let module: Module
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1).resizable().scaledToFit()
                .overlay {
                    GeometryReader { g in
                        if let s = spot {
                            RoundedRectangle(cornerRadius: 3).strokeBorder(module.ink(scheme), lineWidth: 3)
                                .background(module.ink(scheme).opacity(0.14))
                                .frame(width: max(8, s.w * g.size.width), height: max(8, s.h * g.size.height))
                                .offset(x: s.x * g.size.width, y: s.y * g.size.height)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.35)))
                .accessibilityLabel(spot == nil ? "Kvittots foto" : "Kvittots foto, värdet du valde är markerat")
                .accessibilityIdentifier("kvitto-photo")
        } else {
            Label("Ingen bild att visa", systemImage: "photo").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// "Från kvittot" (symbol + word). A tap puts the box on the photo at the value's spot; a second tap takes it away.
/// Shown only when the value is still as it was read and the reading knows its spot.
struct KvittoMark: View {
    let key: String
    let spots: [String: ReadSpot]
    var isRead = true
    @Binding var highlight: String?

    var body: some View {
        if isRead, spots[key] != nil {
            Button { highlight = highlight == key ? nil : key } label: {
                MarkLabel(mark: .fromReceipt)
                    .padding(.vertical, 2).padding(.horizontal, 4)
                    .background(highlight == key ? Color.primary.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            #if os(iOS)
            .frame(minHeight: 44)
            #endif
            .accessibilityLabel("Från kvittot, visa var det stod")
            .accessibilityIdentifier("kvitto-mark-\(key)")
        }
    }
}

/// A money field: types with a decimal comma, writes a number (nil while empty or unreadable).
struct KvittoAmountField: View {
    let label: String
    @Binding var value: Double?
    let id: String
    var prompt = "t.ex. 189,50"
    @State private var text = ""

    var body: some View {
        TypingRow(label) {
            HStack(spacing: 6) {
                TextField("", text: $text, prompt: Text(verbatim: prompt)).multilineTextAlignment(.leading).autocorrectionDisabled()
                    .accessibilityIdentifier(id)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Text("kr").foregroundStyle(.secondary)
            }
        }
        .onAppear { text = value.map { Sv.text($0) } ?? "" }
        .onChange(of: text) { _, t in value = TandvardKronor.value(t) }
        // A value set from outside (the reading came in) shows at once; typing never loops back.
        .onChange(of: value) { _, v in if TandvardKronor.value(text) != v { text = v.map { Sv.text($0) } ?? "" } }
    }
}

/// The rows of a receipt: text, amount, Recept / Receptfritt and the medicine it is. Only prescription rows count toward
/// the medicine protection (`KvittoRules.countedAmount`) — the page says so next to the rows.
struct KvittoLinesEditor: View {
    @Binding var lines: [PaymentLine]
    let original: [PaymentLine]
    let spots: [String: ReadSpot]
    @Binding var highlight: String?
    let medicines: [Medicine]
    let idPrefix: String
    let module: Module
    /// True while a list with a search is open: the page's Avbryt and Spara wait.
    @Binding var listOpen: Bool
    /// The row whose list is open: every row has its own flag.
    @State private var openLine: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ForEach($lines) { $line in
            let key = "line:" + line.id
            let was = original.first { $0.id == line.id }
            VStack(alignment: .leading, spacing: 4) {
                TypingRow("Rad") { TextField("", text: $line.text, prompt: Text(verbatim: "t.ex. Desloratadin 5 mg 100 st")).multilineTextAlignment(.leading).accessibilityIdentifier("\(idPrefix)-line-text") }
                KvittoAmountField(label: "Belopp", value: $line.amount, id: "\(idPrefix)-line-amount")
                Picker("Typ", selection: $line.type) {
                    Text("Recept").tag("recept")
                    Text("Receptfritt").tag("handkop")
                    Text("Inte angivet").tag("")
                }.accessibilityIdentifier("\(idPrefix)-line-type")
                if line.type != "handkop" && !medicines.isEmpty {
                    SearchPickButton(title: "Läkemedel", items: PickLists.keeping(line.medicineID, [PickLists.none("Inget")] + PickLists.medicines(medicines), word: "Läkemedlet finns inte i listan längre"), chosen: [line.medicineID], tint: module.ink(scheme), words: .swedish,
                                     key: "\(idPrefix)-line-medicine", isOpen: open(line.id)) { line.medicineID = $0 }
                }
                HStack {
                    KvittoMark(key: key, spots: spots, isRead: was != nil && was?.text == line.text && was?.amount == line.amount, highlight: $highlight)
                    Spacer()
                    Button(role: .destructive) { lines.removeAll { $0.id == line.id } } label: { Label("Ta bort raden", systemImage: "minus.circle") }
                        .font(.footnote).frame(minHeight: 32).accessibilityIdentifier("\(idPrefix)-line-remove")
                }
            }
            .padding(.vertical, 2)
        }
        Button { lines.append(PaymentLine(type: "")) } label: { Label("Lägg till rad", systemImage: "plus") }
            .frame(minHeight: 44).accessibilityIdentifier("\(idPrefix)-line-add")
    }

    private func open(_ id: String) -> Binding<Bool> {
        Binding(get: { openLine == id }, set: { on in
            if on { openLine = id } else if openLine == id { openLine = nil }
            listOpen = openLine != nil
        })
    }
}

/// The pharmacy's own running total next to the app's figure, in one calm sentence (never red, never a verdict).
struct KvittoPharmacyLine: View {
    let printed: Double?
    let appFigure: Double
    var body: some View {
        if printed != nil {
            let check = KvittoRules.pharmacyCheck(printed: printed, app: appFigure)
            Label(check ?? "Apotekets siffra och appens stämmer: \(Sv.kronor(appFigure)).", systemImage: check == nil ? "equal.circle" : "info.circle")
                .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kvitto-pharmacy-check")
        }
    }
}

/// Saving one purchase that came from a receipt (or any purchase): the photo is filed untouched, the payment is put, and
/// every prescription row takes one "uttag kvar" off its medicine — once (`withdrawalsTaken` remembers which).
@MainActor enum KvittoSave {
    static func save(_ payment: Payment, photo: KvittoFile?, store: Store) {
        var p = payment
        if let photo {
            var r = ReceiptReading(); r.day = p.day; r.place = p.place; r.total = p.amount
            if let id = KvittoReader.file(photo.bytes, ext: photo.ext, reading: r, person: p.meta.personID, store: store) {
                if !p.paperIDs.contains(id) { p.paperIDs.append(id) }
            } else { store.showToast("Köpet sparades, men fotot kunde inte sparas i Dokument.") }
        }
        if !p.lines.isEmpty {
            p.medicineIDs = p.lines.filter { $0.type != "handkop" && !$0.medicineID.isEmpty }.map(\.medicineID).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        }
        let meds = store.data.medicines
        for t in KvittoRules.withdrawals(for: p, medicines: meds) {
            if var m = meds.first(where: { $0.id == t.id }) {
                m.withdrawalsLeft = t.left
                store.put(m, in: \.medicines, action: "uttag kvar")
            }
            p.withdrawalsTaken.append(t.id)
        }
        store.put(p, in: \.payments)
    }

    /// The app's own medicine-protection figure on the purchase's day, the purchase included.
    static func appFigure(for p: Payment, store: Store) -> Double {
        var d = store.data
        d.payments.removeAll { $0.id == p.id }
        d.payments.append(p)
        return KvittoRules.appTotal(on: p.day, items: KostnaderRules.items(d, person: p.meta.personID, today: Day.today))
    }
}

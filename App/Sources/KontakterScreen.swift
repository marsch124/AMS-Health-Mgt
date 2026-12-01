import SwiftUI
import HealthCore

/// The directory: doctors, dentists, clinics, labs — with phone, address, web and how many visits point at each.
struct KontakterScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    private let module = Modules.module("kontakter")
    @State private var editing: Contact?
    @State private var merging: [Contact]?
    @State private var showAll = false
    @State private var width: CGFloat = 700

    private var contacts: [Contact] { store.data.contacts.filter { !$0.isRemoved }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }
    /// Four columns need more room than the tiles do.
    private var columns: Bool { wide && width >= 700 }
    private static let phoneWidth: CGFloat = 170
    private static let webWidth: CGFloat = 170
    private static let shownAtFirst = 12

    // MARK: All contacts (the main column on the Mac)

    @ViewBuilder private func listPart(_ list: [Contact]) -> some View {
                if list.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Lägg till din första kontakt").font(.headline)
                Text("Vårdcentral, tandläkare, labb — numret finns då nära till hands.").font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
        } else {
            VaccinCard(module: module, symbol: "person.crop.rectangle.stack", title: "Alla kontakter · \(list.count)") {
                VStack(spacing: 0) {
                    if columns {
                        HStack(spacing: 10) {
                            Text("Namn").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Telefon").frame(width: Self.phoneWidth, alignment: .leading)
                            Text("Adress").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Webb").frame(width: Self.webWidth, alignment: .leading)
                        }
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                        Divider()
                    }
                    ForEach(showAll ? list : Array(list.prefix(Self.shownAtFirst))) { c in row(c) }
                    if list.count > Self.shownAtFirst {
                        MoreButton(word: showAll ? "Visa färre" : "Visa alla \(list.count)", open: showAll) { showAll.toggle() }
                    }
                }
            }
        }
    }

    var body: some View {
        let list = contacts
        let dups = Visa.duplicateGroups(list)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(list)
                // Mac (0.7.2): "Slå ihop?" beside the list, only while there is something to merge.
                MacColumns(sideFirst: true, hasSide: !dups.isEmpty) {
                    listPart(list)
                } side: {
                if !dups.isEmpty {
                    VaccinCard(module: module, symbol: "arrow.triangle.merge", title: "Slå ihop? · \(dups.count)") {
                        VStack(spacing: 0) {
                            ForEach(dups, id: \.first?.id) { group in
                                CardLine {
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(verbatim: "\(group.count) kontakter heter ”\(group[0].name)”").font(.subheadline)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        SmallButton(word: "Slå ihop", module: module, symbol: "arrow.triangle.merge") { merging = group }
                                            .accessibilityIdentifier("kontakter-merge-\(group[0].id)")
                                    }
                                }
                            }
                        }
                    }
                }
                }
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Kontakter")
        .sheet(item: $editing) { c in KontaktEditView(contact: c, module: module).visaSheetFrame() }
        .confirmationDialog("Slå ihop kontakterna?", isPresented: Binding(get: { merging != nil }, set: { if !$0 { merging = nil } }), titleVisibility: .visible) {
            Button("Slå ihop") { if let g = merging { merge(g) }; merging = nil }.accessibilityIdentifier("kontakter-merge-confirm")
            Button("Avbryt", role: .cancel) { merging = nil }
        } message: {
            Text("Besöken och \"listad på\" flyttas till den äldsta kontakten. Tomma fält fylls i från den andra, som tas bort (du kan ångra).")
        }
    }

    @ViewBuilder private func topRow(_ list: [Contact]) -> some View {
        let visits = list.reduce(0) { $0 + Visa.visitCount(of: $1, in: store.data) }
        let noPhone = list.filter { $0.phone.trimmingCharacters(in: .whitespaces).isEmpty }.count
        let tiles = HStack(spacing: 8) {
            VaccinTile(value: "\(list.count)", word: "kontakter", id: "kontakter-tile-count")
            VaccinTile(value: "\(visits)", word: "besök hos dem", id: "kontakter-tile-visits")
            VaccinTile(value: "\(noPhone)", word: "utan telefon", tint: noPhone == 0 ? .primary : Look.missing(scheme), id: "kontakter-tile-nophone")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { editing = Contact(meta: Meta(personID: "", provenance: .typed)) } label: { Label("Lägg till kontakt", systemImage: "plus").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: module))
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier("kontakter-add")
        if wide { HStack(spacing: 8) { tiles; add.frame(width: 190) } } else { VStack(spacing: 8) { tiles; add } }
    }

    private func merge(_ group: [Contact]) {
        let sorted = group.sorted { ($0.meta.createdAt, $0.id) < ($1.meta.createdAt, $1.id) }
        guard let keep = sorted.first else { return }
        var current = store.data
        for drop in sorted.dropFirst() {
            let plan = Visa.mergePlan(keep: keep, drop: drop, in: current)
            store.put(plan.contact, in: \.contacts)
            store.putAll(plan.visits, in: \.timeline, action: "ändrad")
            store.putAll(plan.people, in: \.people, action: "ändrad")
            store.remove(drop.id, in: \.contacts, undoWord: "Kontakten")
            current = store.data
        }
    }

    // MARK: One contact

    private func row(_ c: Contact) -> some View {
        VStack(spacing: 0) {
            Group {
                if columns {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        name(c).frame(maxWidth: .infinity, alignment: .leading)
                        phone(c).frame(width: Self.phoneWidth, alignment: .leading)
                        // An empty cell still holds its column.
                        if c.address.isEmpty { Color.clear.frame(maxWidth: .infinity).frame(height: 1) } else { address(c).frame(maxWidth: .infinity, alignment: .leading) }
                        if c.web.isEmpty { Color.clear.frame(width: Self.webWidth, height: 1) } else { web(c).frame(width: Self.webWidth, alignment: .leading) }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        name(c)
                        Group { phone(c); address(c); web(c) }.padding(.leading, 28)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .contentShape(Rectangle())
            .contextMenu {
                Button { editing = c } label: { Label("Ändra", systemImage: "pencil") }
                Button(role: .destructive) { store.remove(c.id, in: \.contacts, undoWord: "Kontakten") } label: { Label("Ta bort", systemImage: "trash") }
            }
            Divider()
        }
    }

    /// The name opens the editor.
    private func name(_ c: Contact) -> some View {
        let kind = ContactKind.of(c.kind)
        let n = Visa.visitCount(of: c, in: store.data)
        return Button { editing = c } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: kind.symbol).font(.subheadline).foregroundStyle(module.ink(scheme)).frame(width: 22).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                    Text(verbatim: "\(kind.word) · \(n) besök").font(.footnote).foregroundStyle(.secondary)
                    if !c.note.isEmpty { Text(c.note).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("kontakter-row-\(c.id)")
    }

    @ViewBuilder private func phone(_ c: Contact) -> some View {
        if c.phone.trimmingCharacters(in: .whitespaces).isEmpty {
            MissingChip(word: "Telefon saknas")
        } else if let link = Visa.telephoneLink(c.phone), let url = URL(string: link) {
            PartLink(destination: url) { Label("Ring \(c.phone)", systemImage: "phone").multilineTextAlignment(.leading) }
                .font(.subheadline).accessibilityIdentifier("kontakter-phone-\(c.id)")
        } else { Label(c.phone, systemImage: "phone").font(.subheadline) }
    }

    @ViewBuilder private func address(_ c: Contact) -> some View {
        if !c.address.isEmpty {
            if let q = c.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: "https://maps.apple.com/?q=\(q)") {
                PartLink(destination: url) { Label("\(c.address) — öppna i Kartor", systemImage: "map").multilineTextAlignment(.leading) }
                    .font(.subheadline).accessibilityIdentifier("kontakter-map-\(c.id)")
            } else { Label(c.address, systemImage: "map").font(.subheadline) }
        }
    }

    @ViewBuilder private func web(_ c: Contact) -> some View {
        if !c.web.isEmpty, let url = URL(string: c.web.contains("://") ? c.web : "https://" + c.web) {
            PartLink(destination: url) { Label(c.web, systemImage: "safari").multilineTextAlignment(.leading) }.font(.subheadline)
        }
    }
}

/// Add or change a contact.
struct KontaktEditView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let module: Module
    @State private var contact: Contact
    init(contact: Contact, module: Module) { self.module = module; _contact = State(initialValue: contact) }
    private var isNew: Bool { !store.data.contacts.contains { $0.id == contact.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Namn", text: $contact.name).multilineTextAlignment(.leading).accessibilityIdentifier("kontakter-edit-name").macTypingRow("Namn")
                    Picker("Sort", selection: $contact.kind) { ForEach(ContactKind.all) { Label($0.word, systemImage: $0.symbol).tag($0.key) } }
                }
                Section {
                    TextField("Telefon", text: $contact.phone).multilineTextAlignment(.leading).accessibilityIdentifier("kontakter-edit-phone").autocorrectionDisabled().macTypingRow("Telefon")
                    #if os(iOS)
                        .keyboardType(.phonePad)
                    #endif
                    TextField("Adress", text: $contact.address, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...3).macTypingRow("Adress")
                    TextField("Webbadress", text: $contact.web).multilineTextAlignment(.leading).autocorrectionDisabled().macTypingRow("Webbadress")
                    #if os(iOS)
                        .keyboardType(.URL).textInputAutocapitalization(.never)
                    #endif
                    TextField("Anteckning", text: $contact.note, axis: .vertical).multilineTextAlignment(.leading).lineLimit(2...6).macTypingRow("Anteckning")
                }
                if !isNew {
                    Section { Button("Ta bort kontakten", role: .destructive) { store.remove(contact.id, in: \.contacts, undoWord: "Kontakten"); dismiss() } }
                }
            }
            .formStyle(.grouped).navigationTitle(isNew ? "Ny kontakt" : "Ändra kontakt")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                VisaEditToolbar(canSave: !contact.name.trimmingCharacters(in: .whitespaces).isEmpty, cancel: { dismiss() }) {
                    var c = contact; c.name = c.name.trimmingCharacters(in: .whitespaces)
                    store.put(c, in: \.contacts); dismiss()
                }
            }
        }
    }
}

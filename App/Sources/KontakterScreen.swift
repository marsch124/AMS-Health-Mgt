import SwiftUI
import HealthCore

/// The directory: doctors, dentists, clinics, labs — with phone, address, web and how many visits point at each.
struct KontakterScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let module = Modules.module("kontakter")
    @State private var editing: Contact?
    @State private var merging: [Contact]?

    private var contacts: [Contact] { store.data.contacts.filter { !$0.isRemoved }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }

    var body: some View {
        let dups = Visa.duplicateGroups(contacts)
        List {
            ForEach(dups, id: \.first?.id) { group in
                Button { merging = group } label: {
                    Label("\(group.count) kontakter heter \"\(group[0].name)\". Slå ihop?", systemImage: "arrow.triangle.merge").font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44)
                }
                .accessibilityIdentifier("kontakter-merge-\(group[0].id)")
            }
            if contacts.isEmpty {
                ContentUnavailableView("Lägg till din första kontakt", systemImage: module.symbol, description: Text("Vårdcentral, tandläkare, labb — numret finns då nära till hands."))
            }
            ForEach(contacts) { c in row(c) }
        }
        .listStyle(.plain)
        .navigationTitle("Kontakter")
        .safeAreaInset(edge: .bottom) {
            Button { editing = Contact(meta: Meta(personID: "", provenance: .typed)) } label: { Label("Lägg till kontakt", systemImage: "plus") }
                .buttonStyle(MainButtonStyle(module: module))
                .keyboardShortcut("n", modifiers: .command)
                .padding(.horizontal, Look.side).padding(.vertical, 8).background(.bar)
                .accessibilityIdentifier("kontakter-add")
        }
        .sheet(item: $editing) { c in KontaktEditView(contact: c, module: module).visaSheetFrame() }
        .confirmationDialog("Slå ihop kontakterna?", isPresented: Binding(get: { merging != nil }, set: { if !$0 { merging = nil } }), titleVisibility: .visible) {
            Button("Slå ihop") { if let g = merging { merge(g) }; merging = nil }.accessibilityIdentifier("kontakter-merge-confirm")
            Button("Avbryt", role: .cancel) { merging = nil }
        } message: {
            Text("Besöken och \"listad på\" flyttas till den äldsta kontakten. Tomma fält fylls i från den andra, som tas bort (du kan ångra).")
        }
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

    @ViewBuilder private func row(_ c: Contact) -> some View {
        let kind = ContactKind.of(c.kind)
        let n = Visa.visitCount(of: c, in: store.data)
        VStack(alignment: .leading, spacing: 4) {
            Button { editing = c } label: {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: kind.symbol).foregroundStyle(module.ink(scheme)).frame(minWidth: 24).padding(.top, 2).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.name).font(.headline).foregroundStyle(.primary)
                        Text(verbatim: "\(kind.word) · \(n) besök").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !c.phone.isEmpty {
                if let link = Visa.telephoneLink(c.phone), let url = URL(string: link) {
                    Link(destination: url) { Label("Ring \(c.phone)", systemImage: "phone") }.font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("kontakter-phone-\(c.id)")
                } else { Label(c.phone, systemImage: "phone").font(.subheadline) }
            }
            if !c.address.isEmpty {
                if let q = c.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: "https://maps.apple.com/?q=\(q)") {
                    Link(destination: url) { Label("\(c.address) — öppna i Kartor", systemImage: "map") }.font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("kontakter-map-\(c.id)")
                } else { Label(c.address, systemImage: "map").font(.subheadline) }
            }
            if !c.web.isEmpty, let url = URL(string: c.web.contains("://") ? c.web : "https://" + c.web) {
                Link(destination: url) { Label(c.web, systemImage: "safari") }.font(.subheadline).frame(minHeight: 44)
            }
            if !c.note.isEmpty { Text(c.note).font(.footnote).foregroundStyle(.secondary) }
        }
        .accessibilityIdentifier("kontakter-row-\(c.id)")
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { store.remove(c.id, in: \.contacts, undoWord: "Kontakten") } label: { Label("Ta bort", systemImage: "trash") }
        }
        .contextMenu {
            Button { editing = c } label: { Label("Ändra", systemImage: "pencil") }
            Button(role: .destructive) { store.remove(c.id, in: \.contacts, undoWord: "Kontakten") } label: { Label("Ta bort", systemImage: "trash") }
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
                    TextField("Namn", text: $contact.name).accessibilityIdentifier("kontakter-edit-name")
                    Picker("Sort", selection: $contact.kind) { ForEach(ContactKind.all) { Label($0.word, systemImage: $0.symbol).tag($0.key) } }
                }
                Section {
                    TextField("Telefon", text: $contact.phone).accessibilityIdentifier("kontakter-edit-phone").autocorrectionDisabled()
                    #if os(iOS)
                        .keyboardType(.phonePad)
                    #endif
                    TextField("Adress", text: $contact.address, axis: .vertical).lineLimit(1...3)
                    TextField("Webbadress", text: $contact.web).autocorrectionDisabled()
                    #if os(iOS)
                        .keyboardType(.URL).textInputAutocapitalization(.never)
                    #endif
                    TextField("Anteckning", text: $contact.note, axis: .vertical).lineLimit(2...6)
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

import SwiftUI
import HealthCore

/// One person's profile: name, born with age, where listed, and the two plain lines every clinic asks about
/// — "Överkänslighet" and "Läkemedel just nu" — each with when it was last changed and by whom.
struct ProfileScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    private let module = Modules.module("tidslinje")
    @State private var picked = ""
    @State private var editing: Person?
    @State private var showing = false
    @State private var vardFor: Person?
    @State private var width: CGFloat = 700

    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }

    var body: some View {
        let person = visaPerson(store, picked: picked)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VisaPersonPicker(picked: $picked)
                if let p = person {
                    let listed = store.data.contacts.first { $0.id == p.listedAtID && !$0.isRemoved }?.name ?? ""
                    let hyperAt = p.hypersensitivityAt ?? p.meta.modifiedAt
                    let medsAt = p.medicinesNowAt ?? p.meta.modifiedAt
                    topRow(p, listed: listed, older: min(hyperAt, medsAt))
                    VaccinCard(module: module, symbol: "person", title: p.name, titleID: "profil-name") {
                        VStack(spacing: 0) {
                            field("Född") {
                                if p.born.isEmpty { MissingChip(word: "Födelsedag saknas") } else {
                                    Text(verbatim: Day.shown(p.born) + (Day.age(born: p.born, on: Day.today).map { " (\($0) år)" } ?? "")).font(.subheadline)
                                }
                            }
                            if !p.personnummer.isEmpty { field("Personnummer") { Text(verbatim: p.personnummer).font(.subheadline).monospacedDigit() } }
                            field("Listad på") {
                                if listed.isEmpty { MissingChip(word: "Listad på saknas") } else { Text(verbatim: listed).font(.subheadline) }
                            }
                        }
                    }
                    VaccinCard(module: module, symbol: "stethoscope", title: "Frågas vid varje besök") {
                        VStack(spacing: 0) {
                            if wide {
                                HStack(spacing: 10) {
                                    Text("Senast ändrad").frame(width: Self.dayWidth, alignment: .leading)
                                    Text("Rad").frame(maxWidth: .infinity, alignment: .leading)
                                    Text("Vem").frame(width: Self.byWidth, alignment: .leading)
                                    Text("").frame(width: Self.lastWidth, alignment: .leading)
                                }
                                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                                Divider()
                            }
                            hypersensitivityLine(p, typedAt: hyperAt)
                            medicinesLine(p, typedAt: medsAt)
                        }
                    }
                    Button { showing = true } label: { Label("Visa på mottagningen", systemImage: "rectangle.on.rectangle").font(.footnote.weight(.semibold)).fontDesign(.rounded) }
                        .buttonStyle(SmallButtonStyle(ink: module.ink(scheme))).frame(minHeight: 44).accessibilityIdentifier("profil-show")
                    SmallButton(word: "Exportera för vården", module: module, symbol: "cross.case") { vardFor = p }
                        .frame(minHeight: 44).accessibilityIdentifier("profile-vardexport")
                    Text("Överkänslighet kommer från delen Allergier och läkemedel från delen Läkemedel; dina gamla rader står kvar under.").font(.footnote).foregroundStyle(.secondary)
                } else {
                    ContentUnavailableView("Ingen person än", systemImage: "person").frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .pictureScroll()
        .navigationTitle("Profil")
        .sheet(item: $editing) { p in ProfilEditView(person: p, module: module).visaSheetFrame() }
        .sheet(item: $vardFor) { p in VardExportView(personID: p.id) }
        .sheet(isPresented: $showing) {
            NavigationStack {
                ShowScreen()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { showing = false }.keyboardShortcut(.cancelAction) } }
            }.visaSheetFrame()
        }
    }

    private static let dayWidth: CGFloat = 100
    private static let byWidth: CGFloat = 140
    private static let lastWidth: CGFloat = 70

    @ViewBuilder private func topRow(_ p: Person, listed: String, older: Date) -> some View {
        let age = p.born.isEmpty ? nil : Day.age(born: p.born, on: Day.today)
        let days = older == .distantPast ? nil : Day.days(from: Day.text(older), to: Day.today)
        let missing = (p.born.isEmpty ? 1 : 0) + (listed.isEmpty ? 1 : 0)
        let tiles = TileBand {
            VaccinTile(value: age.map { "\($0)" } ?? "—", word: p.born.isEmpty ? "födelsedag saknas" : "år · född \(Day.shown(p.born))", id: "profil-tile-age")
            VaccinTile(value: days.map { "\(max(0, $0))" } ?? "—", word: "dagar sedan översyn", id: "profil-tile-days")
            VaccinTile(value: "\(missing)", word: "uppgifter saknas", tint: missing == 0 ? .primary : Look.missing(scheme), id: "profil-tile-missing")
        }
        .fixedSize(horizontal: false, vertical: true)
        let edit = Button { editing = p } label: { Label("Ändra profil", systemImage: "pencil").padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: module))
            .accessibilityIdentifier("profil-edit")
        if wide { HStack(spacing: 8) { tiles; edit.frame(width: 190) } } else { VStack(spacing: 8) { tiles; edit } }
    }

    /// Label | value when wide, label over value when narrow.
    private func field<Value: View>(_ name: String, @ViewBuilder value: @escaping () -> Value) -> some View {
        CardLine {
            Group {
                if wide {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(name).font(.subheadline).foregroundStyle(.secondary).frame(width: 130, alignment: .leading)
                        value().frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name).font(.footnote).foregroundStyle(.secondary)
                        value()
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// "Läkemedel just nu" comes from the real list (the medicines in use); the person's old typed line stays right under it.
    /// The list from Allergier (0.9) first; the person's old typed line stays under it, labelled.
    private func hypersensitivityLine(_ p: Person, typedAt: Date) -> some View {
        let list = AllergiRules.active(store.data, person: p.id)
        var listed = AllergiRules.summaryLines(store.data, person: p.id).map(\.text)
        if p.noKnownDrugAllergies && !list.contains(where: { $0.category == "lakemedel" }) { listed.append(EmergencyCard.noDrugAllergies) }
        let old = RichNote.plain(p.hypersensitivity).trimmingCharacters(in: .whitespacesAndNewlines)
        let text = (listed + (old.isEmpty ? [] : [listed.isEmpty ? old : "\(Summary.oldLineLabel): " + old])).joined(separator: "\n")
        let newest = list.max { $0.meta.modifiedAt < $1.meta.modifiedAt }
        let useList = (newest?.meta.modifiedAt ?? .distantPast) > typedAt
        return line("Överkänslighet", text, at: useList ? newest!.meta.modifiedAt : typedAt,
             by: useList ? newest!.meta.changedBy : (p.hypersensitivityBy.isEmpty ? p.meta.changedBy : p.hypersensitivityBy), id: "profil-hyper", person: p)
    }

    @ViewBuilder private func medicinesLine(_ p: Person, typedAt: Date) -> some View {
        let meds = LakemedelRules.inUse(store.data, person: p.id)
        let listed = meds.map { LakemedelRules.title($0) + ($0.dosage.trimmingCharacters(in: .whitespaces).isEmpty ? "" : " — " + $0.dosage.trimmingCharacters(in: .whitespaces)) }
        let old = RichNote.plain(p.medicinesNow).trimmingCharacters(in: .whitespacesAndNewlines)
        let text = (listed + (old.isEmpty ? [] : ["\(Summary.oldLineLabel): " + old])).joined(separator: "\n")
        let newest = meds.max { $0.meta.modifiedAt < $1.meta.modifiedAt }
        let useList = (newest?.meta.modifiedAt ?? .distantPast) > typedAt
        line("Läkemedel just nu", text, at: useList ? newest!.meta.modifiedAt : typedAt,
             by: useList ? newest!.meta.changedBy : (p.medicinesNowBy.isEmpty ? p.meta.changedBy : p.medicinesNowBy), id: "profil-meds", person: p)
    }

    private func line(_ title: String, _ text: String, at: Date, by: String, id: String, person: Person) -> some View {
        let shown = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return CardLine {
            DoseLine(wide: wide, day: "", dateText: at == .distantPast ? "okänt datum" : Day.text(at),
                     main: Text(title).fontWeight(.semibold).foregroundStyle(module.ink(scheme)) + Text(verbatim: "\n" + (shown.isEmpty ? Summary.nothingEntered : shown)),
                     dw: Self.dayWidth, tw: Self.byWidth, lw: Self.lastWidth,
                     third: { if !by.isEmpty { Text(verbatim: "av \(by)").font(.footnote).foregroundStyle(.secondary) } },
                     last: { SmallButton(word: "Ändra", module: module, symbol: "pencil") { editing = person } })
            .accessibilityElement(children: .combine).accessibilityIdentifier(id)
        }
    }
}

/// Change the two lines, the personnummer and where the person is listed.
struct ProfilEditView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let module: Module
    /// A list with a search is open: Avbryt (Escape) and Spara (⌘Return) wait for it.
    @State private var listOpen = false
    @State private var person: Person
    private let original: Person
    init(person: Person, module: Module) { self.module = module; self.original = person; _person = State(initialValue: person) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Överkänslighet") {
                    RichNoteRow("Till exempel: penicillin (utslag 1994, angivet av läkare)", text: $person.hypersensitivity, module: module, minLines: 2, id: "profil-edit-hyper")
                }
                Section("Egen rad från förr (läkemedel)") {
                    RichNoteRow("Namn, styrka och hur ofta", text: $person.medicinesNow, module: module, minLines: 2, id: "profil-edit-meds")
                }
                Section {
                    SearchPickButton(title: "Listad på",
                                     items: PickLists.keeping(person.listedAtID, [PickLists.none("Inte angivet")] + PickLists.contacts(store.data.contacts.filter { !$0.isRemoved }.sorted { $0.name < $1.name }),
                                                              word: "Kontakten finns inte längre"),
                                     chosen: [person.listedAtID], tint: module.ink(scheme), words: .swedish, key: "profil-edit-listed", isOpen: $listOpen) { person.listedAtID = $0 }
                    TextField("Personnummer (ÅÅÅÅMMDD-XXXX)", text: $person.personnummer).multilineTextAlignment(.leading).autocorrectionDisabled().accessibilityIdentifier("profil-edit-pnr").macTypingRow("Personnummer (ÅÅÅÅMMDD-XXXX)")
                    #if os(iOS)
                        .keyboardType(.numbersAndPunctuation)
                    #endif
                } footer: { Text("Personnumret visas bara på utskriften och skickas aldrig någonstans.").font(.footnote) }
            }
            .groupedFormLook().navigationTitle("Ändra profil")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { VisaEditToolbar(canSave: true, waiting: listOpen, cancel: { dismiss() }, save: save) }
        }
    }

    private func save() {
        var p = person
        p.personnummer = p.personnummer.trimmingCharacters(in: .whitespaces)
        let now = Date()
        if p.hypersensitivity != original.hypersensitivity { p.hypersensitivityAt = now; p.hypersensitivityBy = store.operatorName }
        if p.medicinesNow != original.medicinesNow { p.medicinesNowAt = now; p.medicinesNowBy = store.operatorName }
        store.put(p, in: \.people)
        dismiss()
    }
}

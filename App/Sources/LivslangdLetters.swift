import SwiftUI
import HealthCore

/// Kallelser: the person enters which check-up letters arrived. The app works out no screening ages — the list of
/// programmes is only names, each with its 1177 page and the day it was checked.
struct LivslangdLetters: View {
    @Binding var editing: CheckupLetter?
    var wide: Bool = false
    @EnvironmentObject private var store: Store
    @State private var showAll = false
    private let m = Modules.module("livslangd")

    var body: some View {
        let letters = store.data.of(store.data.letters, store.personFilter).sorted { ($0.receivedDay, $0.id) > ($1.receivedDay, $1.id) }
        VaccinCard(module: m, symbol: "envelope", title: letters.isEmpty ? "Kallelser" : "Kallelser · \(letters.count)", titleID: "livslangd-letters") {
            VStack(spacing: 0) {
                if letters.isEmpty {
                    Text("Fick du en kallelse till mammografi, cellprov eller liknande? Lägg till den här, så syns när den är bokad och klar.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
                    Divider()
                } else if wide {
                    HStack(spacing: 10) {
                        Text("Mottagen").frame(width: 92, alignment: .leading)
                        Text("Program").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Läge").frame(width: 200, alignment: .leading)
                        Text("").frame(width: 70)
                    }
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                    Divider()
                }
                ForEach(showAll ? letters : Array(letters.prefix(5))) { l in
                    CardLine {
                        DoseLine(wide: wide, day: l.receivedDay,
                                 main: Text(verbatim: l.programme.isEmpty ? "Kallelse" : l.programme).fontWeight(.semibold)
                                    + Text(verbatim: store.showsBoth ? " · \(store.name(of: l.meta.personID))" : ""),
                                 caption: l.note, tw: 200, lw: 70,
                                 third: { MarkLabel(mark: l.doneDay.isEmpty ? .due : .done, word: Poang.letterStatus(l)) },
                                 last: {
                                     SmallButton(word: "Ändra", module: m, symbol: "pencil") { editing = l }
                                         .accessibilityIdentifier("letter-\(l.id)")
                                         .accessibilityHint("Öppnar kallelsen för ändring")
                                 })
                        .contentShape(Rectangle())
                        .onTapGesture { editing = l }
                    }
                }
                if letters.count > 5 {
                    MoreButton(word: showAll ? "Visa färre" : "Visa alla \(letters.count)", open: showAll) { showAll.toggle() }
                    Divider()
                }
                HStack {
                    SmallButton(word: "Lägg till kallelse", module: m, symbol: "envelope.badge") {
                        editing = CheckupLetter(meta: Meta(personID: store.personForNew, provenance: .typed), receivedDay: Day.today)
                    }
                    .accessibilityIdentifier("livslangd-add-letter")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }
}

/// One letter: programme, received, booked, done. Avbryt / Spara.
struct LivslangdLetterEditor: View {
    @State var letter: CheckupLetter
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var received = true
    @State private var booked = false
    @State private var done = false
    @State private var receivedDate = Date()
    @State private var bookedDate = Date()
    @State private var doneDate = Date()
    private let m = Modules.module("livslangd")
    private var isNew: Bool { !store.data.letters.contains { $0.id == letter.id } }

    var body: some View {
        NavigationStack {
            Form {
                if store.data.livePeople.count > 1 {
                    Picker("Vem", selection: $letter.meta.personID) {
                        ForEach(store.data.livePeople) { p in Text(p.name).tag(p.id) }
                    }
                }
                Section {
                    Picker("Program", selection: $letter.programme) {
                        Text("Välj").tag("")
                        ForEach(Poang.facts.programmes) { p in Text(p.name).tag(p.name) }
                        if !letter.programme.isEmpty, !Poang.facts.programmes.contains(where: { $0.name == letter.programme }) {
                            Text(letter.programme).tag(letter.programme)
                        }
                    }
                    .accessibilityIdentifier("letter-programme")
                    if let p = Poang.facts.programmes.first(where: { $0.name == letter.programme }), let url = URL(string: p.source) {
                        PartLink(destination: url) { Label("Om programmet på 1177, kontrollerat \(p.checked)", systemImage: Mark.source.symbol).font(.footnote) }
                    }
                } footer: { Text("Programmen i Region Östergötland enligt 1177. Appen räknar inte ut när du kallas.") }
                Section {
                    day("Mottagen", on: $received, date: $receivedDate)
                    day("Bokad", on: $booked, date: $bookedDate)
                    day("Klar", on: $done, date: $doneDate)
                }
                Section { TextField("Anteckning", text: $letter.note, axis: .vertical).multilineTextAlignment(.leading).macTypingRow("Anteckning") }
                if !isNew {
                    Section {
                        Button("Ta bort kallelsen", role: .destructive) {
                            store.remove(letter.id, in: \.letters, undoWord: "Kallelsen borttagen"); dismiss()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(isNew ? "Ny kallelse" : "Kallelse")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("letter-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara") { save() }.tint(m.fill).disabled(letter.programme.isEmpty).accessibilityIdentifier("letter-save")
                }
            }
        }
        .macSheetFrame(minWidth: 420, minHeight: 460)
        .onAppear {
            received = !letter.receivedDay.isEmpty; booked = !letter.bookedDay.isEmpty; done = !letter.doneDay.isEmpty
            receivedDate = Day.date(letter.receivedDay) ?? Date(); bookedDate = Day.date(letter.bookedDay) ?? Date(); doneDate = Day.date(letter.doneDay) ?? Date()
        }
    }

    @ViewBuilder private func day(_ title: String, on: Binding<Bool>, date: Binding<Date>) -> some View {
        Toggle(title, isOn: on.animation())
        if on.wrappedValue { DatePicker(title + " den", selection: date, displayedComponents: .date).environment(\.locale, Locale(identifier: "sv_SE")) }
    }

    private func save() {
        letter.receivedDay = received ? Day.text(receivedDate) : ""
        letter.bookedDay = booked ? Day.text(bookedDate) : ""
        letter.doneDay = done ? Day.text(doneDate) : ""
        store.put(letter, in: \.letters, action: isNew ? "lagt till" : nil)
        dismiss()
    }
}

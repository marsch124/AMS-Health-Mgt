import SwiftUI
import HealthCore

/// Settings › Enheter: per person the Garmin key (typed on each device, kept in the Keychain, never shown), Apple Hälsa on this iPhone,
/// and for each measure the ONE source it is read from. Also when things were last fetched and how many days each series holds.
struct DevicesSettingsSection: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var hub = EnheterHub.shared

    var body: some View {
        Group {
            ForEach(store.data.livePeople) { p in PersonDevices(person: p) }
            Section {
                Text("Mätvärden från enheter hämtas bara för att visas. Appen skriver ingenting till Garmin eller Apple Hälsa. Hämtade värden sparas i appens egen mapp i iCloud, så Mac och iPhone ser samma serier.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .task { hub.attach(store); hub.reload() }
    }
}

private struct PersonDevices: View {
    let person: Person
    @EnvironmentObject private var store: Store
    @ObservedObject private var hub = EnheterHub.shared
    @State private var keyText = ""
    @State private var keySaved = false
    @State private var testResult: String?
    @State private var testing = false
    @State private var confirmRemove = false

    private var first: String { person.name.components(separatedBy: " ").first ?? person.name }
    private var isThisPhone: Bool { store.device.operatorID == person.id }

    var body: some View {
        Section {
            garmin
            apple
            ForEach(Trend.Card.allCases) { card in sourcePicker(card) }
            holdings
        } header: {
            Text("Enheter · \(first)")
        } footer: {
            Text("En enhet i taget per mått: två mätmetoder ritas aldrig på samma linje, och en Garmin-klocka som skriver till Apple Hälsa skulle annars räknas två gånger.")
        }
        .onAppear { keySaved = hub.hasGarminKey(person.id) }
    }

    // MARK: Garmin

    @ViewBuilder private var garmin: some View {
        if keySaved {
            LabeledContent("Garmin") { Text("Nyckeln är sparad").foregroundStyle(.secondary) }.accessibilityIdentifier("garmin-saved-\(person.id)")
            HStack {
                Button { Task { testing = true; testResult = await hub.testKey(person: person.id); testing = false } } label: { Text("Testa") }
                    .frame(minHeight: 44).disabled(testing).accessibilityIdentifier("garmin-test-\(person.id)")
                Spacer()
                Button("Hämta nu") { Task { await hub.fetchGarmin(person: person.id, force: true) } }.frame(minHeight: 44).disabled(hub.isBusy(person.id))
                    .accessibilityIdentifier("garmin-fetch-\(person.id)")
                Spacer()
                Button("Ta bort nyckeln", role: .destructive) { confirmRemove = true }.frame(minHeight: 44).accessibilityIdentifier("garmin-remove-\(person.id)")
            }.buttonStyle(.borderless)
            .confirmationDialog("Ta bort Garmin-nyckeln på den här enheten? Hämtade värden finns kvar.", isPresented: $confirmRemove, titleVisibility: .visible) {
                Button("Ta bort nyckeln", role: .destructive) { GarminKeys.remove(person: person.id); keySaved = false; testResult = nil }
                Button("Avbryt", role: .cancel) {}
            }
        } else {
            SecureField("Garmin-nyckel för \(first)", text: $keyText).textContentType(.password).accessibilityIdentifier("garmin-key-\(person.id)")
                #if os(iOS)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                #endif
            Button("Spara nyckeln") {
                if GarminKeys.save(keyText, person: person.id) { keySaved = true; keyText = ""; Task { await hub.fetchGarmin(person: person.id, force: true) } }
                else { testResult = "Nyckeln kunde inte sparas på den här enheten." }
            }
            .disabled(keyText.trimmingCharacters(in: .whitespaces).isEmpty).frame(minHeight: 44).accessibilityIdentifier("garmin-save-\(person.id)")
            Text("Nyckeln skrivs in på varje enhet för sig och sparas bara i enhetens nyckelring, aldrig i iCloud eller i en fil.").font(.footnote).foregroundStyle(.secondary)
        }
        if let testResult { Text(testResult).font(.footnote).accessibilityIdentifier("garmin-result-\(person.id)") }
        if let s = hub.status[person.id] { Text(s).font(.footnote).foregroundStyle(.secondary) }
        if hub.isBusy(person.id) { ProgressView("Hämtar…").font(.footnote) }
    }

    // MARK: Apple Hälsa

    @ViewBuilder private var apple: some View {
        if HealthKitReader.isAvailable {
            if isThisPhone {
                Text(HealthKitReader.beforeAsking).font(.footnote).foregroundStyle(.secondary)
                Toggle("Läs från Apple Hälsa på den här iPhone", isOn: Binding(get: { hub.appleOn(person.id) }, set: { on in Task { await hub.setApple(on, person: person.id) } }))
                    .accessibilityIdentifier("apple-toggle-\(person.id)")
                if hub.appleOn(person.id) {
                    Button("Läs in igen") { Task { await hub.readApple(person: person.id, full: true) } }.frame(minHeight: 44).disabled(hub.isBusy(person.id))
                        .accessibilityIdentifier("apple-reread-\(person.id)")
                    if let line = hub.appleLine { Text(line).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("apple-short")  }
                }
            } else {
                Text("Apple Hälsa läses på \(first)s egen iPhone och syns här via iCloud.").font(.footnote).foregroundStyle(.secondary)
            }
        } else {
            Text("Apple Hälsa finns inte på den här enheten. Värden från en iPhone syns här via iCloud när iPhonen har läst dem.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    // MARK: One source per measure

    private func sourcePicker(_ card: Trend.Card) -> some View {
        let kind = card.kinds[0]
        let options = SeriesChoice.garminCan(kind) ? [SeriesSource.garmin, SeriesSource.apple, SeriesSource.none] : [SeriesSource.apple, SeriesSource.none]
        return Picker("\(card.name), källa", selection: Binding(get: { hub.source(person: person.id, kind: kind) }, set: { hub.choose($0, person: person.id, kinds: card.kinds) })) {
            ForEach(options, id: \.self) { o in Text(o == SeriesSource.none ? "Bara det jag skriver" : o).tag(o) }
        }
        .accessibilityIdentifier("source-\(card.rawValue)-\(person.id)")
    }

    // MARK: What is held

    @ViewBuilder private var holdings: some View {
        if let at = hub.lastFetched(person: person.id) {
            Text("Senast hämtat: \(Day.text(at)) \(at.formatted(date: .omitted, time: .shortened))").font(.footnote).foregroundStyle(.secondary)
        }
        ForEach(hub.holdings(person: person.id), id: \.self) { Text($0).font(.footnote).foregroundStyle(.secondary) }
    }
}

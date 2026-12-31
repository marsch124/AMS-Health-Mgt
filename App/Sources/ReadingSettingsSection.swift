import SwiftUI
import HealthCore

/// Settings › Läsning: the key, the model, what it costs (shown BEFORE reading can be switched on), this month's
/// use, the monthly ceiling, the real accuracy, and every sending that has left the device.
struct ReadingSettingsSection: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared
    @State private var newKey = ""
    @State private var testAnswer = ""
    @State private var testing = false
    @State private var ceiling = ""
    private let facts = ReadingFacts.bundled
    private let m = Modules.module("dokument")

    var body: some View {
        Group {
            Section {
                if engine.hasKey {
                    Label("Nyckel sparad på den här enheten", systemImage: "key.fill").accessibilityIdentifier("reading-key-saved")
                    HStack(spacing: 16) {
                        Button(testing ? "Testar …" : "Testa nyckeln") { test() }.disabled(testing).accessibilityIdentifier("reading-test")
                        Button("Ta bort nyckeln") { ReadingClient.key = ""; engine.keyChanged(); testAnswer = "" }
                    }.buttonStyle(.borderless).frame(minHeight: 44)
                    if !testAnswer.isEmpty { Text(testAnswer).font(.footnote) }
                } else {
                    SecureField("Nyckel från platform.claude.com", text: $newKey).textContentType(.password).accessibilityIdentifier("reading-key-field").macTypingRow("Nyckel från platform.claude.com")
                    Button("Spara nyckeln") {
                        ReadingClient.key = newKey; newKey = ""; engine.keyChanged(); test()
                    }.disabled(newKey.trimmingCharacters(in: .whitespaces).isEmpty).frame(minHeight: 44)
                }
            } header: { PartHeading(text: "Läsning med Claude", module: m) }
            footer: { Text("Nyckeln sparas bara i den här enhetens nyckelring och visas aldrig igen. Varje enhet behöver sin egen.") }

            Section {
                LabeledContent("Modell", value: facts.model.name)
                LabeledContent("Pris", value: "\(usd(facts.inputUSDPerMillion.value)) per miljon textbitar (tokens) in, \(usd(facts.outputUSDPerMillion.value)) ut")
                Text("Ungefär \(kr(facts.expectedPerPage)) per sida").font(.headline).accessibilityIdentifier("reading-cost-page")
                Text("200 papper att börja med: cirka \(kr(facts.expectedKronor(papers: 200)))")
                Text("En vanlig månad (5 papper): cirka \(kr(facts.expectedKronor(papers: 5)))")
                Text("Källor: \(facts.inputUSDPerMillion.source), kontrollerad \(facts.inputUSDPerMillion.checked). Dollarkurs \(Sv.text(facts.sekPerUSD.value, decimals: 2)) kr (Riksbanken, \(facts.sekPerUSD.day ?? "")). Antalet textbitar per sida är en uppskattning; det verkliga står i listan nedan.")
                    .font(.footnote).foregroundStyle(.secondary)
                Toggle("Läs dokument med Claude", isOn: $engine.readingOn)
                    .disabled(!engine.costSeen)
                    .accessibilityIdentifier("reading-switch")
            } header: { PartHeading(text: "Vad det kostar", module: m) }
            footer: {
                Text("Före sändning läser telefonen själv papperet och svärtar varje personnummer. Bara de svärtade sidbilderna skickas; originalet ändras aldrig. Utan nyckel eller med läsningen avstängd sparas papperen ändå och väntar.")
            }
            .onAppear { engine.attach(store); engine.keyChanged(); if !engine.costSeen { engine.costSeen = true }; ceiling = store.data.settings.readingCeilingSEK > 0 ? Sv.text(store.data.settings.readingCeilingSEK, decimals: 0) : "" }

            Section {
                let month = SentLine.monthKronor(engine.sent, now: Date())
                let pages = monthLines.reduce(0) { $0 + $1.pages }
                Text("Den här månaden: \(pages) sidor, \(kr(month))").accessibilityIdentifier("reading-month")
                HStack {
                    Text("Tak per månad")
                    TextField("inget", text: $ceiling).multilineTextAlignment(.leading).macTypingRow("inget")
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                        .multilineTextAlignment(.leading).frame(maxWidth: 90)
                    Text("kr")
                    Spacer(minLength: 0)
                    Button("Spara") { saveCeiling() }.buttonStyle(.borderless)
                }
                .accessibilityIdentifier("reading-ceiling")
                if SentLine.ceilingReached(spent: month, ceiling: store.data.settings.readingCeilingSEK) {
                    Label("Taket är nått. Läsningen är pausad till nästa månad.", systemImage: Mark.waiting.symbol).font(.footnote)
                }
                Text(accuracy).accessibilityIdentifier("reading-accuracy")
                NavigationLink { ReadingSentList() } label: { Text("Vad har lämnat enheten (\(engine.sent.count))") }
                    .accessibilityIdentifier("reading-sent")
            } header: { PartHeading(text: "Användning", module: m) }
            footer: { Text("Tomt tak eller 0 betyder inget tak. Rättningar räknas bara på den här enheten och skickas aldrig.") }
        }
    }

    private var monthLines: [SentLine] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return engine.sent.filter { cal.isDate($0.at, equalTo: Date(), toGranularity: .month) }
    }

    /// The real accuracy: how often a person had to correct a suggested value.
    private var accuracy: String {
        let n = engine.confirmedCount, c = engine.correctedIDs.count
        guard n > 0 else { return "Rättade värden: inga bekräftade än" }
        return "Rättade värden: \(c) av \(n) bekräftade (\(Sv.text(Double(c) / Double(n) * 100, decimals: 1)) %)"
    }

    private func saveCeiling() {
        let v = Sv.number(ceiling).value ?? 0
        store.updateSettings { $0.readingCeilingSEK = max(0, v) }
        store.showToast(v > 0 ? "Tak: \(Sv.kronor(v)) per månad" : "Inget tak")
    }

    private func test() {
        let k = ReadingClient.key
        guard !k.isEmpty else { return }
        testing = true
        Task { testAnswer = await ReadingClient.test(key: k); testing = false }
    }

    private func kr(_ v: Double) -> String { v < 10 ? Sv.text(v, decimals: 2) + " kr" : Sv.kronor(v) }
    private func usd(_ v: Double) -> String { Sv.text(v) + " dollar" }
}

/// "Vad har lämnat enheten": one line per sending — which paper, how many pages, when, to which model, how much.
struct ReadingSentList: View {
    @ObservedObject private var engine = ImportEngine.shared
    var body: some View {
        List {
            if engine.sent.isEmpty { Text("Inget har lämnat enheten än.").foregroundStyle(.secondary) }
            ForEach(engine.sent) { s in
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.paperTitle).font(.body)
                    Text(verbatim: "\(Day.text(s.at)) \(s.at.formatted(date: .omitted, time: .shortened)) · \(s.pages) sidor · \(s.model) · \(Sv.text(Double(s.bytes) / 1_000_000, decimals: 1)) MB")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(verbatim: "\(s.maskedWords) · \(Sv.text(Double(s.inputTokens + s.outputTokens), decimals: 0)) textbitar · \(Sv.text(s.kronor, decimals: 2)) kr · \(s.device)")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !s.done {
                        Text("Skickades, men inget svar sparades (appen stängdes eller nätet bröts). Beloppet är uppskattat.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .navigationTitle("Vad har lämnat enheten")
        .onAppear { engine.loadSent() }
    }
}

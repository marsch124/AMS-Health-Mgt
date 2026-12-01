import SwiftUI
import HealthCore
import UniformTypeIdentifiers

// Den här enheten, Lås, Originalmappen, iCloud.

struct SettingsDeviceSection: View {
    @EnvironmentObject private var store: Store
    #if os(macOS)
    @AppStorage("macOpenFirst") private var macOpenFirst = true
    #endif
    var body: some View {
        Section {
            Picker("Vem använder appen här", selection: Binding(get: { store.device.operatorID }, set: { store.device.operatorID = $0 })) {
                ForEach(store.data.livePeople) { Text($0.name).tag($0.id) }
            }.accessibilityIdentifier("settings-operator")
            Text("Namnet skrivs i ändringsloggen vid varje ändring som görs på den här enheten.").font(.footnote).foregroundStyle(.secondary)
            Picker("Utseende", selection: Binding(get: { store.device.appearance }, set: { store.device.appearance = $0 })) {
                ForEach(AppearanceChoice.allCases) { Text($0.title).tag($0) }
            }.accessibilityIdentifier("settings-appearance")
            #if os(macOS)
            Toggle("Öppna det första direkt", isOn: $macOpenFirst).accessibilityIdentifier("settings-mac-open-first")
            Text("På Macen: Läkemedel, Blodvärden, Hälsoärenden och Livslängd visar det första i listan till höger direkt, i stället för ”Inget valt”.").font(.footnote).foregroundStyle(.secondary)
            #endif
        } header: { SettingsHeader(text: "Den här enheten", part: "dokument") }
    }
}

struct SettingsLockSection: View {
    @EnvironmentObject private var store: Store
    private static let choices: [(Int, String)] = [(0, "Direkt"), (5, "5 minuter"), (15, "15 minuter"), (60, "60 minuter")]
    var body: some View {
        Section {
            Picker("Lås igen efter", selection: Binding(get: { store.data.settings.lockMinutes }, set: { v in store.updateSettings { $0.lockMinutes = v } })) {
                ForEach(Self.choices, id: \.0) { Text($0.1).tag($0.0) }
            }.accessibilityIdentifier("settings-lockMinutes")
            Text("Låset gäller appen, inte mappen med originalpappren: den som sitter vid en upplåst enhet kan öppna de filerna. Låt Apples egen inställning ”Kräv Face ID” för appen vara avstängd — då frågar enheten två gånger.")
                .font(.footnote).foregroundStyle(.secondary)
        } header: { SettingsHeader(text: "Lås", part: "livslangd") }
    }
}

struct SettingsPapersSection: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var papers: PapersFolder
    @State private var picking = false
    /// Files that did not move to the new folder, with the reason (they stay where they were and are still found there).
    @State private var notMoved: [String] = []
    var body: some View {
        Section {
            LabeledContent("Mapp") { Text(papers.shownPath).multilineTextAlignment(.trailing).textSelection(.enabled) }.accessibilityIdentifier("papers-path")
            if !notMoved.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(notMoved.count) \(notMoved.count == 1 ? "fil flyttades" : "filer flyttades") inte. De ligger kvar i den förra mappen, och appen hittar dem inte förrän de är flyttade: välj mappen igen för att försöka på nytt, eller flytta dem för hand i Filer.")
                        .font(.footnote)
                    ForEach(notMoved, id: \.self) { Text($0).font(.footnote).foregroundStyle(.secondary) }
                }.accessibilityIdentifier("papers-not-moved")
            }
            Button { picking = true } label: { Label("Välj mapp", systemImage: "folder") }.accessibilityIdentifier("papers-choose")
            Text("Originalpappren ligger som vanliga filer, en mapp per person, så att de går att öppna i Filer utan appen. Gå till t.ex. iCloud Drive › Documents › Hälsa › AMS Health Mgt — eller en annan mapp du väljer själv. Det görs en gång på varje enhet.")
                .font(.footnote).foregroundStyle(.secondary)
        } header: { SettingsHeader(text: "Originalmappen", part: "tidslinje") }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { chose(url) }
        }
    }
}

extension SettingsPapersSection {
    /// Moves the papers along; a paper whose file got a new name (a clash) follows it, logged like any change.
    fileprivate func chose(_ url: URL) {
        let r = papers.choose(url)
        for (from, to) in r.renamed {
            for var p in store.data.papers where !p.isRemoved && p.file == from {
                p.file = to
                store.put(p, in: \.papers, action: "nytt filnamn i originalmappen")
            }
        }
        notMoved = r.failed.map { "\($0.file): \($0.why)" }
        let renamed = r.renamed.isEmpty ? "" : " \(r.renamed.count) fick ett nytt namn eftersom namnet var upptaget."
        store.showToast(r.failed.isEmpty ? "Originalmappen är vald. \(r.moved) filer flyttades.\(renamed)"
                                         : "Originalmappen är vald. \(r.moved) filer flyttades, \(r.failed.count) inte.\(renamed)")
    }
}

struct SettingsCloudSection: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        Section {
            LabeledContent("Läge") { Text(store.cloudState).multilineTextAlignment(.trailing) }.accessibilityIdentifier("cloud-state")
            LabeledContent("Senast synkad") { Text(store.lastSynced.map(Grund.when) ?? "ännu inte").multilineTextAlignment(.trailing) }
            Button { store.syncNow() } label: { Label(store.syncing ? "Synkar…" : "Synka nu", systemImage: "arrow.triangle.2.circlepath") }
                .disabled(store.syncing).accessibilityIdentifier("cloud-sync")
            if store.conflictsMerged > 0 {
                Text("\(store.conflictsMerged) bortsatta kopior från iCloud har lagts ihop med resten.").font(.footnote)
            }
            if let problem = store.saveProblem {
                Label("Sparandet gick inte: \(problem)", systemImage: "exclamationmark.triangle").font(.footnote).accessibilityIdentifier("cloud-problem")
            }
            Text("Bara med Avancerat dataskydd påslaget på Apple-kontot är iCloud-uppgifterna totalt krypterade — annars har Apple nycklarna. Det är ditt val att slå på det.")
                .font(.footnote).foregroundStyle(.secondary)
            Link(destination: URL(string: "https://support.apple.com/sv-se/102651")!) { Label("Apples sida om Avancerat dataskydd", systemImage: "arrow.up.right.square") }.font(.footnote)
        } header: { SettingsHeader(text: "iCloud", part: "arenden") }
    }
}

import SwiftUI
import HealthCore

/// "Fyll i flera doser": tick the doses that got the same vaccine, write the product once, Spara.
/// The rule lives in `VaccineRules.applyProduct`: the product goes on every ticked dose, a disease only where a dose has none.
struct DoseBulkForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let facts = VaccineFacts.shared
    private let m = Modules.module("vaccin")

    @State private var picked: Set<String> = []
    @State private var product = ""
    @State private var diseases: Set<String> = []
    @State private var diseasesOpen = false

    /// Given doses of the shown person(s) that lack their product, newest first.
    private var doses: [VaccineDose] {
        store.data.of(store.data.doses, store.personFilter)
            .filter { $0.given && $0.product.trimmingCharacters(in: .whitespaces).isEmpty }
            .sorted { $0.day > $1.day }
    }
    /// One group per disease (as the dose names it), in the order of the facts; doses without a disease last.
    private var groups: [(title: String, doses: [VaccineDose])] {
        let all = doses
        var out: [(String, [VaccineDose])] = []
        var seen: Set<String> = []
        for d in all {
            let title = groupTitle(d)
            if seen.insert(title).inserted { out.append((title, all.filter { groupTitle($0) == title })) }
        }
        return out.sorted { a, b in (a.0 == unknown ? 1 : 0, a.0) < (b.0 == unknown ? 1 : 0, b.0) }.map { (title: $0.0, doses: $0.1) }
    }
    private let unknown = "Okänt vaccin"
    private var name: String { product.trimmingCharacters(in: .whitespaces) }
    private var canSave: Bool { !picked.isEmpty && !name.isEmpty }
    private var needsDisease: Bool { doses.contains { picked.contains($0.id) && $0.diseases.isEmpty } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Kryssa för de doser som fick samma vaccin. Skriv produkten en gång och tryck Spara.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(groups, id: \.title) { g in
                    Section {
                        ForEach(g.doses) { d in row(d) }
                    } header: {
                        HStack {
                            Text("\(g.title) · \(g.doses.count)").font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                            Spacer(minLength: 8)
                            let all = g.doses.allSatisfy { picked.contains($0.id) }
                            SmallButton(word: all ? "Kryssa ur" : "Kryssa alla", module: m, symbol: all ? "square" : "checkmark.square") {
                                if all { picked.subtract(g.doses.map(\.id)) } else { picked.formUnion(g.doses.map(\.id)) }
                            }
                            .accessibilityIdentifier("bulk-all-\(g.doses.first?.id ?? "")")
                        }
                        .textCase(nil)
                    }
                }
                Section {
                    HStack {
                        TextField("Produkt, till exempel FSME-Immun", text: $product).multilineTextAlignment(.leading).accessibilityIdentifier("bulk-product").macTypingRow("Produkt, till exempel FSME-Immun")
                        Menu("Förslag") {
                            ForEach(facts.products, id: \.name) { p in Button(p.name) { product = p.name } }
                        }
                        .accessibilityIdentifier("bulk-product-menu")
                    }
                    if needsDisease {
                        DisclosureGroup(isExpanded: $diseasesOpen) {
                            ForEach(facts.diseases) { d in
                                Toggle(d.name, isOn: Binding(get: { diseases.contains(d.key) }, set: { on in if on { diseases.insert(d.key) } else { diseases.remove(d.key) } }))
                            }
                        } label: { Text(diseaseLine) }
                        .accessibilityIdentifier("bulk-diseases")
                        Text("Gäller bara kryssade doser som inte har någon sjukdom än. En dos som redan har sin sjukdom behåller den.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } header: { Text("Vaccin för de kryssade doserna").font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme)).textCase(nil) }
            }
            .formStyle(.grouped)
            .navigationTitle("Fyll i flera doser")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.accessibilityIdentifier("bulk-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button(picked.isEmpty ? "Spara" : "Spara \(picked.count) \(picked.count == 1 ? "dos" : "doser")", action: save)
                        .saveKey().disabled(!canSave).accessibilityIdentifier("bulk-save")
                }
            }
        }
        .macSheetFrame(minWidth: 520, minHeight: 620)
        .accessibilityIdentifier("bulk-form")
    }

    /// One dose: the box, the day, whose it is and which dose. The whole row ticks.
    private func row(_ d: VaccineDose) -> some View {
        let on = picked.contains(d.id)
        return Button {
            if on { picked.remove(d.id) } else { picked.insert(d.id) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: on ? Mark.selected.symbol : "square").foregroundStyle(on ? m.ink(scheme) : .secondary)
                Text(verbatim: d.day.isEmpty ? "Utan datum" : Day.shown(d.day)).font(.subheadline.weight(.semibold)).monospacedDigit()
                Text(verbatim: [store.showsBoth ? store.name(of: d.meta.personID) : "", seriesText(d), d.place].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(on ? Mark.selected.word : "Inte vald")
        .accessibilityIdentifier("bulk-row-\(d.id)")
    }

    private var diseaseLine: String {
        if !diseases.isEmpty { return "Skyddar mot: " + facts.diseases.filter { diseases.contains($0.key) }.map { short($0.key) }.joined(separator: ", ") }
        if let p = facts.product(named: name) { return "Skyddar mot: " + p.diseases.map(short).joined(separator: ", ") + " (enligt produkten)" }
        return "Skyddar mot: välj"
    }

    private func save() {
        let chosen = doses.filter { picked.contains($0.id) }
        let changed = VaccineRules.applyProduct(name, diseases: Array(diseases), to: chosen, facts: facts)
        store.putAll(changed, in: \.doses)
        store.showToast(changed.count == 1 ? "1 dos fick produkten \(name)." : "\(changed.count) doser fick produkten \(name).")
        dismiss()
    }

    private func short(_ key: String) -> String { facts.diseaseName(key).components(separatedBy: " (").first ?? key }
    private func groupTitle(_ d: VaccineDose) -> String { d.diseases.isEmpty ? unknown : d.diseases.map(short).joined(separator: " + ") }
    private func seriesText(_ d: VaccineDose) -> String {
        let label = d.doseLabel.isEmpty ? (d.doseNumber > 0 ? "Dos \(d.doseNumber)" : "Dos") : d.doseLabel
        return d.seriesTotal > 0 && d.doseNumber > 0 ? "\(label) av \(d.seriesTotal)" : label
    }
}

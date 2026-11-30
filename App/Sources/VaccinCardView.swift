import SwiftUI
import HealthCore

/// "Visa kort": one person's card, large and clean, with nothing that needs the network.
struct VaccinCardView: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    private let facts = VaccineFacts.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Personlig kopia — inte ett officiellt intyg").font(.title3.weight(.bold)).accessibilityIdentifier("card-heading")
                    if let p = store.data.person(personID) {
                        Text(p.name).font(.title2.weight(.semibold))
                        Text("Född \(p.born)\(p.personnummer.isEmpty ? "" : " · \(p.personnummer)")").font(.body)
                    }
                    let doses = store.data.of(store.data.doses, personID).filter(\.given)
                    ForEach(keys(doses), id: \.self) { key in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(facts.diseaseName(key)).font(.headline)
                            ForEach(doses.filter { $0.diseases.contains(key) }.sorted { $0.day < $1.day }) { d in
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("\(Day.shown(d.day)) · \(d.doseLabel.isEmpty ? "dos" : d.doseLabel.lowercased()) · \(d.product.isEmpty ? "produkt saknas" : d.product)").font(.body)
                                    let more = [d.batch.isEmpty ? "" : "batchnummer \(d.batch)", d.place, d.vaccinator.isEmpty ? "" : "vaccinatör \(d.vaccinator)"].filter { !$0.isEmpty }.joined(separator: " · ")
                                    if !more.isEmpty { Text(more).font(.subheadline).foregroundStyle(.secondary) }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(.top, 6)
                    }
                    if doses.isEmpty { Text("Inga doser inlagda.").font(.body) }
                    Text("Resa som kräver bevis på vaccination mot gula febern kräver ändå pappersintyget (det gula kortet).").font(.body).padding(.top, 12)
                    Text("Skapad \(Day.today) ur era egna uppgifter. Källor: se Skydd i appen.").font(.footnote).foregroundStyle(.secondary)
                }
                .padding(Look.side)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Vaccinationskort")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction) } }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 520, minHeight: 560)
        #endif
        .accessibilityIdentifier("vaccin-card-view")
    }

    private func keys(_ doses: [VaccineDose]) -> [String] {
        let all = Set(doses.flatMap(\.diseases))
        return facts.diseases.map(\.key).filter { all.contains($0) } + all.subtracting(facts.diseases.map(\.key)).sorted()
    }
}

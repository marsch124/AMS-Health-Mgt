import SwiftUI
import HealthCore

extension TandvardFact {
    /// "Källa: Försäkringskassan: Tandvårdsstöd · sidan uppdaterad 2026-11-09 · kontrollerad 2026-11-30".
    var sourceLine: String {
        "Källa: \(sourceName)" + (pageDate.isEmpty ? "" : " · sidan uppdaterad \(pageDate)") + " · kontrollerad \(checked)"
    }
}

/// "Tandvårdsstöd — ungefär": one block per shown person. Only what the person wrote off the receipts, added up.
struct TandvardPageSupportCard: View {
    let people: [Person]
    let showsBoth: Bool
    let open: (TandvardPageSheet) -> Void
    @EnvironmentObject private var store: Store
    private let m = Modules.module("tandvard")
    private let facts = TandvardFacts.shared

    var body: some View {
        VaccinCard(module: m, symbol: "building.columns", title: "Tandvårdsstöd — ungefär", titleID: "tandvard-support") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(people) { p in block(p) }
                CardLine { Text("Summorna är det du själv skrivit av från kvittona. Vad du får tillbaka räknar Försäkringskassan ut — appen gör det inte.").font(.footnote).foregroundStyle(.secondary) }
                if TandvardRules.factsMayBeOld() {
                    CardLine { Text("Beloppen kontrollerades \(facts.checked). De kan ha ändrats sedan dess.").font(.footnote).foregroundStyle(.secondary) }
                }
            }
        }
    }

    private func allowanceText(_ p: Person) -> String {
        if p.born.isEmpty { return "Fyll i födelsedag i Profil för att se bidraget." }
        if let a = TandvardRules.allowance(born: p.born) { return "Tandvårdsbidrag i år: ungefär " + Sv.kronor(a) }
        if TandvardRules.isFree(born: p.born) { return "Tandvården är avgiftsfri till och med det år du fyller 19." }
        return "Appen har inget belopp för din ålder i år — se Försäkringskassan."
    }

    private func block(_ p: Person) -> some View {
        let s = TandvardRules.sums(store.data, person: p)
        let period = s.typedStart ? "Period: \(s.from) – \(s.to)" : "Senaste tolv månaderna: \(s.from) – \(s.to) (ingen periodstart inskriven)"
        let refNote = " (\(s.withReference) av \(s.works) åtgärder har referenspris)"
        return CardLine {
            VStack(alignment: .leading, spacing: 3) {
                if showsBoth { Text(verbatim: store.name(of: p.id)).font(.footnote).foregroundStyle(.secondary) }
                Text(verbatim: allowanceText(p)).font(.subheadline.weight(.semibold))
                Text(verbatim: period).font(.subheadline)
                Text(verbatim: "Åtgärder i perioden: \(s.works)").font(.subheadline)
                Text(verbatim: "Pris, summa: " + Sv.kronor(s.price)).font(.subheadline)
                Text(verbatim: "Referenspris, summa: " + Sv.kronor(s.reference) + refNote).font(.subheadline)
                Text(verbatim: "Ersättning enligt kvittona: " + Sv.kronor(s.support)).font(.subheadline)
                if s.withReference > 0 { Text(verbatim: TandvardRules.stepText(s.reference)).font(.subheadline) }
                if p.dentalSubscription {
                    Text("Du har angett tandvård till fast pris: högkostnadsskyddet gäller inte för det som ingår i avtalet.").font(.subheadline)
                }
                SmallButton(word: "Ändra", module: m, symbol: "pencil") { open(.support(person: p.id)) }
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityIdentifier(people.count > 1 ? "tandvard-support-edit-\(p.id)" : "tandvard-support-edit")
            }
        }
    }
}

/// "Så fungerar stödet": every fact with its source, date and link.
struct TandvardPageSourcesCard: View {
    let people: [Person]
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("tandvard")
    private let facts = TandvardFacts.shared

    var body: some View {
        let senior = people.contains { TandvardRules.isSenior(born: $0.born) }
        VaccinCard(module: m, symbol: "book.pages", title: "Så fungerar stödet", titleID: "tandvard-sources") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(facts.facts.filter { $0.key != "senior" || senior }) { f in
                    CardLine {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(f.title).font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                            Text(f.text).font(.subheadline)
                            if let url = URL(string: f.url) {
                                PartLink(destination: url) { Label(f.sourceName, systemImage: "arrow.up.right.square").multilineTextAlignment(.leading) }
                                    .font(.subheadline).tint(m.ink(scheme)).frame(minHeight: 32).accessibilityIdentifier("tandvard-fact-\(f.key)")
                            }
                            Text(f.sourceLine).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

import SwiftUI
import HealthCore

// The detail pages of the published formulas. Every page shows the parts each number is built from, where every
// part came from, the formula's publication with its link and the day the facts were checked, the limits in plain
// Swedish, and the disclaimer. A formula outside its limits says "Gäller inte för dig" and never shows a number.

/// One input of a formula: name and value side by side, then day, source and provenance word.
struct LivslangdInputRow: View {
    let input: ScoreInput
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: "\(input.name) \(input.value)").font(.subheadline)
            HStack(spacing: 6) {
                if !input.day.isEmpty { Text(verbatim: input.day).font(.footnote).foregroundStyle(.secondary) }
                Text(verbatim: input.source).font(.footnote).foregroundStyle(.secondary)
            }
            MarkLabel(mark: input.provenance.mark)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(input.name) \(input.value), \(input.day), \(input.source), \(input.provenance.label)")
    }
}

/// "Gäller inte för dig", "Kan inte räknas än", "Formeln är inte verifierad än".
struct LivslangdStatusText: View {
    let status: ScoreStatus
    var body: some View {
        switch status {
        case .value: EmptyView()
        case .notValid(let why):
            VStack(alignment: .leading, spacing: 2) {
                Text("Gäller inte för dig").font(.headline)
                Text(verbatim: why).font(.subheadline)
            }
        case .missing(let what):
            VStack(alignment: .leading, spacing: 2) {
                Text("Kan inte räknas än").font(.headline)
                Text(verbatim: "Saknas: " + what.joined(separator: ", ") + ".").font(.subheadline)
            }
        case .notVerified:
            Text("Formeln är inte verifierad än").font(.headline)
        }
    }
}

/// The formula's name, publication, year, link, checked day and limits.
struct LivslangdFormulaFacts: View {
    let key: String
    var conversions: [String] = []
    private let m = Modules.module("livslangd")
    var body: some View {
        if let f = Poang.facts.formulas[key] {
            VStack(alignment: .leading, spacing: 4) {
                PartHeading(text: "Om formeln", module: m)
                Text(verbatim: "\(f.name) (\(f.year))").font(.subheadline.weight(.semibold))
                Text(verbatim: f.publication).font(.footnote)
                if let url = URL(string: f.url) { PartLink(destination: url) { Label("Publikationen", systemImage: Mark.source.symbol).font(.footnote) } }
                Text(verbatim: "Kontrollerad \(f.checked). \(f.verifiedAgainst)").font(.footnote).foregroundStyle(.secondary)
                PartHeading(text: "Gäller för", module: m)
                ForEach(f.limits, id: \.self) { Text(verbatim: "• " + $0).font(.footnote) }
                if !conversions.isEmpty {
                    PartHeading(text: "Omräkningar", module: m)
                    ForEach(Poang.facts.conversions.filter { conversions.contains($0.key) }, id: \.key) { c in
                        Text(verbatim: "• \(c.text) – källa: \(c.source), kontrollerad \(c.checked)").font(.footnote)
                    }
                }
            }
            .accessibilityIdentifier("formula-facts-\(key)")
        }
    }
}

/// Hjärta och kärl: SCORE2 and Life's Essential 8 for one person.
struct LivslangdHjartaScreen: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("livslangd")

    var body: some View {
        let s = Poang.score2(store.data, person: personID)
        let l = Poang.le8(store.data, person: personID)
        ScrollView {
            VStack(alignment: .leading, spacing: Look.gap) {
                PartHeading(text: "SCORE2", module: m)
                score2Result(s)
                ForEach(s.inputs) { LivslangdInputRow(input: $0) }
                LivslangdFormulaFacts(key: "score2")

                PartHeading(text: "Life's Essential 8", module: m)
                le8Total(l)
                ForEach(l.parts) { part in le8Row(part) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "Kost — egen skattning, inte den publicerade kostskalan: " + (l.dietSelf ?? "inte ifylld")).font(.subheadline)
                    Text("Räknas inte in i poängen.").font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("le8-diet-self")
                LivslangdFormulaFacts(key: "le8", conversions: ["cholesterol", "glucose", "hba1c"])

                Divider().padding(.vertical, 4)
                Text("Ärftlighet: registreras inte i appen.").font(.subheadline).accessibilityIdentifier("heredity-line")
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 16)
        }
        .navigationTitle("Hjärta och kärl")
        .accessibilityIdentifier("livslangd-hjarta")
    }

    @ViewBuilder private func score2Result(_ s: Poang.Score2Result) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if s.status == .value, let p = s.percent {
                Text(verbatim: "Forskningsbaserad uppskattning: \(p < 1 ? "under 1" : Sv.text(p.rounded(), decimals: 0)) % risk inom 10 år enligt SCORE2 (ESC 2021)")
                    .font(.headline).foregroundStyle(m.ink(scheme))
                Text("10-årsrisk för hjärt-kärlhändelse, dödlig eller inte, bland personer med samma värden. Region: måttlig risk (Sverige).")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                LivslangdStatusText(status: s.status)
            }
            if s.unconfirmed { MarkLabel(mark: .unconfirmed, word: "Bygger på ej bekräftade värden") }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("score2-result")
    }

    @ViewBuilder private func le8Total(_ l: Poang.LE8Result) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if l.status == .notVerified { Text("Formeln är inte verifierad än").font(.headline) }
            else if let mean = l.partialMean {
                Text(verbatim: "Medel \(Sv.text(mean.rounded(), decimals: 0)) poäng av 100 – \(l.label)").font(.headline).foregroundStyle(m.ink(scheme))
            } else { LivslangdStatusText(status: l.status) }
            Text("Varje del ger 0–100 poäng enligt publikationens tabell.").font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("le8-total")
    }

    @ViewBuilder private func le8Row(_ part: Poang.LE8Part) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: part.points.map { "\(part.name) \($0) poäng" } ?? "\(part.name) saknas").font(.subheadline.weight(.semibold))
            Text(verbatim: part.note).font(.footnote).foregroundStyle(.secondary)
            ForEach(part.inputs) { LivslangdInputRow(input: $0).padding(.leading, 12) }
        }
        .padding(.vertical, 2)
        .accessibilityIdentifier("le8-part-\(part.key)")
    }
}

/// Biologisk ålder (PhenoAge): whole years, inside Longevity, never a headline; no trend line before three draws.
struct LivslangdBioScreen: View {
    let personID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("livslangd")

    var body: some View {
        let r = Poang.phenoAge(store.data, person: personID)
        let history = Poang.phenoHistory(store.data, person: personID)
        ScrollView {
            VStack(alignment: .leading, spacing: Look.gap) {
                PartHeading(text: "Biologisk ålder enligt PhenoAge", module: m)
                VStack(alignment: .leading, spacing: 2) {
                    if r.status == .value, let y = r.years {
                        Text(verbatim: "Forskningsuppskattning: \(y) år, från provtagningen \(r.drawDay)").font(.headline).foregroundStyle(m.ink(scheme))
                        Text("Artikeln anger ingen felmarginal för en enskild person. Ett nytt prov kan ge flera års skillnad bara av slumpen.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        LivslangdStatusText(status: r.status)
                    }
                    if r.unconfirmed { MarkLabel(mark: .unconfirmed, word: "Bygger på ej bekräftade värden") }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("pheno-result")
                ForEach(r.inputs) { LivslangdInputRow(input: $0) }

                if history.count > 1 {
                    PartHeading(text: "Tidigare provtagningar", module: m)
                    ForEach(history, id: \.drawDay) { h in Text(verbatim: "\(h.drawDay): \(h.years ?? 0) år").font(.subheadline) }
                }
                if history.count < Poang.phenoTrendMinimum {
                    Text("Ingen kurva visas förrän tre provtagningar finns.").font(.footnote).foregroundStyle(.secondary)
                }

                NavigationLink { LivslangdChecklistScreen().partColoured("livslangd") } label: {
                    Label("Vad ett blodprov behöver innehålla", systemImage: "checklist").font(.subheadline)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("pheno-checklist-link")

                LivslangdFormulaFacts(key: "phenoage", conversions: ["alp", "crp", "wbc"])
                Divider().padding(.vertical, 4)
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 16)
        }
        .navigationTitle("Biologisk ålder")
        .accessibilityIdentifier("livslangd-bio")
    }
}

/// The nine tests PhenoAge needs, to hand to a lab. Information, not advice.
struct LivslangdChecklistScreen: View {
    private let m = Modules.module("livslangd")
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Look.gap) {
                Text("Det här är de nio blodvärden formeln PhenoAge använder. Alla nio behöver komma från samma provtagning, och varje värde behöver vara ett exakt tal.")
                    .font(.subheadline)
                PartHeading(text: "Nio blodvärden", module: m)
                ForEach(Poang.facts.bloodChecklist) { item in
                    Label { Text(verbatim: "\(item.name), \(item.unit)").font(.subheadline) } icon: { Image(systemName: "square") }
                        .accessibilityLabel("\(item.name), i enheten \(item.unit)")
                }
                Text("Åldern räknas från födelsedagen.").font(.footnote).foregroundStyle(.secondary)
                Text("Det här är information om formeln, inte ett råd om vilka prover du ska ta. Fråga mottagningen vad som går att ta.")
                    .font(.footnote).foregroundStyle(.secondary)
                if let f = Poang.facts.formulas["phenoage"], let url = URL(string: f.url) {
                    PartLink(destination: url) { Label("Källa: \(f.name), kontrollerad \(f.checked)", systemImage: Mark.source.symbol).font(.footnote) }
                }
            }
            .padding(.horizontal, Look.side).padding(.bottom, 16)
        }
        .navigationTitle("Blodprovets innehåll")
        .accessibilityIdentifier("pheno-checklist")
    }
}

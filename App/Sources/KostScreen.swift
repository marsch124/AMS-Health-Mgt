import SwiftUI
import HealthCore

/// Kost (1.2): a light food diary, the person's own food plan, a link to Big 12S, diets someone advised, nutrient blood values,
/// supplements and weight. 🚨 Quiet and kind: nothing here is red or amber, no day outside the plan is counted, there is no
/// streak and no verdict on food. Top to bottom: three tiles, the main pair "Ny måltid" + "Min matplan", Big 12S, the plan,
/// the diary, diets, nutrient values, supplements, weight, "Visa för dietisten", the footer. Mac wide: diary left, the rest right.
struct KostScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @State private var sheet: KostPageSheet?
    @State private var showHistory = false
    @State private var width: CGFloat = 390
    @State private var bigMissing = false
    @State private var waterLine: String?
    private let m = Modules.module("kost")

    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func titled(_ t: String, _ p: Person) -> String { store.showsBoth ? t + " · " + store.name(of: p.id) : t }

    var body: some View {
        let d = store.data
        let today = Day.today
        let people = shownPeople
        let meals7 = people.map { KostRules.recent(d, person: $0.id, today: today, days: 7).count }.reduce(0, +)
        let days14 = people.map { Set(KostRules.recent(d, person: $0.id, today: today, days: 14).map(\.day)).count }.reduce(0, +)
        let supps = people.map { KostRules.supplements(d, person: $0.id).count }.reduce(0, +)
        let empty = people.allSatisfy { KostRules.meals(d, person: $0.id).isEmpty && KostRules.plan(d, person: $0.id) == nil && KostRules.diets(d, person: $0.id).isEmpty }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(meals7: meals7, days14: days14, supps: supps)
                MacColumns(sideWidth: 340) {
                    if !macWide { big12S; ForEach(people) { planCard($0) } }
                    if empty { emptyCard }
                    ForEach(people) { diaryCard($0, today: today) }
                    if !macWide { rest(people) }
                } side: {
                    if macWide { big12S; ForEach(people) { planCard($0) }; rest(people) }
                }
                Text(KostRules.planFooter).font(.footnote).foregroundStyle(.secondary).padding(.top, 4).accessibilityIdentifier("kost-footer")
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .pictureScroll()
        .task {
            if let first = shownPeople.first {
                let days = await KostGarmin.water(person: first.id, days: 3)
                waterLine = KostGarmin.line(days)
            }
        }
        .navigationTitle("Kost")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("kost-screen")
    }

    @ViewBuilder private func rest(_ people: [Person]) -> some View {
        ForEach(people) { dietCard($0) }
        ForEach(people) { nutrientCard($0) }
        ForEach(people) { supplementCard($0) }
        ForEach(people) { weightCard($0) }
        doctorCard(people)
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: KostPageSheet) -> some View {
        switch s {
        case .meal(let e, let p): MealForm(existing: e, personID: p)
        case .plan(let e, let p, let from): FoodPlanForm(existing: e, personID: p, startFrom: from)
        case .diet(let e, let p): DietForm(existing: e, personID: p)
        case .doctor(let p): KostDoctorView(personID: p)
        case .weight(let p): EnheterMeasureForm(card: .weight, person: p)
        case .lab(let id): KostDetailSheet(title: "Näringsvärde") { BlodDetailView(valueID: id) }
        case .medicine(let id): KostDetailSheet(title: "Kosttillskott") { LakemedelDetailView(medicineID: id) }
        }
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(meals7: Int, days14: Int, supps: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(meals7)", word: meals7 == 1 ? "måltid, 7 dagar" : "måltider, 7 dagar", id: "kost-tile-meals")
            VaccinTile(value: "\(days14)", word: days14 == 1 ? "dag skriven, 14 dagar" : "dagar skrivna, 14 dagar", id: "kost-tile-days")
            VaccinTile(value: "\(supps)", word: supps == 1 ? "kosttillskott" : "kosttillskott", id: "kost-tile-supps")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .meal(existing: nil, person: store.personForNew) } label: { topLabel("Ny måltid", "plus") }
            .buttonStyle(MainButtonStyle(module: m)).keyboardShortcut("n", modifiers: .command).accessibilityIdentifier("kost-add-meal")
        let plan = Button { openPlanForm(store.personForNew) } label: {
            topLabel("Min matplan", "list.bullet.clipboard").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("kost-add-plan")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; plan } }
            else { HStack(spacing: 8) { add; plan }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    private func openPlanForm(_ person: String) {
        let current = KostRules.plan(store.data, person: person)
        sheet = .plan(existing: nil, person: person, startFrom: current?.lines ?? [])
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Skriv din första måltid").font(.headline)
            Text("Några ord räcker. Skriv också din matplan om du vill ha den här. Appen räknar inget och säger inget om maten.").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook().accessibilityIdentifier("kost-empty")
    }

    // MARK: Big 12S

    private var big12S: some View {
        VaccinCard(module: m, symbol: "heart.text.square", title: "Big 12S", titleID: "kost-big12s") {
            VStack(alignment: .leading, spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { ForEach(Big12SLinks.all, id: \.url) { linkButton($0) } }
                    VStack(spacing: 8) { ForEach(Big12SLinks.all, id: \.url) { linkButton($0) } }
                }
                if bigMissing {
                    Text("Big 12S är inte installerad på den här enheten.").font(.footnote).accessibilityIdentifier("kost-big12s-missing")
                }
                Text(Big12SLinks.note).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(12)
        }
    }

    private func linkButton(_ l: Big12SLinks.Link) -> some View {
        Button {
            guard let url = URL(string: l.url) else { return }
            bigMissing = false
            openURL(url) { accepted in if !accepted { bigMissing = true } }
        } label: {
            Label(l.word, systemImage: l.symbol).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(m.ink(scheme)).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 44)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(m.ink(scheme)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("kost-big12s-\(l.url.replacingOccurrences(of: "big12s://", with: ""))")
    }

    // MARK: Min matplan

    private func planCard(_ p: Person) -> some View {
        let current = KostRules.plan(store.data, person: p.id)
        let older = KostRules.planHistory(store.data, person: p.id).filter { $0.id != current?.id }
        return VaccinCard(module: m, symbol: "list.bullet.clipboard", title: titled("Min matplan", p), titleID: "kost-plan-\(p.id)") {
            VStack(alignment: .leading, spacing: 6) {
                if let c = current {
                    Text(verbatim: "Gäller sedan " + Day.shown(c.validFrom)).font(.footnote).foregroundStyle(.secondary)
                    ForEach(Array(c.lines.enumerated()), id: \.offset) { _, l in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(m.ink(scheme)).accessibilityHidden(true)
                            Text(verbatim: l).font(.subheadline)
                        }
                    }
                    HStack {
                        SmallButton(word: "Ändra planen", module: m, symbol: "pencil") { sheet = .plan(existing: nil, person: p.id, startFrom: c.lines) }
                            .accessibilityIdentifier("kost-plan-edit-\(p.id)")
                        Spacer(minLength: 0)
                    }
                    if !older.isEmpty {
                        Button { withAnimation { showHistory.toggle() } } label: {
                            HStack(spacing: 4) {
                                Text(verbatim: "Tidigare planer · \(older.count)").font(.footnote).foregroundStyle(.secondary)
                                Image(systemName: showHistory ? "chevron.up" : "chevron.down").font(.caption2).foregroundStyle(.secondary)
                            }
                            .frame(minHeight: 36).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("kost-plan-history-\(p.id)")
                        if showHistory {
                            ForEach(older) { o in
                                Button { sheet = .plan(existing: o, person: p.id, startFrom: []) } label: {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: "Från " + Day.shown(o.validFrom)).font(.footnote.weight(.semibold))
                                        Text(verbatim: o.lines.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("kost-plan-old-\(o.id)")
                            }
                        }
                    }
                } else {
                    Text("Skriv din matplan med dina egna ord, en rad för varje regel. Du kan byta den när du vill.").font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        SmallButton(word: "Skriv matplanen", module: m, symbol: "plus") { sheet = .plan(existing: nil, person: p.id, startFrom: []) }
                            .accessibilityIdentifier("kost-plan-new-\(p.id)")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    // MARK: Dagbok

    private func diaryCard(_ p: Person, today: String) -> some View {
        let list = KostRules.recent(store.data, person: p.id, today: today, days: 14)
        let days = Array(Set(list.map(\.day))).sorted(by: >)
        let line = KostRules.symptomLine(list)
        return VaccinCard(module: m, symbol: "fork.knife", title: titled("Dagbok", p), trailing: "senaste 14 dagarna", titleID: "kost-diary-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty {
                    Text("Inga måltider skrivna de senaste 14 dagarna. Tryck på Ny måltid när du vill.").font(.subheadline).foregroundStyle(.secondary).padding(12)
                }
                if !line.isEmpty {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Det jag skrivit efter maten").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                        Text(verbatim: line).font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6).accessibilityElement(children: .combine).accessibilityIdentifier("kost-symptomline-\(p.id)")
                    Divider()
                }
                ForEach(days, id: \.self) { day in
                    Text(verbatim: Day.shown(day)).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(m.ink(scheme))
                        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
                    ForEach(list.filter { $0.day == day }.sorted { $0.time < $1.time }) { meal in mealRow(meal) }
                }
            }
        }
    }

    private func mealRow(_ meal: MealNote) -> some View {
        let plan = KostRules.planWord(meal.plan)
        let sym = meal.symptoms.map(FoodSymptom.word).joined(separator: ", ")
        let sub = [plan, sym].filter { !$0.isEmpty }.joined(separator: " · ")
        return CardLine {
            Button { sheet = .meal(existing: meal, person: meal.meta.personID) } label: {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: KostRules.mealLine(meal)).font(.subheadline).multilineTextAlignment(.leading)
                        if !sub.isEmpty { Text(verbatim: sub).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 0)
                    if !meal.file.isEmpty { KostPhotoView(meal: meal).frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 6)).accessibilityLabel("Har foto") }
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("kost-meal-\(meal.id)")
        }
    }

    // MARK: Kost på ordination

    private func dietCard(_ p: Person) -> some View {
        let list = KostRules.diets(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "stethoscope", title: titled("Kost på ordination", p), titleID: "kost-diets-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Ingen kost på ordination inskriven.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { x in
                    CardLine {
                        Button { sheet = .diet(existing: x, person: p.id) } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: x.name).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                Text(verbatim: DietSource.word(x.statedBy) + " · " + Day.shown(x.fromDay) + (x.isOn ? " och framåt" : " till " + Day.shown(x.toDay)))
                                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                if !x.rules.isEmpty { Text(verbatim: x.rules).font(.footnote).foregroundStyle(.secondary).lineLimit(3).multilineTextAlignment(.leading) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("kost-diet-\(x.id)")
                    }
                }
                HStack { SmallButton(word: "Ny ordination", module: m, symbol: "plus") { sheet = .diet(existing: nil, person: p.id) }.accessibilityIdentifier("kost-add-diet-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Näringsvärden, kosttillskott, vikt

    private func nutrientCard(_ p: Person) -> some View {
        let list = KostRules.latestNutrients(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "drop", title: titled("Näringsvärden", p), titleID: "kost-nutrients-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga näringsvärden i blodproverna än.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { v in
                    CardLine {
                        Button { sheet = .lab(v.id) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: v.analysis).font(.subheadline.weight(.semibold))
                                Text(verbatim: [v.printed, v.unit].filter { !$0.isEmpty }.joined(separator: " ")).font(.subheadline).monospacedDigit()
                                Text(verbatim: Day.shown(v.sampleDay)).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("kost-nutrient-\(v.id)")
                    }
                }
            }
        }
    }

    private func supplementCard(_ p: Person) -> some View {
        let list = KostRules.supplements(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "pills", title: titled("Kosttillskott", p), titleID: "kost-supps-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga kosttillskott inskrivna under Läkemedel.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { med in
                    CardLine {
                        Button { sheet = .medicine(med.id) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: med.name).font(.subheadline.weight(.semibold))
                                if !med.dosage.isEmpty { Text(verbatim: med.dosage).font(.footnote).foregroundStyle(.secondary) }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("kost-supp-\(med.id)")
                    }
                }
            }
        }
    }

    private func weightCard(_ p: Person) -> some View {
        VaccinCard(module: m, symbol: "scalemass", title: titled("Vikt", p), titleID: "kost-weight-\(p.id)") {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: KostRules.weightLine(store.data, person: p.id)).font(.subheadline).accessibilityIdentifier("kost-weightline-\(p.id)")
                if let waterLine { Text(verbatim: waterLine).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("kost-water-\(p.id)") }
                HStack { SmallButton(word: "Ny vikt", module: m, symbol: "plus") { sheet = .weight(p.id) }.accessibilityIdentifier("kost-add-weight-\(p.id)"); Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    // MARK: Visa för dietisten

    private func doctorCard(_ people: [Person]) -> some View {
        VaccinCard(module: m, symbol: "person.text.rectangle", title: "För dietisten", titleID: "kost-doctor-card") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Plan, kost på ordination, kosttillskott, näringsvärden, vikt och de senaste 14 dagarnas dagbok på en sida.").font(.footnote).foregroundStyle(.secondary)
                ForEach(people) { p in
                    HStack {
                        SmallButton(word: store.showsBoth ? "Visa för dietisten · " + store.name(of: p.id) : "Visa för dietisten", module: m, symbol: "person.text.rectangle") { sheet = .doctor(p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "kost-doctor-open-\(p.id)" : "kost-doctor-open")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum KostPageSheet: Identifiable {
    case meal(existing: MealNote?, person: String)
    case plan(existing: FoodPlan?, person: String, startFrom: [String])
    case diet(existing: DietPlan?, person: String)
    case doctor(String)
    case weight(String)
    case lab(String)
    case medicine(String)
    var id: String {
        switch self {
        case .meal(let e, let p): return "meal-\(e?.id ?? "new")-\(p)"
        case .plan(let e, let p, _): return "plan-\(e?.id ?? "new")-\(p)"
        case .diet(let e, let p): return "diet-\(e?.id ?? "new")-\(p)"
        case .doctor(let p): return "doctor-\(p)"
        case .weight(let p): return "weight-\(p)"
        case .lab(let i): return "lab-\(i)"
        case .medicine(let i): return "med-\(i)"
        }
    }
}

/// An existing page (a blood value, a medicine) shown in a sheet with "Klar".
struct KostDetailSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private let m = Modules.module("kost")
    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("kost-detail-done")
                    }
                }
        }
        .tint(m.ink(scheme))
        .macSheetFrame(minWidth: 560, minHeight: 560)
    }
}

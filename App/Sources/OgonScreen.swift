import SwiftUI
import HealthCore

/// Ögon (1.5): eye tests and prescriptions, glasses and lenses with their care, eye problems, screen days with rests,
/// the app's own rough sight check, and a page for the optician. 🚨 Plain and calm: figures only, no score,
/// nothing red or amber, no "bör". A worse test has no colour of its own, and there is no chart.
/// Top to bottom: three tiles, the main pair "Nytt synprov" + "Ny anteckning", a grey note about the next check, "Senaste synprov",
/// "Alla synprov", "Glasögon och linser", "Ögonbesvär", "Skärm och vila", "Egen synkoll", "Visa för optikern", the footer.
/// Mac wide: latest test + lists left, the rest in the side column.
struct OgonScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: OgonPageSheet?
    @State private var width: CGFloat = 390
    private let m = Modules.module("ogon")

    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func titled(_ t: String, _ p: Person) -> String { store.showsBoth ? t + " · " + store.name(of: p.id) : t }

    var body: some View {
        let d = store.data
        let today = Day.today
        let people = shownPeople
        let tests = people.map { EyeRules.tests(d, person: $0.id).count }.reduce(0, +)
        let pairs = people.map { EyeRules.glasses(d, person: $0.id, on: true).count }.reduce(0, +)
        let problems = people.map { EyeRules.problems(d, person: $0.id).count }.reduce(0, +)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(tests: tests, pairs: pairs, problems: problems)
                ForEach(people) { p in
                    if let n = EyeRules.nextCheckNote(d, person: p.id, today: today) {
                        Text(verbatim: titled(n, p)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("ogon-nextcheck-\(p.id)")
                    }
                }
                MacColumns(sideWidth: 340) {
                    ForEach(people) { latestCard($0) }
                    ForEach(people) { allTestsCard($0) }
                    if !macWide { rest(people, today: today) }
                } side: {
                    if macWide { rest(people, today: today) }
                }
                Text(EyeRules.footer).font(.footnote).foregroundStyle(.secondary).padding(.top, 4).accessibilityIdentifier("ogon-footer")
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .pictureScroll()
        .navigationTitle("Ögon")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("ogon-screen")
    }

    @ViewBuilder private func rest(_ people: [Person], today: String) -> some View {
        ForEach(people) { glassesCard($0, today: today) }
        ForEach(people) { problemCard($0) }
        ForEach(people) { screenCard($0, today: today) }
        sightCard(people)
        doctorCard(people)
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: OgonPageSheet) -> some View {
        switch s {
        case .test(let e, let p): EyeTestForm(existing: e, personID: p)
        case .glasses(let e, let p): GlassesForm(existing: e, personID: p)
        case .care(let g, let i): GlassesCareForm(glassesID: g, index: i)
        case .problem(let e, let p): EyeProblemForm(existing: e, personID: p)
        case .screen(let e, let p): ScreenForm(existing: e, personID: p)
        case .sight(let p): SightCheckSheet(personID: p).macSheetFrame(minWidth: 520, minHeight: 560)
        case .doctor(let p): OgonDoctorView(personID: p)
        }
    }

    // MARK: Tiles and the buttons

    @ViewBuilder private func topRow(tests: Int, pairs: Int, problems: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(tests)", word: "synprov", id: "ogon-tile-tests")
            VaccinTile(value: "\(pairs)", word: "glasögon i bruk", id: "ogon-tile-glasses")
            VaccinTile(value: "\(problems)", word: "ögonbesvär", id: "ogon-tile-problems")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .test(existing: nil, person: store.personForNew) } label: { topLabel("Nytt synprov", "plus") }
            .buttonStyle(MainButtonStyle(module: m)).keyboardShortcut("n", modifiers: .command).accessibilityIdentifier("ogon-new-test")
        let note = Button { sheet = .problem(existing: nil, person: store.personForNew) } label: {
            topLabel("Ny anteckning", "square.and.pencil").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("ogon-new-note")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; note } }
            else { HStack(spacing: 8) { add; note }.fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 8) {
                SmallButton(word: "Nya glasögon", module: m, symbol: "eyeglasses") { sheet = .glasses(existing: nil, person: store.personForNew) }.accessibilityIdentifier("ogon-new-glasses")
                SmallButton(word: "Skärmdag", module: m, symbol: "display") { sheet = .screen(existing: nil, person: store.personForNew) }.accessibilityIdentifier("ogon-new-screen")
                Spacer(minLength: 0)
            }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Senaste synprov

    private func latestCard(_ p: Person) -> some View {
        let t = EyeRules.tests(store.data, person: p.id, own: false).first ?? EyeRules.tests(store.data, person: p.id).first
        let change = EyeRules.sinceFirst(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "eye", title: titled("Senaste synprov", p), trailing: t.map { Day.shown($0.day) } ?? "", titleID: "ogon-last-\(p.id)") {
            VStack(alignment: .leading, spacing: 8) {
                if let t {
                    if t.isOwn { MarkEgenSynkoll() }
                    if !t.place.isEmpty { Text(verbatim: t.place).font(.footnote).foregroundStyle(.secondary) }
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 10) { eyeColumn("Vänster", t, left: true, id: "ogon-left-\(p.id)"); eyeColumn("Höger", t, left: false, id: "ogon-right-\(p.id)") }
                    } else {
                        HStack(alignment: .top, spacing: 12) { eyeColumn("Vänster", t, left: true, id: "ogon-left-\(p.id)"); eyeColumn("Höger", t, left: false, id: "ogon-right-\(p.id)") }
                    }
                    if let a = EyeRules.dioptre(t.addition) { Text(verbatim: "Läsdel: \(a)").font(.subheadline).accessibilityIdentifier("ogon-addition-\(p.id)") }
                    if !t.note.isEmpty { Text(verbatim: t.note).font(.footnote).foregroundStyle(.secondary) }
                    if !change.isEmpty {
                        Divider()
                        Text("Ändring sedan första provet").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                        ForEach(Array(change.enumerated()), id: \.offset) { i, line in
                            Text(verbatim: line).font(.footnote).accessibilityIdentifier("ogon-change-\(p.id)-\(i)")
                        }
                    }
                } else {
                    Text("Inget synprov inskrivet än. Skriv av siffrorna från receptet när du har ett.").font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("ogon-empty-\(p.id)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    /// One eye: a small eye mark and the word, then plain figures. Same mark and colour for both columns, no chart.
    private func eyeColumn(_ title: String, _ t: EyeTest, left: Bool, id: String) -> some View {
        let sphere = left ? t.sphereLeft : t.sphereRight, cyl = left ? t.cylLeft : t.cylRight, axis = left ? t.axisLeft : t.axisRight
        let visus = left ? t.visusLeft : t.visusRight, pressure = left ? t.pressureLeft : t.pressureRight
        return VStack(alignment: .leading, spacing: 3) {
            Label { Text(title).font(.subheadline.weight(.semibold)) } icon: { Image(systemName: "eye").foregroundStyle(m.ink(scheme)) }
            Text(verbatim: EyeRules.prescription(sphere: sphere, cyl: cyl, axis: axis)).font(.subheadline).monospacedDigit()
            Text(verbatim: visus >= 0 ? "Synskärpa \(Sv.text(visus, decimals: 2))" + (t.corrected ? " med glasögon" : " utan glasögon") : "Synskärpa ej mätt")
                .font(.footnote).foregroundStyle(.secondary)
            Text(verbatim: pressure >= 0 ? "Ögontryck \(pressure) mmHg" : "Ögontryck ej mätt").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: Alla synprov

    private func allTestsCard(_ p: Person) -> some View {
        let list = EyeRules.tests(store.data, person: p.id, own: false) + EyeRules.tests(store.data, person: p.id, own: true)
        return VaccinCard(module: m, symbol: "list.bullet", title: titled("Alla synprov", p), titleID: "ogon-all-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga synprov inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { t in
                    CardLine {
                        HStack(alignment: .center, spacing: 6) {
                            Button { sheet = .test(existing: t, person: p.id) } label: {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(verbatim: Day.shown(t.day) + (t.place.isEmpty ? "" : " · " + t.place)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                            if t.isOwn { MarkEgenSynkoll() }
                                        }
                                        if t.isOwn {
                                            let v = EyeRules.visusLine(t)
                                            Text(verbatim: v.isEmpty ? "Synskärpa " + ownVisus(t) : v).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                            Text(EyeRules.ownCheckNote).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                        } else {
                                            Text(verbatim: EyeRules.prescriptionLine(t)).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("ogon-test-\(t.id)")
                            if !t.paperID.isEmpty { PaperLink(paperID: t.paperID) }
                        }
                    }
                }
                HStack { SmallButton(word: "Nytt synprov", module: m, symbol: "plus") { sheet = .test(existing: nil, person: p.id) }.accessibilityIdentifier("ogon-add-test-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    private func ownVisus(_ t: EyeTest) -> String {
        var p: [String] = []
        if t.visusLeft >= 0 { p.append("vänster \(Sv.text(t.visusLeft, decimals: 2))") }
        if t.visusRight >= 0 { p.append("höger \(Sv.text(t.visusRight, decimals: 2))") }
        return p.isEmpty ? "ej mätt" : p.joined(separator: ", ")
    }

    // MARK: Glasögon och linser

    private func glassesCard(_ p: Person, today: String) -> some View {
        let list = EyeRules.glasses(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "eyeglasses", title: titled("Glasögon och linser", p), titleID: "ogon-glasses-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga glasögon eller linser inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { g in
                    CardLine {
                        VStack(alignment: .leading, spacing: 4) {
                            Button { sheet = .glasses(existing: g, person: p.id) } label: {
                                HStack(spacing: 8) {
                                    Text(verbatim: EyeRules.glassesLine(g)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("ogon-glasses-row-\(g.id)")
                            // A plain grey note: never an alarm, never amber.
                            if let w = EyeRules.replaceNote(g, today: today) {
                                Text(verbatim: w).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("ogon-replace-\(g.id)")
                            }
                            ForEach(Array(g.care.enumerated()).reversed(), id: \.offset) { i, c in
                                Button { sheet = .care(glasses: g.id, index: i) } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(m.ink(scheme)).accessibilityHidden(true)
                                        Text(verbatim: EyeRules.careLine(c)).font(.footnote).multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: 32).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("ogon-care-\(g.id)-\(i)")
                            }
                            HStack { SmallButton(word: "Ny skötsel", module: m, symbol: "plus") { sheet = .care(glasses: g.id, index: nil) }.accessibilityIdentifier("ogon-add-care-\(g.id)"); Spacer(minLength: 0) }
                        }
                    }
                }
                HStack { SmallButton(word: "Nya glasögon", module: m, symbol: "plus") { sheet = .glasses(existing: nil, person: p.id) }.accessibilityIdentifier("ogon-add-glasses-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Ögonbesvär

    private func problemCard(_ p: Person) -> some View {
        let list = EyeRules.problems(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "eye.trianglebadge.exclamationmark", title: titled("Ögonbesvär", p), titleID: "ogon-problems-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga ögonbesvär inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { x in
                    CardLine {
                        Button { sheet = .problem(existing: x, person: p.id) } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: EyeRules.problemLine(x)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("ogon-problem-\(x.id)")
                    }
                }
                HStack { SmallButton(word: "Ny anteckning", module: m, symbol: "plus") { sheet = .problem(existing: nil, person: p.id) }.accessibilityIdentifier("ogon-add-problem-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Skärm och vila

    private func screenCard(_ p: Person, today: String) -> some View {
        let list = EyeRules.screens(store.data, person: p.id)
        let summary = EyeRules.screenSummary(store.data, person: p.id, today: today)
        return VaccinCard(module: m, symbol: "display", title: titled("Skärm och vila", p), titleID: "ogon-screens-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga skärmdagar inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                if !summary.isEmpty {
                    Text(verbatim: summary).font(.subheadline.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 8).accessibilityIdentifier("ogon-screen-summary-\(p.id)")
                }
                Text(EyeRules.restTip).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityIdentifier("ogon-rest-tip-\(p.id)")
                ForEach(list) { x in
                    CardLine {
                        Button { sheet = .screen(existing: x, person: p.id) } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: EyeRules.screenLine(x)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("ogon-screen-row-\(x.id)")
                    }
                }
                HStack { SmallButton(word: "Skärmdag", module: m, symbol: "plus") { sheet = .screen(existing: nil, person: p.id) }.accessibilityIdentifier("ogon-add-screen-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Egen synkoll

    private func sightCard(_ people: [Person]) -> some View {
        VaccinCard(module: m, symbol: "textformat.size", title: "Egen synkoll", titleID: "ogon-sight-card") {
            VStack(alignment: .leading, spacing: 8) {
                Text(EyeRules.ownCheckNote).font(.footnote).foregroundStyle(.secondary)
                ForEach(people) { p in
                    HStack {
                        SmallButton(word: store.showsBoth ? "Egen synkoll · " + store.name(of: p.id) : "Egen synkoll", module: m, symbol: "textformat.size") { sheet = .sight(p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "ogon-sight-open-\(p.id)" : "ogon-sight-open")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    // MARK: Visa för optikern

    private func doctorCard(_ people: [Person]) -> some View {
        VaccinCard(module: m, symbol: "person.text.rectangle", title: "För optikern", titleID: "ogon-doctor-card") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Synprov med förändring över tid, glasögon, ögonbesvär och skärmtid på en sida.").font(.footnote).foregroundStyle(.secondary)
                ForEach(people) { p in
                    HStack {
                        SmallButton(word: store.showsBoth ? "Visa för optikern · " + store.name(of: p.id) : "Visa för optikern", module: m, symbol: "person.text.rectangle") { sheet = .doctor(p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "ogon-doctor-open-\(p.id)" : "ogon-doctor-open")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }
}

/// The mark "Egen synkoll": the app's own rough check, not an optician's test. A word with a symbol, in the part's colour, never red.
struct MarkEgenSynkoll: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Label("Egen synkoll", systemImage: "textformat.size").font(.caption.weight(.semibold)).foregroundStyle(Modules.module("ogon").ink(scheme))
            .padding(.horizontal, 6).padding(.vertical, 1)
            .overlay(Capsule().strokeBorder(Modules.module("ogon").ink(scheme)))
            .accessibilityIdentifier("ogon-owncheck-mark")
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum OgonPageSheet: Identifiable {
    case test(existing: EyeTest?, person: String)
    case glasses(existing: Glasses?, person: String)
    case care(glasses: String, index: Int?)
    case problem(existing: EyeProblem?, person: String)
    case screen(existing: ScreenNote?, person: String)
    case sight(String)
    case doctor(String)
    var id: String {
        switch self {
        case .test(let e, let p): return "test-\(e?.id ?? "new")-\(p)"
        case .glasses(let e, let p): return "glasses-\(e?.id ?? "new")-\(p)"
        case .care(let g, let i): return "care-\(g)-\(i.map(String.init) ?? "new")"
        case .problem(let e, let p): return "problem-\(e?.id ?? "new")-\(p)"
        case .screen(let e, let p): return "screen-\(e?.id ?? "new")-\(p)"
        case .sight(let p): return "sight-\(p)"
        case .doctor(let p): return "doctor-\(p)"
        }
    }
}

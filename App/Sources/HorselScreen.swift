import SwiftUI
import HealthCore

/// Hörsel (1.4): the clinic's hearing tests as an audiogram, the app's own rough tone check, hearing aids with their care,
/// tinnitus and other ear problems, loud days, and a page for the audiologist. 🚨 Plain and calm: figures only, no score,
/// nothing red or amber, no "bör". A worse test has no colour of its own.
/// Top to bottom: three tiles, the main pair "Nytt hörseltest" + "Ny anteckning", "Senaste hörseltest" (audiogram), "Alla hörseltest",
/// "Hörapparater", "Tinnitus och öronbesvär", "Buller och hörselskydd", "Egen tonkoll", "Visa för audionomen", the footer.
/// Mac wide: audiogram + tests left, the rest in the side column.
struct HorselScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: HorselPageSheet?
    @State private var width: CGFloat = 390
    private let m = Modules.module("horsel")

    private var macWide: Bool { MacColumns<EmptyView, EmptyView>.sideBySide(width) }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func titled(_ t: String, _ p: Person) -> String { store.showsBoth ? t + " · " + store.name(of: p.id) : t }

    var body: some View {
        let d = store.data
        let today = Day.today
        let people = shownPeople
        let tests = people.map { HearingRules.tests(d, person: $0.id).count }.reduce(0, +)
        let aids = people.map { HearingRules.aids(d, person: $0.id, on: true).count }.reduce(0, +)
        let ears = people.map { HearingRules.problems(d, person: $0.id).count }.reduce(0, +)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(tests: tests, aids: aids, ears: ears)
                MacColumns(sideWidth: 340) {
                    ForEach(people) { latestCard($0) }
                    ForEach(people) { allTestsCard($0) }
                    if !macWide { rest(people, today: today) }
                } side: {
                    if macWide { rest(people, today: today) }
                }
                Text(HearingRules.footer).font(.footnote).foregroundStyle(.secondary).padding(.top, 4).accessibilityIdentifier("horsel-footer")
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .pictureScroll()
        .navigationTitle("Hörsel")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("horsel-screen")
    }

    @ViewBuilder private func rest(_ people: [Person], today: String) -> some View {
        ForEach(people) { aidCard($0, today: today) }
        ForEach(people) { earCard($0) }
        ForEach(people) { noiseCard($0, today: today) }
        toneCard(people)
        doctorCard(people)
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: HorselPageSheet) -> some View {
        switch s {
        case .test(let e, let p): HearingTestForm(existing: e, personID: p)
        case .aid(let e, let p): HearingAidForm(existing: e, personID: p)
        case .care(let a, let i): HearingCareForm(aidID: a, index: i)
        case .ear(let e, let p): EarProblemForm(existing: e, personID: p)
        case .noise(let e, let p): NoiseForm(existing: e, personID: p)
        case .tone(let p): ToneCheckSheet(personID: p).macSheetFrame(minWidth: 520, minHeight: 560)
        case .doctor(let p): HorselDoctorView(personID: p)
        }
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(tests: Int, aids: Int, ears: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(tests)", word: "hörseltest", id: "horsel-tile-tests")
            VaccinTile(value: "\(aids)", word: aids == 1 ? "hörapparat i bruk" : "hörapparater i bruk", id: "horsel-tile-aids")
            VaccinTile(value: "\(ears)", word: "öronbesvär", id: "horsel-tile-ears")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .test(existing: nil, person: store.personForNew) } label: { topLabel("Nytt hörseltest", "plus") }
            .buttonStyle(MainButtonStyle(module: m)).keyboardShortcut("n", modifiers: .command).accessibilityIdentifier("horsel-new-test")
        let note = Button { sheet = .ear(existing: nil, person: store.personForNew) } label: {
            topLabel("Ny anteckning", "square.and.pencil").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("horsel-new-note")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; note } }
            else { HStack(spacing: 8) { add; note }.fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 8) {
                SmallButton(word: "Ny hörapparat", module: m, symbol: "ear") { sheet = .aid(existing: nil, person: store.personForNew) }.accessibilityIdentifier("horsel-new-aid")
                SmallButton(word: "Hög ljudnivå", module: m, symbol: "speaker.wave.3") { sheet = .noise(existing: nil, person: store.personForNew) }.accessibilityIdentifier("horsel-new-noise")
                Spacer(minLength: 0)
            }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Senaste hörseltest (audiogram)

    private func latestCard(_ p: Person) -> some View {
        let clinic = HearingRules.tests(store.data, person: p.id, own: false)
        let t = clinic.first ?? HearingRules.tests(store.data, person: p.id).first
        let change = HearingRules.sinceFirst(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "ear", title: titled("Senaste hörseltest", p), trailing: t.map { Day.shown($0.day) } ?? "", titleID: "horsel-last-\(p.id)") {
            VStack(alignment: .leading, spacing: 8) {
                if let t {
                    if t.isOwn { MarkOwnCheck() }
                    if !t.place.isEmpty { Text(verbatim: t.place).font(.footnote).foregroundStyle(.secondary) }
                    Audiogram(test: t, module: m).accessibilityIdentifier("horsel-audiogram-\(p.id)")
                    audiogramLegend
                    earBlock("Vänster öra", t.left, id: "horsel-left-\(p.id)")
                    earBlock("Höger öra", t.right, id: "horsel-right-\(p.id)")
                    let speech = HearingRules.speechLine(t)
                    if !speech.isEmpty { Text(verbatim: speech).font(.subheadline).accessibilityIdentifier("horsel-speech-\(p.id)") }
                    if !change.isEmpty {
                        Divider()
                        Text("Ändring sedan första testet").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                        ForEach(Array(change.enumerated()), id: \.offset) { i, line in
                            Text(verbatim: line).font(.footnote).accessibilityIdentifier("horsel-change-\(p.id)-\(i)")
                        }
                    }
                } else {
                    Text("Inget hörseltest inskrivet än. Skriv av siffrorna från audiogrammet när du har ett.").font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("horsel-empty-\(p.id)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    private var audiogramLegend: some View {
        HStack(spacing: 14) {
            Label { Text("Vänster öra") } icon: { Image(systemName: "xmark") }.foregroundStyle(m.ink(scheme))
            Label { Text("Höger öra") } icon: { Image(systemName: "circle") }.foregroundStyle(Audiogram.rightColor(scheme))
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .accessibilityElement(children: .ignore).accessibilityLabel("Vänster öra är kryss, höger öra är ring")
    }

    private func earBlock(_ title: String, _ v: [Int], id: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: title + ": " + HearingRules.averageLine(v)).font(.subheadline.weight(.semibold)).accessibilityIdentifier(id)
            let line = HearingRules.valueLine(v)
            if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(.secondary).monospacedDigit() }
        }
    }

    // MARK: Alla hörseltest

    private func allTestsCard(_ p: Person) -> some View {
        let clinic = HearingRules.tests(store.data, person: p.id, own: false)
        let own = HearingRules.tests(store.data, person: p.id, own: true)
        let list = clinic + own
        return VaccinCard(module: m, symbol: "list.bullet", title: titled("Alla hörseltest", p), titleID: "horsel-all-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga hörseltest inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { t in
                    CardLine {
                        HStack(alignment: .center, spacing: 6) {
                            Button { sheet = .test(existing: t, person: p.id) } label: {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(verbatim: Day.shown(t.day) + (t.place.isEmpty ? "" : " · " + t.place)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                            if t.isOwn { MarkOwnCheck() }
                                        }
                                        Text(verbatim: "Vänster " + HearingRules.averageLine(t.left)).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                        Text(verbatim: "Höger " + HearingRules.averageLine(t.right)).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                        if t.isOwn { Text(HearingRules.ownCheckNote).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("horsel-test-\(t.id)")
                            if !t.paperID.isEmpty { PaperLink(paperID: t.paperID) }
                        }
                    }
                }
                HStack { SmallButton(word: "Nytt hörseltest", module: m, symbol: "plus") { sheet = .test(existing: nil, person: p.id) }.accessibilityIdentifier("horsel-add-test-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Hörapparater

    private func aidCard(_ p: Person, today: String) -> some View {
        let list = HearingRules.aids(store.data, person: p.id)
        return VaccinCard(module: m, symbol: "ear", title: titled("Hörapparater", p), titleID: "horsel-aids-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga hörapparater inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                ForEach(list) { a in
                    CardLine {
                        VStack(alignment: .leading, spacing: 4) {
                            Button { sheet = .aid(existing: a, person: p.id) } label: {
                                HStack(spacing: 8) {
                                    Text(verbatim: HearingRules.aidLine(a)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("horsel-aid-\(a.id)")
                            // A plain grey note: never an alarm, never amber.
                            if let w = HearingRules.warrantyNote(a, today: today) {
                                Text(verbatim: w).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("horsel-warranty-\(a.id)")
                            }
                            ForEach(Array(a.care.enumerated()).reversed(), id: \.offset) { i, c in
                                Button { sheet = .care(aid: a.id, index: i) } label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(m.ink(scheme)).accessibilityHidden(true)
                                        Text(verbatim: HearingRules.careLine(c)).font(.footnote).multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: 32).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("horsel-care-\(a.id)-\(i)")
                            }
                            HStack { SmallButton(word: "Ny skötsel", module: m, symbol: "plus") { sheet = .care(aid: a.id, index: nil) }.accessibilityIdentifier("horsel-add-care-\(a.id)"); Spacer(minLength: 0) }
                        }
                    }
                }
                HStack { SmallButton(word: "Ny hörapparat", module: m, symbol: "plus") { sheet = .aid(existing: nil, person: p.id) }.accessibilityIdentifier("horsel-add-aid-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Tinnitus och öronbesvär

    private func earCard(_ p: Person) -> some View {
        let list = HearingRules.problems(store.data, person: p.id)
        let tinnitus = list.filter { $0.kind == "tinnitus" && $0.strength >= 0 }.sorted { $0.day < $1.day }
        return VaccinCard(module: m, symbol: "waveform", title: titled("Tinnitus och öronbesvär", p), titleID: "horsel-ear-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga öronbesvär inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                if tinnitus.count >= 3 {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "Tinnitus, hur starkt du skrev att det var (0–10)").font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme))
                        StrengthChart(points: tinnitus.map { ($0.day, $0.strength) }, module: m).accessibilityIdentifier("horsel-tinnitus-chart-\(p.id)")
                    }
                    .padding(12)
                    Divider()
                }
                ForEach(list) { x in
                    CardLine {
                        Button { sheet = .ear(existing: x, person: p.id) } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: HearingRules.problemLine(x)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("horsel-ear-\(x.id)")
                    }
                }
                HStack { SmallButton(word: "Ny anteckning", module: m, symbol: "plus") { sheet = .ear(existing: nil, person: p.id) }.accessibilityIdentifier("horsel-add-ear-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Buller och hörselskydd

    private func noiseCard(_ p: Person, today: String) -> some View {
        let list = HearingRules.noise(store.data, person: p.id)
        let summary = HearingRules.noiseSummary(store.data, person: p.id, today: today)
        return VaccinCard(module: m, symbol: "speaker.wave.3", title: titled("Buller och hörselskydd", p), titleID: "horsel-noise-\(p.id)") {
            VStack(alignment: .leading, spacing: 0) {
                if list.isEmpty { Text("Inga höga dagar inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(12) }
                if !summary.isEmpty {
                    Text(verbatim: summary).font(.subheadline.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 8).accessibilityIdentifier("horsel-noise-summary-\(p.id)")
                }
                ForEach(list) { x in
                    CardLine {
                        Button { sheet = .noise(existing: x, person: p.id) } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: HearingRules.noiseLine(x)).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("horsel-noise-\(x.id)")
                    }
                }
                HStack { SmallButton(word: "Hög ljudnivå", module: m, symbol: "plus") { sheet = .noise(existing: nil, person: p.id) }.accessibilityIdentifier("horsel-add-noise-\(p.id)"); Spacer(minLength: 0) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
    }

    // MARK: Egen tonkoll

    private func toneCard(_ people: [Person]) -> some View {
        VaccinCard(module: m, symbol: "headphones", title: "Egen tonkoll", titleID: "horsel-tone-card") {
            VStack(alignment: .leading, spacing: 8) {
                Text(HearingRules.ownCheckNote).font(.footnote).foregroundStyle(.secondary)
                #if os(macOS)
                Text("Tonkollen görs bäst på iPhone med hörlurar. Här på Macen kan du öppna den, men ljudet blir inte jämförbart.").font(.footnote).accessibilityIdentifier("horsel-tone-macnote")
                #endif
                ForEach(people) { p in
                    HStack {
                        SmallButton(word: toneWord(p), module: m, symbol: "headphones") { sheet = .tone(p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "horsel-tone-open-\(p.id)" : "horsel-tone-open")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }

    private func toneWord(_ p: Person) -> String {
        #if os(macOS)
        let base = "Egen tonkoll (hörlurar på iPhone)"
        #else
        let base = "Egen tonkoll"
        #endif
        return store.showsBoth ? base + " · " + store.name(of: p.id) : base
    }

    // MARK: Visa för audionomen

    private func doctorCard(_ people: [Person]) -> some View {
        VaccinCard(module: m, symbol: "person.text.rectangle", title: "För audionomen", titleID: "horsel-doctor-card") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Hörseltest med förändring över tid, hörapparater, öronbesvär och buller på en sida.").font(.footnote).foregroundStyle(.secondary)
                ForEach(people) { p in
                    HStack {
                        SmallButton(word: store.showsBoth ? "Visa för audionomen · " + store.name(of: p.id) : "Visa för audionomen", module: m, symbol: "person.text.rectangle") { sheet = .doctor(p.id) }
                            .accessibilityIdentifier(store.showsBoth ? "horsel-doctor-open-\(p.id)" : "horsel-doctor-open")
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
    }
}

/// The mark "Egen tonkoll": the app's own rough check, not a clinic test. A word with a symbol, in the part's colour, never red.
struct MarkOwnCheck: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Label("Egen tonkoll", systemImage: "headphones").font(.caption.weight(.semibold)).foregroundStyle(Modules.module("horsel").ink(scheme))
            .padding(.horizontal, 6).padding(.vertical, 1)
            .overlay(Capsule().strokeBorder(Modules.module("horsel").ink(scheme)))
            .accessibilityIdentifier("horsel-owncheck-mark")
    }
}

/// The audiogram: frequencies across (250 … 8 000 Hz), dB HL down with 0 near the top, left ear = ✕ in the part's colour,
/// right ear = ○ in a second, paler green. Dashed grid. A frequency that was not measured is a gap, never a zero.
struct Audiogram: View {
    let test: HearingTest
    let module: Module
    @Environment(\.colorScheme) private var scheme

    static func rightColor(_ s: ColorScheme) -> Color { s == .dark ? Color(red: 0.80, green: 0.93, blue: 0.82) : Color(red: 0.45, green: 0.70, blue: 0.50) }
    private let top = -10.0, bottom = 100.0

    var body: some View {
        let leftInk = module.ink(scheme), rightInk = Self.rightColor(scheme)
        let gridInk = Color.primary.opacity(0.25)
        Canvas { ctx, size in
            let padL: CGFloat = 34, padR: CGFloat = 10, padT: CGFloat = 8, padB: CGFloat = 22
            let w = size.width - padL - padR, h = size.height - padT - padB
            func x(_ i: Int) -> CGFloat { padL + w * (CGFloat(i) + 0.5) / 6 }
            func y(_ db: Double) -> CGFloat { padT + h * CGFloat((db - top) / (bottom - top)) }
            let dash = StrokeStyle(lineWidth: 0.7, dash: [3, 3])
            for db in stride(from: 0.0, through: 100.0, by: 20.0) {
                var p = Path(); p.move(to: CGPoint(x: padL, y: y(db))); p.addLine(to: CGPoint(x: padL + w, y: y(db)))
                ctx.stroke(p, with: .color(gridInk), style: dash)
                ctx.draw(Text(verbatim: String(Int(db))).font(.caption2).foregroundColor(.secondary), at: CGPoint(x: padL - 6, y: y(db)), anchor: .trailing)
            }
            for i in 0..<6 {
                var p = Path(); p.move(to: CGPoint(x: x(i), y: padT)); p.addLine(to: CGPoint(x: x(i), y: padT + h))
                ctx.stroke(p, with: .color(gridInk), style: dash)
                ctx.draw(Text(verbatim: HearingFrequencies.label[i]).font(.caption2).foregroundColor(.secondary), at: CGPoint(x: x(i), y: padT + h + 4), anchor: .top)
            }
            func series(_ v: [Int], _ ink: Color, cross: Bool) {
                let six = Array((v + Array(repeating: HearingTest.missing, count: 6)).prefix(6))
                var line = Path(); var pen = false
                for i in 0..<6 {
                    if six[i] == HearingTest.missing { pen = false; continue }
                    let pt = CGPoint(x: x(i), y: y(Double(six[i])))
                    if pen { line.addLine(to: pt) } else { line.move(to: pt); pen = true }
                }
                ctx.stroke(line, with: .color(ink), lineWidth: 1.6)
                for i in 0..<6 where six[i] != HearingTest.missing {
                    let pt = CGPoint(x: x(i), y: y(Double(six[i])))
                    var mark = Path()
                    if cross {
                        mark.move(to: CGPoint(x: pt.x - 5, y: pt.y - 5)); mark.addLine(to: CGPoint(x: pt.x + 5, y: pt.y + 5))
                        mark.move(to: CGPoint(x: pt.x + 5, y: pt.y - 5)); mark.addLine(to: CGPoint(x: pt.x - 5, y: pt.y + 5))
                    } else {
                        mark.addEllipse(in: CGRect(x: pt.x - 5, y: pt.y - 5, width: 10, height: 10))
                    }
                    ctx.stroke(mark, with: .color(ink), lineWidth: 2)
                }
            }
            series(test.right, rightInk, cross: false)
            series(test.left, leftInk, cross: true)
        }
        .frame(height: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Audiogram")
        .accessibilityValue("Vänster öra: " + (HearingRules.valueLine(test.left).isEmpty ? "ej mätt" : HearingRules.valueLine(test.left))
                            + ". Höger öra: " + (HearingRules.valueLine(test.right).isEmpty ? "ej mätt" : HearingRules.valueLine(test.right)))
    }
}

/// A plain 0–10 line over the days: only the notes the person gave a strength to. No band, no colour for high values.
struct StrengthChart: View {
    let points: [(String, Int)]
    let module: Module
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let ink = module.ink(scheme)
        Canvas { ctx, size in
            let padL: CGFloat = 22
            let w = size.width - padL - 6, h = size.height - 10
            func y(_ v: Int) -> CGFloat { 3 + h * CGFloat(10 - v) / 10 }
            let n = points.count
            func x(_ i: Int) -> CGFloat { n <= 1 ? padL + w / 2 : padL + w * CGFloat(i) / CGFloat(n - 1) }
            for v in [0, 5, 10] {
                var g = Path(); g.move(to: CGPoint(x: padL, y: y(v))); g.addLine(to: CGPoint(x: padL + w, y: y(v)))
                ctx.stroke(g, with: .color(Color.primary.opacity(0.25)), style: StrokeStyle(lineWidth: 0.7, dash: [3, 3]))
                ctx.draw(Text(verbatim: String(v)).font(.caption2).foregroundColor(.secondary), at: CGPoint(x: padL - 4, y: y(v)), anchor: .trailing)
            }
            var line = Path()
            for (i, p) in points.enumerated() { let pt = CGPoint(x: x(i), y: y(p.1)); if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) } }
            ctx.stroke(line, with: .color(ink), lineWidth: 1.6)
            for (i, p) in points.enumerated() {
                ctx.fill(Path(ellipseIn: CGRect(x: x(i) - 3, y: y(p.1) - 3, width: 6, height: 6)), with: .color(ink))
            }
        }
        .frame(height: 90)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tinnitus, styrka över tid")
        .accessibilityValue(points.map { "\(Day.shown($0.0)): \($0.1) av 10" }.joined(separator: ", "))
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum HorselPageSheet: Identifiable {
    case test(existing: HearingTest?, person: String)
    case aid(existing: HearingAid?, person: String)
    case care(aid: String, index: Int?)
    case ear(existing: EarProblem?, person: String)
    case noise(existing: NoiseNote?, person: String)
    case tone(String)
    case doctor(String)
    var id: String {
        switch self {
        case .test(let e, let p): return "test-\(e?.id ?? "new")-\(p)"
        case .aid(let e, let p): return "aid-\(e?.id ?? "new")-\(p)"
        case .care(let a, let i): return "care-\(a)-\(i.map(String.init) ?? "new")"
        case .ear(let e, let p): return "ear-\(e?.id ?? "new")-\(p)"
        case .noise(let e, let p): return "noise-\(e?.id ?? "new")-\(p)"
        case .tone(let p): return "tone-\(p)"
        case .doctor(let p): return "doctor-\(p)"
        }
    }
}

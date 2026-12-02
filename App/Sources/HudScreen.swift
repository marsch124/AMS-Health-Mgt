import SwiftUI
import HealthCore

/// Hud (1.1): moles and marks followed with photos over time, skin flare-ups, and the sun. Top to bottom: a due skin check,
/// three tiles, the two main buttons, the UV card, the body map, then cards for marks, flare-ups, sun, the skin doctor and the
/// ended marks. 🚨 The app informs: it shows photos and facts and never says a mark is safe or dangerous.
struct HudScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sheet: HudPageSheet?
    @State private var showEnded = false
    private let m = Modules.module("hud")

    private var filter: String { store.personFilter }
    private var shownPeople: [Person] { store.showsBoth ? store.data.livePeople : (store.activePerson.map { [$0] } ?? []) }
    private func who(_ id: String) -> String { store.showsBoth ? store.name(of: id) : "" }

    var body: some View {
        let d = store.data
        let followed = HudRules.followed(d, person: filter)
        let ongoing = HudRules.ongoing(d, person: filter)
        let flares = HudRules.flares(d, person: filter)
        let burns = HudRules.sunburns(d, person: filter)
        let screens = HudRules.sunscreens(d, person: filter)
        let ended = HudRules.ended(d, person: filter)
        let empty = followed.isEmpty && flares.isEmpty && burns.isEmpty && screens.isEmpty && ended.isEmpty
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(shownPeople) { p in checkCard(p) }
                topRow(marks: followed.count, flares: ongoing.count, burns: burnsThisYear(burns))
                UVCard()
                if empty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lägg till ditt första märke").font(.headline)
                        Text("Ta ett foto av ett födelsemärke eller en fläck och följ det över tid. Tryck på kroppen för att se märkena på ett ställe.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                    .accessibilityIdentifier("hud-empty")
                }
                ForEach(shownPeople) { p in
                    HudMapCard(person: p, title: store.showsBoth ? "Hudkarta · " + store.name(of: p.id) : "Hudkarta", open: { sheet = $0 })
                }
                if !followed.isEmpty { marksCard(followed) }
                if !flares.isEmpty { flaresCard(flares) }
                sunCard(burns: burns, screens: screens)
                doctorCard()
                if !ended.isEmpty { endedCard(ended) }
                Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
        }
        .pictureScroll()
        .navigationTitle("Hud")
        .sheet(item: $sheet) { sheetView($0) }
        .accessibilityIdentifier("hud-screen")
    }

    private func burnsThisYear(_ burns: [Sunburn]) -> Int {
        let year = String(Day.today.prefix(4))
        return burns.filter { $0.day.hasPrefix(year) }.count
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: HudPageSheet) -> some View {
        switch s {
        case .mark(let id): HudMarkView(markID: id)
        case .markForm(let existing, let person, let zone): SkinMarkForm(existing: existing, personID: person, zone: zone)
        case .flare(let existing, let person): SkinFlareForm(existing: existing, personID: person)
        case .burn(let existing, let person): SunburnForm(existing: existing, personID: person)
        case .sunscreen(let existing, let person): SunscreenForm(existing: existing, personID: person)
        case .skinType(let person): SkinTypeSheet(personID: person)
        case .doctor(let person): HudDoctorView(personID: person)
        }
    }

    // MARK: The skin check that is due

    @ViewBuilder private func checkCard(_ p: Person) -> some View {
        let due = HudRules.ownCheckDue(store.data, person: p.id)
        if !due.isEmpty && due <= Day.today {
            let list = HudRules.toPhotograph(store.data, person: p.id)
            let last = HudRules.lastOwnCheck(store.data, person: p.id)
            VStack(alignment: .leading, spacing: 8) {
                Label(store.showsBoth ? "Dags för hudkollen · " + store.name(of: p.id) : "Dags för hudkollen", systemImage: "hand.raised.fill")
                    .font(.headline).foregroundStyle(m.ink(scheme))
                Text(verbatim: "Senaste hudkollen: " + (last.isEmpty ? "ingen inskriven" : Day.shown(last)) + ". Den görs var tredje månad.")
                    .font(.subheadline).foregroundStyle(.secondary)
                if !list.isEmpty {
                    Text("Märken att fotografera").font(.footnote.weight(.semibold))
                    ForEach(list) { mk in
                        Button { sheet = .mark(mk.id) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "camera").foregroundStyle(m.ink(scheme)).accessibilityHidden(true)
                                Text(verbatim: mk.name).font(.subheadline)
                                Text(verbatim: "· " + HudRules.markLine(mk, store.data)).font(.footnote).foregroundStyle(.secondary)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 36).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("hud-check-mark-\(mk.id)")
                    }
                }
                Button { done(p) } label: { Label("Klar med hudkollen", systemImage: "checkmark.circle").frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("hud-check-done-\(p.id)")
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(m.ink(scheme).opacity(0.10), in: RoundedRectangle(cornerRadius: Look.corner))
            .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme).opacity(0.5)))
            .accessibilityIdentifier("hud-check-\(p.id)")
        }
    }

    private func done(_ p: Person) {
        var x = p
        x.skinCheckDay = Day.today
        store.put(x, in: \.people)
    }

    // MARK: Tiles and the two buttons

    @ViewBuilder private func topRow(marks: Int, flares: Int, burns: Int) -> some View {
        let tiles = ArendeTileRow {
            VaccinTile(value: "\(marks)", word: marks == 1 ? "märke följs" : "märken följs", id: "hud-tile-marks")
            VaccinTile(value: "\(flares)", word: "besvär pågår", id: "hud-tile-flares")
            VaccinTile(value: "\(burns)", word: "solbrännor i år", id: "hud-tile-burns")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { sheet = .markForm(existing: nil, person: store.personForNew, zone: nil) } label: { topLabel("Nytt märke", "plus") }
            .buttonStyle(MainButtonStyle(module: m)).keyboardShortcut("n", modifiers: .command).accessibilityIdentifier("hud-add-mark")
        let flare = Button { sheet = .flare(existing: nil, person: store.personForNew) } label: {
            topLabel("Nytt besvär", "waveform.path.ecg").foregroundStyle(m.ink(scheme))
                .overlay(RoundedRectangle(cornerRadius: Look.corner).strokeBorder(m.ink(scheme)))
                .contentShape(RoundedRectangle(cornerRadius: Look.corner))
        }
        .buttonStyle(.plain).accessibilityIdentifier("hud-add-flare")
        VStack(spacing: 8) {
            tiles
            if typeSize.isAccessibilitySize { VStack(spacing: 8) { add; flare } }
            else { HStack(spacing: 8) { add; flare }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func topLabel(_ word: String, _ symbol: String) -> some View {
        Label(word, systemImage: symbol).font(.headline).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
    }

    // MARK: Märken

    private func markRow(_ mk: SkinMark, id: String) -> some View {
        let first = HudRules.firstPhoto(mark: mk.id, store.data)
        let caption = HudRules.markLine(mk, store.data)
        return CardLine {
            Button { sheet = .mark(mk.id) } label: {
                HStack(alignment: .center, spacing: 10) {
                    Group {
                        if let first { HudPhotoView(photo: first, showDay: false) }
                        else { Image(systemName: "camera").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.primary.opacity(0.06)) }
                    }
                    .frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 8))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: mk.name.isEmpty ? "Märke" : mk.name).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                        Text(verbatim: [who(mk.meta.personID), HudRules.placeLine(mk)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        Text(verbatim: caption).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
                }
                .frame(minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier(id)
        }
    }

    private func marksCard(_ list: [SkinMark]) -> some View {
        VaccinCard(module: m, symbol: "circle.dotted", title: "Märken · \(list.count)", titleID: "hud-marks") {
            VStack(spacing: 0) { ForEach(list) { markRow($0, id: "hud-mark-\($0.id)") } }
        }
    }

    // MARK: Besvär

    private func flaresCard(_ list: [SkinFlare]) -> some View {
        let ongoing = list.filter { HudRules.isOngoing($0) }, past = list.filter { !HudRules.isOngoing($0) }
        return VaccinCard(module: m, symbol: "waveform.path.ecg", title: "Besvär · \(list.count)", titleID: "hud-flares") {
            VStack(spacing: 0) {
                ForEach(ongoing + past) { f in
                    let first = HudRules.photos(flare: f.id, store.data).first
                    let used = HudRules.usedLine(f, store.data)
                    CardLine {
                        Button { sheet = .flare(existing: f, person: f.meta.personID) } label: {
                            HStack(alignment: .center, spacing: 10) {
                                if let first { HudPhotoView(photo: first, showDay: false).frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 8)) }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(verbatim: HudRules.flareLine(f)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                    Text(verbatim: [who(f.meta.personID), f.zones.isEmpty ? "" : BodyZone.words(f.zones)].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                    if !used.isEmpty { Text(verbatim: "Använt: " + used).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("hud-flare-\(f.id)")
                    }
                }
                let counts = HudRules.triggerCounts(store.data, person: filter)
                if !counts.isEmpty {
                    Text(verbatim: "Det du själv kryssat i som möjlig orsak: " + counts.prefix(4).map { "\(SkinTrigger.word($0.key)) \($0.count)" }.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6)
                        .accessibilityIdentifier("hud-trigger-counts")
                }
            }
        }
    }

    // MARK: Sol

    private func sunCard(burns: [Sunburn], screens: [Sunscreen]) -> some View {
        VaccinCard(module: m, symbol: "sun.max", title: "Sol", titleID: "hud-sun") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(shownPeople) { p in
                    CardLine {
                        AdaptiveRow(spacing: 8) {
                            Text(verbatim: (store.showsBoth ? store.name(of: p.id) + " · " : "") + HudRules.skinTypeWord(p.skinType)).font(.subheadline)
                            Spacer(minLength: 4)
                            SmallButton(word: "Ändra", module: m, symbol: "pencil") { sheet = .skinType(p.id) }.accessibilityIdentifier("hud-skintype-edit-\(p.id)")
                        }
                    }
                }
                subhead("Solbrännor")
                if burns.isEmpty { Text("Inga solbrännor inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6) }
                ForEach(burns) { b in
                    CardLine {
                        Button { sheet = .burn(existing: b, person: b.meta.personID) } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(alignment: .firstTextBaseline, spacing: 8) { DayText(day: b.day); Text(verbatim: BurnLevel.word(b.level)).font(.subheadline.weight(.semibold)) }
                                let l = [who(b.meta.personID), b.zones.isEmpty ? "" : BodyZone.words(b.zones), b.place].filter { !$0.isEmpty }.joined(separator: " · ")
                                if !l.isEmpty { Text(verbatim: l).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("hud-burn-\(b.id)")
                    }
                }
                actionRow { SmallButton(word: "Ny solbränna", module: m, symbol: "plus") { sheet = .burn(existing: nil, person: store.personForNew) }.accessibilityIdentifier("hud-add-burn") }
                subhead("Solskydd")
                if screens.isEmpty { Text("Inga solskydd inskrivna.").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6) }
                ForEach(screens) { s in
                    CardLine {
                        Button { sheet = .sunscreen(existing: s, person: s.meta.personID) } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: s.brand.isEmpty ? "Solskydd" : s.brand).font(.subheadline.weight(.semibold))
                                Text(verbatim: [s.meta.personID.isEmpty ? "" : who(s.meta.personID), HudRules.sunscreenLine(s)].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("hud-sunscreen-\(s.id)")
                    }
                }
                actionRow { SmallButton(word: "Nytt solskydd", module: m, symbol: "plus") { sheet = .sunscreen(existing: nil, person: "") }.accessibilityIdentifier("hud-add-sunscreen") }
            }
        }
    }

    private func subhead(_ word: String) -> some View {
        Text(word).font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme)).padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
    }
    private func actionRow<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        HStack { c(); Spacer(minLength: 0) }.padding(.horizontal, 12).padding(.vertical, 8)
    }

    // MARK: Hudläkare

    private func doctorCard() -> some View {
        VaccinCard(module: m, symbol: "stethoscope", title: "Hudläkare", titleID: "hud-doctor-card") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(shownPeople) { p in
                    let last = HudRules.doctorVisits(store.data, person: p.id).first { $0.day <= Day.today && $0.status != "bokad" && $0.status != "planerad" }
                    let booked = HudRules.bookedDoctor(store.data, person: p.id)
                    let due = HudRules.doctorDue(store.data, person: p.id)
                    CardLine {
                        VStack(alignment: .leading, spacing: 4) {
                            if store.showsBoth { Text(verbatim: store.name(of: p.id)).font(.subheadline.weight(.semibold)) }
                            Text(verbatim: "Senaste besök: " + (last.map { Day.shown($0.day) } ?? "inget inskrivet")).font(.subheadline)
                            if let booked { Text(verbatim: "Bokat besök: " + Day.shown(booked.day)).font(.subheadline) }
                            else if !due.isEmpty { Text(verbatim: "Nästa kontroll, en gång om året: " + Day.shown(due)).font(.subheadline) }
                            HStack {
                                SmallButton(word: store.showsBoth ? "Visa för hudläkaren · " + store.name(of: p.id) : "Visa för hudläkaren", module: m, symbol: "person.text.rectangle") { sheet = .doctor(p.id) }
                                    .accessibilityIdentifier(store.showsBoth ? "hud-doctor-open-\(p.id)" : "hud-doctor-open")
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Avslutade märken

    private func endedCard(_ list: [SkinMark]) -> some View {
        VStack(spacing: 0) {
            Button { withAnimation { showEnded.toggle() } } label: {
                HStack(spacing: 6) {
                    Label("Avslutade märken · \(list.count)", systemImage: "archivebox").font(.subheadline.weight(.semibold)).foregroundStyle(m.ink(scheme))
                    Spacer(minLength: 8)
                    Image(systemName: showEnded ? "chevron.up" : "chevron.down").font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12).padding(.vertical, 10).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("hud-ended")
            if showEnded {
                Divider()
                ForEach(list) { mk in markRow(mk, id: "hud-ended-\(mk.id)") }
            }
        }
        .vaccinCardLook()
    }
}

/// What a sheet of this page shows. One `sheet(item:)` for all of them.
enum HudPageSheet: Identifiable {
    case mark(String)
    case markForm(existing: SkinMark?, person: String, zone: String?)
    case flare(existing: SkinFlare?, person: String)
    case burn(existing: Sunburn?, person: String)
    case sunscreen(existing: Sunscreen?, person: String)
    case skinType(String)
    case doctor(String)
    var id: String {
        switch self {
        case .mark(let i): return "mark-\(i)"
        case .markForm(let e, let p, let z): return "markform-\(e?.id ?? "new")-\(p)-\(z ?? "")"
        case .flare(let e, let p): return "flare-\(e?.id ?? "new")-\(p)"
        case .burn(let e, let p): return "burn-\(e?.id ?? "new")-\(p)"
        case .sunscreen(let e, let p): return "sunscreen-\(e?.id ?? "new")-\(p)"
        case .skinType(let p): return "skintype-\(p)"
        case .doctor(let p): return "doctor-\(p)"
        }
    }
}

/// The card "Hudkarta" of ONE person: the map and the marks of the zone that was tapped. On the Mac the map stands on the
/// left and the picked zone on the right; on the iPhone the zone is listed under the map.
struct HudMapCard: View {
    let person: Person
    let title: String
    let open: (HudPageSheet) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var selected: String?
    @State private var view = "framsida"
    private let m = Modules.module("hud")

    init(person: Person, title: String, open: @escaping (HudPageSheet) -> Void) {
        self.person = person; self.title = title; self.open = open
        // For screen tests and pictures: "-zone:skuldra-v" starts with that zone picked.
        var start: String?
        if RunMode.isUITest, let z = RunMode.value("zone"), BodyZone.of(z) != nil { start = z }
        _selected = State(initialValue: start)
    }

    var body: some View {
        let zones = HudRules.map(store.data, person: person.id)
        VaccinCard(module: m, symbol: "figure.stand", title: title, trailing: HudRules.mapLine(zones), titleID: "hud-map-title") {
            Group {
                #if os(macOS)
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        HudKartaView(zones: zones, selected: $selected, selectedView: $view)
                        hint
                    }
                    .frame(width: 360)
                    VStack(alignment: .leading, spacing: 6) {
                        if let key = selected, BodyZone.of(key) != nil { zoneBlock(key, divider: false) }
                        else {
                            Text("Inget ställe valt").font(.headline).foregroundStyle(.secondary)
                            Text("Klicka på ett ställe på kroppen till vänster. Här visas märkena och besvären på just det stället.")
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                #else
                VStack(alignment: .leading, spacing: 8) {
                    HudKartaView(zones: zones, selected: $selected, selectedView: $view)
                    hint
                    if let key = selected, BodyZone.of(key) != nil { zoneBlock(key) }
                }
                #endif
            }
            .padding(12)
        }
    }

    private var hint: some View {
        Text("Tryck på ett ställe för att se dess märken.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("hud-map-hint")
    }

    private func zoneBlock(_ key: String, divider: Bool = true) -> some View {
        let marks = HudRules.marks(zone: key, store.data, person: person.id)
        let flares = HudRules.ongoing(store.data, person: person.id).filter { $0.zones.contains(key) }
        return VStack(alignment: .leading, spacing: 6) {
            if divider { Divider() }
            AdaptiveRow(spacing: 8) {
                Text(verbatim: BodyZone.word(key)).font(.headline).foregroundStyle(m.ink(scheme)).accessibilityIdentifier("hud-zone-title")
                Text(verbatim: marks.isEmpty ? "Inga märken här" : marks.count == 1 ? "1 märke" : "\(marks.count) märken").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(marks) { mk in
                Button { open(.mark(mk.id)) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: mk.name.isEmpty ? "Märke" : mk.name).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                        Text(verbatim: HudRules.markLine(mk, store.data)).font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("hud-zone-mark-\(mk.id)")
            }
            ForEach(flares) { f in
                Button { open(.flare(existing: f, person: person.id)) } label: {
                    Text(verbatim: "Besvär nu: " + HudRules.flareLine(f)).font(.subheadline).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("hud-zone-flare-\(f.id)")
            }
            SmallButton(word: "Nytt märke här", module: m, symbol: "plus") { open(.markForm(existing: nil, person: person.id, zone: key)) }
                .accessibilityIdentifier("hud-zone-add")
        }
    }
}

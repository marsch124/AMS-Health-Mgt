import SwiftUI
import HealthCore

/// Look 2, "Flikar": one column of slim colour bands, like the index tabs of a record folder.
/// iPhone: the bands are the first screen. iPad and Mac: the bands are the sidebar, the part opens beside it.
struct MainView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.horizontalSizeClass) private var width
    @State private var open: String? = MainView.startKey
    /// A NavigationPath, not [String]: the screens inside push their own value types (BlodRoute, TrendTarget), and a typed
    /// [String] path silently ignores those taps on the iPhone (a blood value could not be opened).
    @State private var path = NavigationPath(MainView.startKey.map { [$0] } ?? [])
    @State private var showSettings = false
    @State private var showImport = false
    @State private var showKeys = (PictureArgs.show == "keys")
    /// A file opened into the app waits for the answer to "Kvitto eller dokument?".
    @State private var askFile: URL?
    @State private var pictureSheet: PictureTarget? = PictureArgs.show.flatMap { PictureArgs.sheetKeys.contains($0) ? PictureTarget(id: $0) : nil }

    /// "-open:" part, or a deeper screen from "-show:" (test-only).
    private static var startKey: String? {
        if let s = PictureArgs.show, !PictureArgs.sheetKeys.contains(s) { return "pic:" + s }
        return RunMode.openKey
    }

    var body: some View {
        Group {
            if width == .compact {
                NavigationStack(path: $path) {
                    Bands(open: Binding(get: { nil }, set: { if let k = $0 { path = NavigationPath([k]) } }), showSettings: $showSettings, showImport: $showImport)
                        .navigationDestination(for: String.self) { PartScreen(key: $0) }
                }
            } else {
                NavigationSplitView {
                    Bands(beside: true, open: $open, showSettings: $showSettings, showImport: $showImport)
                        .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 420)
                } detail: {
                    NavigationStack { PartScreen(key: open ?? "vaccin") }.id(open ?? "vaccin")
                }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showImport) { ImportTray() }
        .sheet(isPresented: $showKeys) { AllKeysSheet(isShown: $showKeys) }
        .modifier(AllKeysKeyCatcher())   // 1.5.6: ⇧⌘? on the Mac
        .onReceive(NotificationCenter.default.publisher(for: .showKeys)) { _ in if !showSettings && !showImport && pictureSheet == nil && askFile == nil { showKeys = true } }
        .sheet(item: $pictureSheet) { PictureSheet(key: $0.id) }   // test-only picture argument
        .onReceive(NotificationCenter.default.publisher(for: .importPapers)) { _ in showImport = true }
        // Files opened into the app from Files, Mail or Finder (import lane): filed at once, the tray shows them.
        // (They come through the lock: RootGate holds them back until the app is unlocked.)
        .onReceive(NotificationCenter.default.publisher(for: .openedFile)) { note in
            guard let url = note.object as? URL else { return }
            askFile = url
        }
        .confirmationDialog("Kvitto eller dokument?", isPresented: Binding(get: { askFile != nil }, set: { if !$0 { askFile = nil } }), titleVisibility: .visible, presenting: askFile) { url in
            Button("Kvitto") { openAsReceipt(url) }
            Button("Dokument") { ImportEngine.shared.attach(store); ImportEngine.shared.add(urls: [url], person: store.personForNew); showImport = true }
            Button("Avbryt", role: .cancel) {}
        } message: { _ in Text("Ett kvitto läses av och fyller i ett köp. Ett dokument sparas i Dokument och läses som vanligt.") }
        .onReceive(NotificationCenter.default.publisher(for: .lockedWhileOpen)) { _ in
            store.showToast("Appen låstes medan den var öppen. Det som inte var sparat finns inte kvar.")
        }
        .overlay(alignment: .bottom) { ToastView() }
    }
}

extension MainView {
    /// A receipt opened into the app: the Kostnader page opens the review.
    fileprivate func openAsReceipt(_ url: URL) {
        let files = KvittoFiles.read(urls: [url])
        guard !files.isEmpty else { store.showToast("Det här är inte en PDF eller en bild."); return }
        KvittoInbox.shared.hand(files)
        if width == .compact { path = NavigationPath(["kostnader"]) } else { open = "kostnader" }
    }
}

/// The bands: person switch, Idag (folds away when nothing is due), the parts, Importera.
struct Bands: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    /// True where the part shows beside the bands (Mac, iPad). Told by MainView: the side column's own width class says "narrow" on the iPad.
    var beside = false
    /// The band under the pointer (Mac and iPad with a pointer): it brightens a little.
    @State private var hovered: String?
    @Binding var open: String?
    @Binding var showSettings: Bool
    @Binding var showImport: Bool

    private var modules: [Module] { Modules.ordered(store.data.settings.tileOrder) }
    /// The band a dragged band is held over right now (it gets an outline, so the drop place is seen).
    @State private var dropTarget: String?
    #if os(macOS)
    /// Where each band stands, and the band being dragged with how far it has been moved (Mac only).
    @State private var bandFrames: [String: CGRect] = [:]
    @State private var lifted: String?
    @State private var liftedBy: CGFloat = 0
    #endif
    private var dragWords: String {
        #if os(macOS)
        return "Dra en flik upp eller ner för att ändra ordningen."
        #else
        return "Håll kvar på en flik och dra den upp eller ner för att ändra ordningen."
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Look.gap) {
                PersonSwitch()
                // TestFlight on a Mac also offers the iPhone edition; twice it was installed by mistake (1 Dec 2026).
                if RunMode.isPhoneEditionOnMac { Notice(text: "Det här är iPhone-versionen, som körs på en Mac. Välj macOS-versionen i TestFlight för att få Mac-appen.", symbol: "macbook.and.iphone") }
                if store.needsUpdate { Notice(text: "En nyare version av appen har sparat era uppgifter. Uppdatera den här enheten först — den visar allt men sparar inget.", symbol: "arrow.down.app") }
                if let n = store.storageNotice { Notice(text: n, symbol: "icloud").accessibilityIdentifier("storage-notice") }
                if store.fileState == .damaged {
                    // The person's own choice, said in words: go on with what this device holds.
                    Button("Behåll det som finns på den här enheten") { store.keepThisDevice() }
                        .font(.footnote.weight(.semibold)).fontDesign(.rounded).frame(minHeight: 44).accessibilityIdentifier("keep-this-device")
                }
                if let p = store.saveProblem { Notice(text: "Kunde inte spara: \(p)", symbol: "exclamationmark.triangle") }
                ExpiryNotice()   // nothing until 15 days before this test build stops opening
                TodayStrip(open: $open)
                ForEach(modules.filter { !$0.small }) { m in band(m) }
                ForEach(modules.filter { $0.small }) { m in band(m) }
                // Two slim neutral bands: who the person is, and the clean view to hold up at the clinic.
                HStack(spacing: Look.gap) {   // the label wraps to two lines on a narrow phone instead of touching the edge
                    plainBand("Profil", symbol: "person.text.rectangle", key: "profil")
                    plainBand("Visa på mottagningen", symbol: "rectangle.portrait.and.arrow.forward", key: "visa")
                }
                Button { showImport = true } label: { Label(Mark.importing.word, systemImage: Mark.importing.symbol) }
                    .buttonStyle(MainButtonStyle(module: Modules.module("dokument")))
                    .padding(.top, 6)
                    .accessibilityIdentifier("import-button")
                // The gesture is said on the screen itself (his rule): the bands are arranged by dragging, never with arrows.
                Label(dragWords, systemImage: "line.3.horizontal").font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2)
                    .accessibilityIdentifier("bands-drag-words")
            }
            .coordinateSpace(.named("bands"))
            .padding(.horizontal, Look.side).padding(.bottom, 12)
        }
        .pictureScroll()
        .pageGround()
        .navigationTitle("AMS Health Mgt")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showSettings = true } label: { Label("Inställningar", systemImage: "gearshape") }.accessibilityIdentifier("settings")
            }
        }
    }

    /// A band is "open" only where the part shows beside the bands (Mac, iPad); on the iPhone no band is.
    /// With nothing picked yet the page beside shows Vaccin, so that band is the open one.
    private func isOpen(_ key: String) -> Bool { beside && (open ?? "vaccin") == key }

    private func plainBand(_ title: String, symbol: String, key: String) -> some View {
        let on = isOpen(key), ink = Look.frameInk(scheme)
        return Button { open = key } label: {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).fontDesign(.rounded).lineLimit(typeSize.isAccessibilitySize ? nil : 2).multilineTextAlignment(.center)
                .foregroundStyle(on ? Color.white : ink)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity).frame(minHeight: 38)
                .background(on ? Look.midnight : Ground.card(scheme), in: Look.card())
                .overlay(Look.card().strokeBorder(on ? Color.white.opacity(scheme == .dark ? 0.35 : 0) : ink.opacity(0.30)))
                .contentShape(Look.card())
        }
        .buttonStyle(QuietPress())
        .accessibilityIdentifier("band-\(key)")
    }

    @ViewBuilder private func band(_ m: Module) -> some View {
        let figure = Figures.line(for: m, data: store.data, person: store.personFilter)
        let spoken = m.built ? "\(m.name), \(figure)" : "\(m.name), kommer i en senare version"
        let on = isOpen(m.key)
        let face = HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 8) {
            // The symbol on a darker tab of its own, so it reads as large as the name.
            Image(systemName: m.symbol).font(.body.weight(.semibold))
                .frame(minWidth: m.small ? 26 : 30, minHeight: m.small ? 26 : 30)
                .background((m.built ? Color.black.opacity(0.18) : m.ink(scheme).opacity(0.16)), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            // At the accessibility sizes the name and the figure stack instead of breaking words in the middle.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.headline).fontDesign(.rounded).lineLimit(1).minimumScaleFactor(0.6)
                    Text(m.built ? figure : "kommer").font(.subheadline)
                }.padding(.vertical, 6)
            } else {
                // The name is never broken in two ("Hälsoärende / n" on the iPad-wide sidebar); the figure gives way first.
                Text(m.name).font(.headline).fontDesign(.rounded).lineLimit(1).minimumScaleFactor(0.8).layoutPriority(1)
                Text(m.built ? figure : "kommer").font(.subheadline).opacity(m.built ? 0.9 : 1).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            if m.built { Image(systemName: on ? "chevron.right.circle.fill" : "chevron.right").font(on ? .body.weight(.semibold) : .footnote.weight(.semibold)).opacity(on ? 1 : 0.7) }
        }
        .foregroundStyle(m.built ? Color.white : m.ink(scheme))
        .padding(.leading, 7).padding(.trailing, 12)
        .frame(maxWidth: .infinity, minHeight: m.small ? 38 : 44, alignment: .leading)
        .modifier(BandSurface(module: m, open: on, hovered: hovered == m.key, scheme: scheme))
        .overlay { if dropTarget == m.key { Look.card().strokeBorder(Color.primary, lineWidth: 2) } }
        // The open tab reaches the page; the others stand a little back (only where the part shows beside the bands).
        .padding(.trailing, !beside || on ? 0 : 10)
        .animation(Look.quick, value: on)
        .animation(Look.quick, value: hovered)
        .onHover { over in if over { hovered = m.key } else if hovered == m.key { hovered = nil } }
        #if os(macOS)
        // The Mac: a click opens the part, a drag moves the band. (Apple's drag and drop does not start from a button
        // on the Mac, so the band is a plain view with its own click and its own drag.)
        face
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("bands")) } action: { bandFrames[m.key] = $0 }
            .offset(y: lifted == m.key ? liftedBy : 0)
            .shadow(color: .black.opacity(lifted == m.key ? 0.3 : 0), radius: 8, y: 3)
            .scaleEffect(lifted == m.key ? 1.02 : 1)
            .zIndex(lifted == m.key ? 1 : 0)
            .onTapGesture { if m.built { open = m.key } }
            .gesture(DragGesture(minimumDistance: 6, coordinateSpace: .named("bands"))
                .onChanged { v in
                    lifted = m.key; liftedBy = v.translation.height
                    dropTarget = bandFrames.first { key, frame in
                        key != m.key && frame.minY <= v.location.y && v.location.y <= frame.maxY && Modules.module(key).small == m.small
                    }?.key
                }
                .onEnded { _ in
                    if let target = dropTarget { arrange(m.key, onto: target) }
                    lifted = nil; liftedBy = 0; dropTarget = nil
                })
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(spoken)
            .accessibilityIdentifier("band-\(m.key)")
            .accessibilityAction { if m.built { open = m.key } }
        #else
        Button { if m.built { open = m.key } } label: { face }
            .buttonStyle(QuietPress())
            .disabled(!m.built)
            .accessibilityIdentifier("band-\(m.key)")
            .accessibilityLabel(spoken)
            // Outside `.disabled`, so a part that is not built yet can be moved too.
            .draggable(m.key)
            .dropDestination(for: String.self) { keys, _ in
                guard let dragged = keys.first else { return false }
                return arrange(dragged, onto: m.key)
            } isTargeted: { over in dropTarget = over ? m.key : (dropTarget == m.key ? nil : dropTarget) }
        #endif
    }

    /// Puts the dragged band in the target's place and saves the order (it follows the data to every device).
    @discardableResult private func arrange(_ dragged: String, onto target: String) -> Bool {
        let now = modules.map(\.key), new = Modules.moved(now, dragged: dragged, onto: target)
        guard new != now else { return false }
        store.updateSettings { $0.tileOrder = new }
        return true
    }
}

/// Erik · Maria · Vi två.
struct PersonSwitch: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        Picker("Person", selection: Binding(get: { store.activePersonID }, set: { store.show(person: $0) })) {
            ForEach(store.data.livePeople) { p in Text(p.name.components(separatedBy: " ").first ?? p.name).tag(p.id) }
            if store.data.livePeople.count > 1 { Text("Vi två").tag(DeviceSettings.both) }
        }
        .adaptiveSegmented().labelsHidden()
        .accessibilityIdentifier("person-switch")
        .padding(.top, 6)
    }
}

/// "Idag": at most three things. With nothing due the strip is not there at all (his pick).
struct TodayStrip: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Binding var open: String?
    @State private var showProof = false
    /// 1.5.3: the quiet sleep line. Only from nights already loaded; never starts a fetch.
    @State private var sleepLine: String?
    var body: some View {
        let items = Today.items(store.data, person: store.personFilter)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("Idag").font(.subheadline.weight(.bold)).fontDesign(.rounded).foregroundStyle(Look.frameInk(scheme)).padding(.top, 7).padding(.bottom, 3)
                ForEach(items.prefix(3)) { item in
                    let m = Modules.module(item.module)
                    Button { if item.kind == .restoreProof { showProof = true } else { open = item.module } } label: {
                        HStack(spacing: 8) {
                            IconBadge(symbol: item.kind == .restoreProof ? "checkmark.shield" : m.symbol, colour: m.fill, size: 26)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(item.text).font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.leading)
                                if item.kind == .restoreProof {
                                    Text("En gång om året").font(.footnote).foregroundStyle(.secondary)
                                } else { AdaptiveRow(spacing: 6) {
                                    if store.showsBoth { Text(store.name(of: item.personID)).font(.footnote).foregroundStyle(.secondary) }
                                    if item.overdue { MarkLabel(mark: .overdue) }
                                    Text(Day.shown(item.day)).font(.footnote).foregroundStyle(.secondary)
                                } }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 4).contentShape(Rectangle())
                    }
                    .buttonStyle(QuietPress())
                    .accessibilityIdentifier("today-\(item.kind.rawValue)")
                }
                if items.count > 3 { Text("och \(items.count - 3) till").font(.footnote).foregroundStyle(.secondary).padding(.bottom, 4) }
                // No colour, no mark of its own: plain grey words. It never opens the strip by itself (the strip folds away with nothing due).
                if let sleepLine {
                    Button { open = "somn" } label: {
                        Label(sleepLine, systemImage: "moon.zzz").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).padding(.bottom, 4)
                    .accessibilityIdentifier("today-sleep")
                }
            }
            .padding(.horizontal, 12).padding(.bottom, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The one thing on the first screen that stands forward: a white card with a midnight edge on the left.
            .overlay(alignment: .leading) { Rectangle().fill(Look.frameInk(scheme)).frame(width: 4) }
            .lifted()
            .accessibilityIdentifier("today-strip")
            .onAppear { sleepLine = SomnIdag.line(store) }
            .onReceive(NotificationCenter.default.publisher(for: SomnNights.loadedNote)) { _ in sleepLine = SomnIdag.line(store) }
            .sheet(isPresented: $showProof) { ArligtBevisView() }
        }
    }
}

struct Notice: View {
    let text: String
    let symbol: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Label { Text(text) } icon: { Image(systemName: symbol).foregroundStyle(Look.frameInk(scheme)) }
            .font(.footnote).padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ground.inset(scheme), in: Look.card())
            .overlay(Look.card().strokeBorder(Ground.line(scheme)))
    }
}

struct ToastView: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        if let t = store.toast {
            HStack(spacing: 12) {
                Text(t.text).font(.subheadline)
                if let undo = t.undo { Button("Ångra") { undo(); store.hideToast() }.font(.subheadline.weight(.bold)).fontDesign(.rounded) }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10)))
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityIdentifier("toast")
        }
    }
}

/// The figure beside each part's name on its band ("9 doser · 1 planerad") — a figure always stands beside its name.
enum Figures {
    static func line(for m: Module, data: AppData, person: String) -> String {
        switch m.key {
        case "vaccin":
            let d = data.of(data.doses, person)
            let given = d.filter(\.given).count, planned = d.count - given
            return planned > 0 ? "\(given) doser · \(planned) planerad\(planned == 1 ? "" : "e")" : "\(given) doser"
        case "livslangd":
            let n = data.of(data.labs, person).count
            return n == 0 ? "inga blodvärden än" : "\(n) blodvärden"
        case "dokument":
            let p = data.of(data.papers, person)
            let waiting = p.filter { $0.status == .waiting || $0.status == .reading || !$0.unclear.isEmpty }.count
            return waiting > 0 ? "\(p.count) st · \(waiting) att göra klart" : "\(p.count) st"
        case "arenden": return ArendenRules.figure(data, person: person)
        case "lakemedel": return LakemedelRules.figure(data, person: person)
        case "tandvard": return TandvardRules.figure(data, person: person)
        case "kroppsvard": return KroppsvardRules.figure(data, person: person)
        case "sinne": return SinneRules.figure(data, person: person)
        case "hud": return HudRules.figure(data, person: person)
        case "kost": return KostRules.figure(data, person: person, today: Day.today)
        case "somn":
            let n = SleepRules.problems(data, person: person, on: true).count
            return n == 0 ? "inga problem inskrivna" : "\(n) problem som pågår"   // the nights are read from Garmin on the page, never here
        case "horsel": let f = HearingRules.figure(data, person: person); return f.isEmpty ? "inget hörseltest än" : f
        case "ogon": let f = EyeRules.figure(data, person: person); return f.isEmpty ? "inget synprov än" : f
        case "allergier": return AllergiRules.figure(data, person: person)
        case "kostnader": let f = KostnaderRules.figure(data, person: person); return f.isEmpty ? "inga kostnader än" : f
        case "tidslinje": return "\(data.of(data.timeline, person).count) besök"
        case "kontakter": return "\(data.contacts.filter { !$0.isRemoved }.count) st"
        default: return ""
        }
    }
}

/// Opens the right screen for a part.
struct PartScreen: View {
    let key: String
    @Environment(\.colorScheme) private var scheme
    /// Links and small buttons on a part's page take the PART's colour, not the app's one accent colour.
    private var part: Module? { Modules.all.first { $0.key == key } }
    private var partTint: Color? { part?.ink(scheme) }
    var body: some View { page.arrives().pageGround().tint(partTint).environment(\.partInk, partTint).environment(\.part, part) }
    @ViewBuilder private var page: some View {
        switch key {
        case "arenden": ArendenScreen()
        case "lakemedel": LakemedelScreen()
        case "tandvard": TandvardScreen()
        case "kroppsvard": KroppsvardScreen()
        case "sinne": SinneScreen()
        case "hud": HudScreen()
        case "kost": KostScreen()
        case "somn": SomnScreen()
        case "horsel": HorselScreen()
        case "ogon": OgonScreen()
        case "allergier": AllergierScreen()
        case "kostnader": KostnaderScreen()
        case "vaccin": VaccinScreen()
        case "livslangd": LivslangdScreen()
        case "dokument": DokumentScreen()
        case "tidslinje": TidslinjeScreen()
        case "kontakter": KontakterScreen()
        case "profil": ProfileScreen()
        case "visa": ShowScreen()
        case "notion": NotionImportView(embedded: true)   // reached from Settings; "-open notion" for its screen test
        case let k where k.hasPrefix("pic:"): PictureScreen(key: String(k.dropFirst(4)))   // test-only picture argument
        default: ComingScreen(module: Modules.module(key))
        }
    }
}

struct ComingScreen: View {
    let module: Module
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ContentUnavailableView("\(module.name) kommer", systemImage: module.symbol, description: Text("Den här delen byggs i en senare version."))
            .fontDesign(.rounded)
            .foregroundStyle(module.ink(scheme))
            .navigationTitle(module.name)
    }
}

/// A band's surface: full colour with the sheen; the open one stands forward with a shadow of its own colour.
private struct BandSurface: ViewModifier {
    let module: Module
    let open: Bool
    let hovered: Bool
    let scheme: ColorScheme
    func body(content: Content) -> some View {
        if module.built {
            content.filled(module.fill, glow: open).brightness(hovered && !open ? 0.05 : 0)
        } else {
            content.background(module.ink(scheme).opacity(0.14), in: Look.card()).contentShape(Look.card())
        }
    }
}

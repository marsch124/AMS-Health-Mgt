import SwiftUI
import HealthCore
import UserNotifications

@main
struct HealthApp: App {
    @StateObject private var store = Store()

    init() {
        #if DEBUG
        StoreDrill.runIfAsked()     // "-storeDrill:<result file>": runs the saving code against real files, then quits
        RichNoteCheck.runIfAsked()  // "-richNoteCheck:<result file>": runs the note editor's conversion and typing, then quits
        #if os(macOS)
        KeyProbe.runIfAsked()       // "-keyProbe:return|cmdreturn|escape -keyProbeFile:<file>": sends the real key to the open sheet
        #endif
        #endif
        UNUserNotificationCenter.current().delegate = NoticesInFront.shared
    }

    var body: some Scene {
        WindowGroup {
            RootGate()
                .environmentObject(store)
                .environmentObject(store.papers)
                .task {
                    PictureArgs.apply(to: store); PictureArgs.applySize()
                    EnheterHub.shared.attach(store)
                    // The training in the 72 hours before a blood draw stands beside the draw: hard sessions bend
                    // several values, and seeing them side by side stops false alarms (the cardiologist's point).
                    BlodHooks.trainingLine = { person, day in EnheterHub.shared.trainingBefore(person: person, drawDay: day) }
                }   // device series: reload and refresh when the app opens (enheter lane)
        }
        #if os(macOS)
        .defaultSize(width: 1312, height: 820)   // 0.7.2: as wide as his screen, so list + detail and the side column fit
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Importera dokument…") { NotificationCenter.default.post(name: .importPapers, object: nil) }.keyboardShortcut("i", modifiers: .command)
            }
            // Continuity Camera for receipts: "Importera från iPhone eller iPad" (the pick button on Kostnader receives it).
            ImportFromDevicesCommands()
            // 1.5.5: the shared All keys window.
            CommandGroup(replacing: .help) {
                Button("Visa alla tangenter") { NotificationCenter.default.post(name: .showKeys, object: nil) }.keyboardShortcut("?", modifiers: [.command, .shift])
            }
        }
        #else
        .commands {
            CommandGroup(replacing: .help) {
                Button("Visa alla tangenter") { NotificationCenter.default.post(name: .showKeys, object: nil) }.keyboardShortcut("?", modifiers: [.command, .shift])
            }
        }
        #endif
    }
}

extension Notification.Name {
    static let importPapers = Notification.Name("importPapers")
    /// A file was opened into the app (Files, Mail, Finder). Carried to the main view only while the app is unlocked.
    static let openedFile = Notification.Name("openedFile")
    /// The app locked itself while open and has just been unlocked again.
    static let lockedWhileOpen = Notification.Name("lockedWhileOpen")
}

/// Decides what is on screen: the lock, a "waiting for iCloud" page, the first-start page, or the app itself.
/// 🚨 While locked ONLY the lock is in the view tree. The main view is not there at all, so no sheet, form or menu
/// command can stay usable above the lock, and nothing opened into the app is handled before it is unlocked.
struct RootGate: View {
    @EnvironmentObject private var store: Store
    @Environment(\.scenePhase) private var phase
    @StateObject private var lock = LockState()

    var body: some View {
        // The look sits HERE, not on the window's own view: macOS remembers a window by the type of that view.
        gate.preferredColorScheme(RunMode.pictureLook ?? store.device.appearance.scheme)
    }

    private var gate: some View {
        Group {
            if lock.locked { LockView(unlock: lock.unlock) }
            else if store.data.livePeople.isEmpty && store.fileState != .ready { WaitingView() }
            else if store.data.livePeople.isEmpty { FirstStartView() }
            else { MainView() }
        }
        .onOpenURL { lock.opened($0) }
        .onChange(of: phase) { _, now in
            switch now {
            case .background, .inactive: lock.left()
            case .active:
                lock.cameBack(minutes: store.data.settings.lockMinutes)
                store.syncNow()
                AllNotices.leaveOldAccount(store)       // before anything is planned
                Task { await SummaryNotifier.reschedule(store) }
                Task { await LakemedelNotifier.reschedule(store); await KroppsvardNotifier.reschedule(store) }
                UVStart.begin(store)
                WalkGlance.write(store.data)
                SomnNotes.begin(store)
            @unknown default: break
            }
        }
        .task { lock.start(minutes: { store.data.settings.lockMinutes }); lock.unlock() }
        // The evening summary follows the data: a new planned dose tonight is in tomorrow's count.
        .onChange(of: store.data.savedAt) { _, _ in Task { await SummaryNotifier.reschedule(store); await LakemedelNotifier.reschedule(store); await KroppsvardNotifier.reschedule(store) }; WalkGlance.write(store.data) }
    }
}

/// When the app is locked, and what waits until it is unlocked.
@MainActor
final class LockState: ObservableObject {
    @Published private(set) var locked = !RunMode.isUITest
    private var leftAt: Date?
    private var asking = false
    private var waitingFiles: [URL] = []
    private var minutes: () -> Int = { 5 }
    private var watch: Timer?
    private var tokens: [NSObjectProtocol] = []

    /// Called once. On the Mac a window stays "active" through app switching, the screen saver and a locked screen,
    /// so the Mac gets its own signals: leaving the app, the display sleeping, the session locking, and no key or
    /// mouse use for the set minutes.
    func start(minutes: @escaping () -> Int) {
        guard tokens.isEmpty, !RunMode.isUITest else { return }
        self.minutes = minutes
        #if os(macOS)
        let nc = NotificationCenter.default, ws = NSWorkspace.shared.notificationCenter
        tokens.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.left() } })
        tokens.append(nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.cameBack(minutes: minutes()) } })
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.willSleepNotification] {
            tokens.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.lockNow() } })
        }
        watch = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.locked else { return }
                let idle = [CGEventType.keyDown, .mouseMoved, .leftMouseDown, .scrollWheel].map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 0
                if idle >= Double(max(1, minutes())) * 60 { self.lockNow() }
            }
        }
        #else
        // The picture iOS keeps for the app switcher must never show a health word — not a sheet either.
        let nc = NotificationCenter.default
        tokens.append(nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in Task { @MainActor in PrivacyCover.show() } })
        // Hidden by `cameBack` after the lock decision; this is only the safety net so the app can never stay covered.
        tokens.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { Task { @MainActor in PrivacyCover.hide() } }
        })
        #endif
    }

    /// The Face ID or password sheet itself makes the app "not active" for a moment. That must never count as
    /// leaving — with "Lås igen efter: Direkt" the unlock would lock the app again, in a loop.
    func left() { if leftAt == nil, !asking { leftAt = Date() } }

    func cameBack(minutes: Int) {
        defer { leftAt = nil }
        guard !RunMode.isUITest, !asking else { return }
        if let leftAt, Date().timeIntervalSince(leftAt) >= Double(max(0, minutes)) * 60 { lockNow() }
        #if os(iOS)
        PrivacyCover.hide()        // only now, after the decision to lock: nothing flashes on return
        #endif
        if locked { unlock() }
    }

    /// True when the app locked itself while it was open (not at start): a form that was open then is gone.
    private var lockedWhileOpen = false
    func lockNow() { if !RunMode.isUITest, !locked { locked = true; lockedWhileOpen = true } }

    func unlock() {
        guard locked, !asking else { return }
        asking = true
        Task {
            let ok = await LockGate.unlock()
            asking = false
            guard ok else { return }
            leftAt = nil
            withAnimation { locked = false }
            if lockedWhileOpen {
                lockedWhileOpen = false
                // Said plainly: what was being typed in an open form when the lock came is not kept.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { NotificationCenter.default.post(name: .lockedWhileOpen, object: nil) }
            }
            deliver()
        }
    }

    /// A file opened into the app: handed on at once when unlocked, kept until the unlock otherwise.
    func opened(_ url: URL) {
        guard url.isFileURL else { return }
        waitingFiles.append(url)
        if !locked { deliver() }
    }
    private func deliver() {
        guard !waitingFiles.isEmpty else { return }
        let files = waitingFiles
        waitingFiles = []
        // A moment for the main view to be on screen again after an unlock.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { for u in files { NotificationCenter.default.post(name: .openedFile, object: u) } }
    }
}

#if os(iOS)
/// A plain cover in a window of its own, above every sheet, while the app is not in front.
@MainActor
enum PrivacyCover {
    private static var window: UIWindow?
    static func show() {
        guard window == nil, !RunMode.isUITest, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.rootViewController = UIHostingController(rootView: ZStack { Color(uiColor: .systemBackground).ignoresSafeArea(); Image(systemName: Mark.locked.symbol).font(.largeTitle).foregroundStyle(.secondary) })
        w.isHidden = false
        window = w
    }
    static func hide() { window?.isHidden = true; window = nil }
}
#endif

/// The shared file exists (or may exist) but is not readable yet: never the "start from nothing" page.
struct WaitingView: View {
    @EnvironmentObject private var store: Store
    @State private var since = Date()
    @State private var now = Date()
    @State private var showCopies = false
    private let module = Modules.module("dokument")
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "icloud.and.arrow.down").font(.system(size: 44)).foregroundStyle(module.fill)
            Text(store.storageNotice ?? "Väntar på iCloud …").font(.headline).multilineTextAlignment(.center)
            Text("Appen skriver ingenting till den delade filen innan den har lästs. Kontrollera att enheten har nät och att iCloud Drive är på.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Försök igen") { store.load() }.buttonStyle(MainButtonStyle(module: module)).frame(maxWidth: 300).accessibilityIdentifier("waiting-retry")
            if store.fileState == .looking, now.timeIntervalSince(since) > 20 {
                Text("Har ni redan uppgifter på en annan enhet? Vänta då — de kommer hit av sig själva.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("Det finns inga uppgifter sedan tidigare — börja här") { store.startWithoutWaiting() }.accessibilityIdentifier("waiting-start")
            }
            if store.fileState == .damaged {
                Button("Visa säkerhetskopior") { showCopies = true }.accessibilityIdentifier("waiting-copies")
                Button("Börja om på den här enheten (den skadade filen ligger kvar under Säkerhetskopior)") { store.keepThisDevice() }
                    .font(.footnote).accessibilityIdentifier("waiting-keep")
            }
        }
        .padding(24).frame(maxWidth: 460)
        .accessibilityIdentifier("waiting-view")
        .sheet(isPresented: $showCopies) {
            NavigationStack {
                Form { SettingsBackupsSection() }.groupedFormLook().navigationTitle("Säkerhetskopior")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { showCopies = false } } }
            }
            #if os(macOS)
            .frame(minWidth: 520, minHeight: 420)
            #endif
        }
        .task {
            while !Task.isCancelled, store.fileState != .ready {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                now = Date()
                store.load()
            }
        }
    }
}

struct LockView: View {
    let unlock: () -> Void
    @EnvironmentObject private var store: Store
    /// The emergency card opened from the lock page (0.9): a dead end with only "Klar"; nothing else of the app.
    @State private var cardFor: CardPerson?
    struct CardPerson: Identifiable { let id: String }
    var body: some View {
        // Only from data already read; while the shared file is not read yet there is no button — never wait here.
        let cards = NodkortLayout.lockPeople(store.data, fileReady: store.fileState == .ready)
        ZStack {
            // The frame's midnight blue, edge to edge: the closed cover of the folder.
            Look.midnight.overlay(Sheen()).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: Mark.locked.symbol).font(.system(size: 34, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 76, height: 76).background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                Text("AMS Health Mgt är låst").font(.title3.weight(.bold)).fontDesign(.rounded).foregroundStyle(.white)
                Button { unlock() } label: { Label("Lås upp med \(LockGate.methodName)", systemImage: "lock.open.fill") }
                    .buttonStyle(CoverButtonStyle())
                    .frame(maxWidth: 300)
                    .accessibilityIdentifier("unlock")
                if !cards.isEmpty {
                    ForEach(cards) { p in
                        Button { cardFor = CardPerson(id: p.id) } label: { Label("Nödkort · \(NodkortLayout.firstName(p))", systemImage: "cross.case") }
                            .buttonStyle(NodkortButtonStyle(module: Modules.module("allergier"), main: false))
                            .frame(maxWidth: 300)
                            .accessibilityIdentifier("lock-card-\(p.id)")
                    }
                    Text("Nödkortet kan läsas utan att låsa upp.").font(.footnote).foregroundStyle(.white.opacity(0.8))
                }
            }.padding()
            .environment(\.colorScheme, .dark)   // words and outlines take their light colours on the midnight cover
        }
        #if os(iOS)
        // By day the phone's own clock row is dark and would not be read on the midnight cover.
        .statusBarHidden()
        #endif
        .sheet(item: $cardFor) { NodkortView(personID: $0.id, locked: true).environmentObject(store) }
    }
}

import Foundation
import HealthCore

/// 1.5.3: hands the Garmin nights of the FIRST live person (the one the Morning app is for) to the Morning app as
/// `Health-nights/garmin-nights.json` inside the papers folder the person picked. Only stage figures and times (see GarminNightsShare).
/// Silent: no folder picked, no nights or any problem = nothing happens. Atomic (temp file + replace); a file from a newer version is
/// never touched and a file that has nights is never replaced by an empty list.
enum SomnShare {
    @MainActor static func write(_ nights: [SleepNight], papers: PapersFolder) async {
        guard let chosen = papers.chosen, !nights.isEmpty, !SomnNights.offline else { return }
        let dir = chosen.appendingPathComponent(GarminNightsShare.folder)
        await Task.detached(priority: .utility) { put(nights, in: dir) }.value
    }

    private static func put(_ nights: [SleepNight], in dir: URL) {
        let fm = FileManager.default
        let url = dir.appendingPathComponent(GarminNightsShare.fileName)
        do { try fm.createDirectory(at: dir, withIntermediateDirectories: true) } catch { return }
        var existing: Data?
        var err: NSError?
        if fm.fileExists(atPath: url.path) {
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in existing = try? Data(contentsOf: u) }
        }
        guard let bytes = GarminNightsShare.payload(nights: nights, existing: existing) else { return }
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in
            let tmp = dir.appendingPathComponent(".garmin-nights.\(UUID().uuidString).tmp")
            do {
                try bytes.write(to: tmp, options: .atomic)
                if fm.fileExists(atPath: u.path) { _ = try fm.replaceItemAt(u, withItemAt: tmp) } else { try fm.moveItem(at: tmp, to: u) }
            } catch { try? fm.removeItem(at: tmp) }
        }
    }
}

/// 1.5.3: the switch "Visa sömnraden på Idag" (this device only, default on) and the line itself.
enum SomnIdag {
    static let defaultsKey = "somnIdagLine"
    static func isOn(_ defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: defaultsKey) as? Bool ?? true }
    static func set(_ on: Bool, _ defaults: UserDefaults = .standard) { defaults.set(on, forKey: defaultsKey) }

    /// The line for the person shown on this device, from nights already in memory; nil = show nothing.
    @MainActor static func line(_ store: Store) -> String? {
        // 1.5.4: the same person as the rest of the Idag strip (the shown one); "Vi två" keeps the old choice.
        let who = store.personFilter.isEmpty ? SomnNotes.person(store) : store.personFilter
        guard isOn(store.defaults), let who, store.data.person(who) != nil else { return nil }
        // A sample run (pictures, Mac look) has no Garmin: it shows the invented nights, as the Sömn page does.
        let held = ProcessInfo.processInfo.arguments.contains("-sample") ? Sample.nights() : SomnNights.alreadyLoaded(person: who)
        if held.isEmpty { return nil }
        return SleepRules.idagLine(held, goal: SleepRules.goalMinutes(store.data, person: who), today: Day.today)
    }
}

import SwiftUI
struct SleepIdagSwitch: View {
    @EnvironmentObject private var store: Store
    @State private var on = true
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Visa sömnraden på Idag", isOn: Binding(get: { on }, set: { on = $0; SomnIdag.set($0, store.defaults) }))
                .accessibilityIdentifier("somn-idag-switch")
            Text("En lugn rad på första skärmen när minst 3 av de senaste 7 nätterna var under ditt mål. Bara när Idag redan visas. Gäller bara den här enheten.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .onAppear { on = SomnIdag.isOn(store.defaults) }
    }
}

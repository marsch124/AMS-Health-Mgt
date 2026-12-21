import Foundation
import HealthCore
import os

/// 1.5.9: writes `health.json` into AMS Walk Through's iCloud container (iPhone and iPad). Only when the figure changed;
/// quietly nothing when iCloud or the container is not there (it says so in the log).
@MainActor
enum WalkGlance {
    static let container = "iCloud.com.schabbauer.AMSWalkThrough"
    private static var last: WalkGlanceFile?
    private static let log = Logger(subsystem: "com.schabbauer.AMSHealthMgt", category: "walkglance")

    static func write(_ data: AppData) {
        #if os(iOS)
        let f = WalkGlanceFile.make(data)
        if var a = last { a.updated = f.updated; if a == f { return } }
        Task.detached(priority: .utility) {
            var ok = false

            guard let root = FileManager.default.url(forUbiquityContainerIdentifier: container),
                  let raw = try? JSONEncoder().encode(f) else { log.notice("Walk Through container not available; Board file not written"); return }
            let dir = root.appendingPathComponent("Documents/Glance")
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try raw.write(to: dir.appendingPathComponent("health.json"), options: .atomic)
                ok = true
            } catch { log.error("Board file not written: \(error.localizedDescription)") }
            // Remembered only after a good write, so a failed write is tried again next time.
            if ok { await MainActor.run { last = f } }
        }
        #endif
    }
}

import Foundation
import UserNotifications
import HealthCore

/// The calm summary the evening before a day that has something. ONE local notification at a time; the text is only
/// a count ("Du har 2 saker i morgon.") — never an illness, a medicine or a vaccine, because the lock screen shows it.
/// The lead calls `SummaryNotifier.reschedule(store)` when the app opens (scene active) and whenever the data changes.
@MainActor
enum SummaryNotifier {
    static let identifier = "evening-summary"

    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Only ever called from a button, after the screen has said in words what it is for.
    static func askPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(_ store: Store) async {
        // A test run never talks to the notification service; and the service is never asked on the main thread
        // (on an iOS 27 simulator it did not answer, and the app froze just after it opened).
        guard !store.isTestRun else { return }
        guard AllNotices.mayPlan(store) else { return }
        let id = identifier
        guard store.device.summaryHere, let plan = Reminders.plan(store.data, now: Date(), time: store.data.settings.summaryTime) else {
            NoticeQueue.replace([], mine: { $0 == id }, known: [id], done: AllNotices.tell(store, id)); return
        }
        let content = UNMutableNotificationContent()
        content.title = "Påminnelse"
        content.body = Reminders.text(count: plan.count)
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: plan.fire)
        NoticeQueue.replace([UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))],
                            mine: { $0 == id }, known: [id], done: AllNotices.tell(store, id))
    }
}

/// What all the reminders of the app share.
@MainActor
enum AllNotices {
    /// Plans every kind anew: after the system has just allowed reminders, and when "Visa på den här enheten" changes.
    static func reschedule(_ store: Store) async {
        await LakemedelNotifier.reschedule(store)
        await KroppsvardNotifier.reschedule(store)
        await SummaryNotifier.reschedule(store)
        await UVNotifier.reschedule(store)
        await SomnNotes.reschedule(store)
    }

    /// False while this device does not know the data: iCloud has not handed the file over and the device holds nothing
    /// itself, or a newer version of the app saved it. Then the reminders planned before stay as they are.
    /// (With "Visa på den här enheten" off they may always be taken away.)
    static func mayPlan(_ store: Store) -> Bool {
        if !store.device.summaryHere { return true }
        return !store.needsUpdate && !(store.data.livePeople.isEmpty && store.fileState != .ready)
    }

    /// Says it when a reminder could not be changed, and keeps it on the pages until that kind works again.
    static func tell(_ store: Store, _ kind: String) -> @MainActor (String?) -> Void {
        { [weak store] problem in
            guard let store else { return }
            if store.reminderProblems[kind] != problem { store.reminderProblems[kind] = problem }
            if let problem { store.showToast("Påminnelsen kunde inte ändras: \(problem)") }
        }
    }

    nonisolated static let oldAccountKey = "noticesOfOldAccount"
    private static var clearing = false
    /// The device now belongs to another Apple account: the reminders planned from the old account's data are not these
    /// people's, so they go, even before the new account's data has been read. Kept as a to-do until it has worked.
    static func leaveOldAccount(_ store: Store) {
        guard !store.isTestRun else { return }
        if store.accountChanged, !clearing { store.defaults.set(true, forKey: oldAccountKey) }
        guard store.defaults.bool(forKey: oldAccountKey), !clearing else { return }
        clearing = true
        NoticeQueue.replace([], mine: { _ in true }) { problem in
            if problem == nil { store.defaults.removeObject(forKey: oldAccountKey) } else { clearing = false }
            tell(store, "account")(problem)
        }
    }
}

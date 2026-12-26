import Foundation
import UserNotifications
import HealthCore

/// The one daily reminder for home exercises (0.7): one repeating local notification per person who has a time set and an
/// exercise going. The lock screen shows ONLY `KroppsvardRules.reminderText` — never an exercise name, never a body word.
/// Built exactly like `LakemedelNotifier`: same guards, same permission flow.
@MainActor
enum KroppsvardNotifier {
    static func reschedule(_ store: Store) async {
        // A test run never talks to the notification service, and the service is never asked on the main thread.
        guard !store.isTestRun else { return }
        guard AllNotices.mayPlan(store) else { return }
        let prefix = KroppsvardRules.identifierPrefix
        // One device alerts, so two phones do not both buzz: the same switch as the evening summary ("Visa på den här enheten").
        let wanted = store.device.summaryHere ? KroppsvardRules.reminders(store.data) : []
        NoticeQueue.replace(wanted.map { r in
            let content = UNMutableNotificationContent()
            content.title = KroppsvardRules.reminderText
            content.sound = .default
            var parts = DateComponents(); parts.hour = r.hour; parts.minute = r.minute
            return UNNotificationRequest(identifier: r.identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true))
        }, mine: { $0.hasPrefix(prefix) }, done: AllNotices.tell(store, prefix))
    }
}

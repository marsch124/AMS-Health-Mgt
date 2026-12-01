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
        let prefix = KroppsvardRules.identifierPrefix
        await Task.detached {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
        }.value
        // One device alerts, so two phones do not both buzz: the same switch as the evening summary.
        guard store.device.summaryHere, !store.needsUpdate else { return }
        let s = await SummaryNotifier.status()
        guard s == .authorized || s == .provisional else { return }
        let center = UNUserNotificationCenter.current()
        for r in KroppsvardRules.reminders(store.data) {
            let content = UNMutableNotificationContent()
            content.title = KroppsvardRules.reminderText
            content.sound = .default
            var parts = DateComponents(); parts.hour = r.hour; parts.minute = r.minute
            try? await center.add(UNNotificationRequest(identifier: r.identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)))
        }
    }
}

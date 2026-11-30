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
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard !store.isTestRun, store.device.summaryHere, !store.needsUpdate else { return }
        let s = await status()
        guard s == .authorized || s == .provisional else { return }
        guard let plan = Reminders.plan(store.data, now: Date(), time: store.data.settings.summaryTime) else { return }
        let content = UNMutableNotificationContent()
        content.title = "Påminnelse"
        content.body = Reminders.text(count: plan.count)
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: plan.fire)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }
}

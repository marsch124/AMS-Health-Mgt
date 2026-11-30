import Foundation
import UserNotifications
import HealthCore

/// Reminders at a fixed time for medicines that have "Påminn vid klockslaget" on: one daily repeating local notification per
/// time, identifier "med-<id>-<HHmm>". The lock screen shows ONLY "Dags för din påminnelse" — never the name, never a health word.
/// Called the way `SummaryNotifier.reschedule` is: when the app opens, when the data changes, and after a medicine is saved.
/// Permission is asked with the same button flow (`SummaryNotifier.askPermission`, after a screen has said in words what it is for).
@MainActor
enum LakemedelNotifier {
    static func reschedule(_ store: Store) async {
        // A test run never talks to the notification service, and the service is never asked on the main thread.
        guard !store.isTestRun else { return }
        let prefix = LakemedelRules.identifierPrefix
        await Task.detached {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
        }.value
        // One device alerts, so two phones do not both buzz: the same switch as the evening summary ("Visa på den här enheten").
        guard store.device.summaryHere, !store.needsUpdate else { return }
        let s = await SummaryNotifier.status()
        guard s == .authorized || s == .provisional else { return }
        let center = UNUserNotificationCenter.current()
        for r in LakemedelRules.reminders(store.data) {
            let content = UNMutableNotificationContent()
            content.title = LakemedelRules.reminderText
            content.sound = .default
            var parts = DateComponents(); parts.hour = r.hour; parts.minute = r.minute
            try? await center.add(UNNotificationRequest(identifier: r.identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)))
        }
    }
}

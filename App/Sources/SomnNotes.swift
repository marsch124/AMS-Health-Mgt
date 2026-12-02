import SwiftUI
import UserNotifications
import HealthCore

// 1.3 Sömn (lane "data") — the weekly note: Sunday 19:00 local, one short plain line (SleepRules.weekNote), nothing else.
// A switch "Veckonotis om sömn" on the page, kept on THIS device in UserDefaults (default on). Modelled on UVNotifier (HudUV.swift):
// the notification service is never asked on the main thread, a test run never talks to it, and one device alerts
// (the same switch "Visa på den här enheten" as the other reminders). The note is skipped when fewer than 3 nights are known.
// The text is made when the note is planned (app start, switch changed, page opened), from the nights Garmin gave then;
// the app plans again every time it opens, so the note follows the latest nights that the app has seen.

enum SomnNotes {
    static let identifier = "somn-week-note"
    static let defaultsKey = "somnWeeklyNote"

    /// Default ON; the answer is this device's only.
    static func isOn(_ defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: defaultsKey) as? Bool ?? true }
    static func set(_ on: Bool, _ defaults: UserDefaults = .standard) { defaults.set(on, forKey: defaultsKey) }

    /// The next Sunday 19:00 at or after `now` (today when it is Sunday before 19:00).
    static func nextFire(after now: Date, calendar: Calendar = .current) -> Date? {
        var parts = DateComponents(); parts.weekday = 1; parts.hour = 19; parts.minute = 0
        return calendar.nextDate(after: now.addingTimeInterval(-1), matching: parts, matchingPolicy: .nextTime)
    }

    /// The person the note is about: the one shown on this device; with "Vi två" the operator, else the first.
    @MainActor private static func person(_ store: Store) -> String? {
        if !store.showsBoth, store.data.person(store.activePersonID) != nil { return store.activePersonID }
        if store.data.person(store.device.operatorID) != nil { return store.device.operatorID }
        return store.data.livePeople.first?.id
    }

    /// Plan again (app start, switch changed). Removes the old note first, so a switch turned off leaves nothing behind.
    @MainActor static func reschedule(_ store: Store) async {
        guard !store.isTestRun, !SomnNights.offline else { return }
        await Task.detached { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier]) }.value
        guard isOn(store.defaults), store.device.summaryHere, !store.needsUpdate, let who = person(store) else { return }
        let s = await SummaryNotifier.status()
        guard s == .authorized || s == .provisional else { return }
        guard let fire = nextFire(after: Date()) else { return }
        let nights = await SomnNights.load(person: who)          // [] without a key: then there is nothing to say
        let sunday = Day.text(fire)
        guard SleepRules.weekNote(nights, today: sunday) != nil else { return }   // enough nights: then the note only points to the page (no figures on the lock screen)
        let content = UNMutableNotificationContent()
        content.title = "Veckans sömn"
        content.body = "Öppna Sömn för veckans siffror."
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content,
                                                                                 trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }

    /// Called when the app opens (next to UVStart.begin).
    @MainActor static func begin(_ store: Store) {
        guard !store.isTestRun, !SomnNights.offline else { return }
        Task { await reschedule(store) }
    }
}

/// The switch row for the Sömn page. Asks for permission only when it is turned on and the system has not been asked yet.
struct SleepWeeklyNoteSwitch: View {
    @EnvironmentObject private var store: Store
    @State private var on = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Veckonotis om sömn", isOn: Binding(get: { on }, set: { v in
                on = v
                SomnNotes.set(v, store.defaults)
                Task {
                    if v, !store.isTestRun, await SummaryNotifier.status() == .notDetermined { _ = await SummaryNotifier.askPermission() }
                    await SomnNotes.reschedule(store)
                }
            }))
            .accessibilityIdentifier("somn-week-switch")
            Text("Söndag klockan 19:00 en kort rad om veckans nätter. Gäller bara den här enheten.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .onAppear { on = SomnNotes.isOn(store.defaults) }
    }
}

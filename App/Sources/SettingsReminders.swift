import SwiftUI
import HealthCore
import UserNotifications

// Påminnelser: the evening summary, whether this device shows it, and the refill notice.

struct SettingsRemindersSection: View {
    @EnvironmentObject private var store: Store
    @State private var status: UNAuthorizationStatus = .notDetermined
    @Environment(\.scenePhase) private var phase

    private var on: Bool { !store.data.settings.summaryTime.isEmpty }
    private var time: Date {
        let t = Reminders.parse(store.data.settings.summaryTime) ?? (20, 0)
        return Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: Date()) ?? Date()
    }

    var body: some View {
        Section {
            if let problem = store.reminderProblem { Text(problem).font(.footnote).accessibilityIdentifier("reminders-problem") }
            Toggle("Lugn sammanfattning kvällen före", isOn: Binding(get: { on }, set: { v in change { $0.summaryTime = v ? "20:00" : "" } })).accessibilityIdentifier("reminders-on")
            if on {
                DatePicker("Klockan", selection: Binding(get: { time }, set: { d in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                    change { $0.summaryTime = String(format: "%02d:%02d", c.hour ?? 20, c.minute ?? 0) }
                }), displayedComponents: .hourAndMinute).accessibilityIdentifier("reminders-time")
                Toggle("Visa på den här enheten", isOn: Binding(get: { store.device.summaryHere }, set: { store.device.summaryHere = $0; Task { await AllNotices.reschedule(store) } })).accessibilityIdentifier("reminders-here")
                if store.device.summaryHere && status == .notDetermined {
                    Text("Appen vill kunna visa en kort påminnelse kvällen före en dag då något är att göra. Den säger bara hur många saker det är — aldrig vad.").font(.footnote)
                    Button { Task { _ = await SummaryNotifier.askPermission(); await load(); await AllNotices.reschedule(store) } } label: { Label("Tillåt påminnelser", systemImage: "bell") }
                        .buttonStyle(MainButtonStyle(module: Modules.module("tandvard"))).accessibilityIdentifier("reminders-allow")
                } else if store.device.summaryHere && status == .denied {
                    Text("Påminnelser är avstängda för appen i enhetens inställningar.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Toggle("Stark sol på morgonen", isOn: Binding(get: { store.device.uvMorning }, set: { v in
                store.device.uvMorning = v
                Task {
                    if v && status == .notDetermined { _ = await SummaryNotifier.askPermission(); await load(); await AllNotices.reschedule(store) }
                    else { await UVNotifier.reschedule(store) }
                }
            })).accessibilityIdentifier("reminders-uv")
            Text("Klockan 08:00 en kort påminnelse när UV-prognosen för din plats är stark. Gäller bara den här enheten.").font(.footnote).foregroundStyle(.secondary)
            Stepper(value: Binding(get: { store.data.settings.boosterNoticeDays }, set: { v in change { $0.boosterNoticeDays = v } }), in: 1...180) {
                Text("Säg till \(String(store.data.settings.boosterNoticeDays)) dagar innan en påfyllnadsdos")
            }.accessibilityIdentifier("reminders-booster")
            Text("Påminnelsen på låsskärmen innehåller aldrig något om vad det gäller: ”Du har 2 saker i morgon.” Tryck på den så öppnas appen, som först ber om upplåsning.").font(.footnote).foregroundStyle(.secondary)
        } header: { SettingsHeader(text: "Påminnelser", part: "tandvard") }
        .task { await load() }
        .onChange(of: phase) { _, now in if now == .active { Task { await load() } } }     // back from the device's Settings
    }

    private func change(_ f: @escaping (inout AppSettings) -> Void) { store.updateSettings(f); refresh() }
    private func refresh() { Task { await SummaryNotifier.reschedule(store) } }
    private func load() async { status = await SummaryNotifier.status() }
}

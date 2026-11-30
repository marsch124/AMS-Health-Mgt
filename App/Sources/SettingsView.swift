import SwiftUI
import HealthCore

/// Settings, a sheet. The order is the owner's: people, this device, lock, the papers folder, iCloud, safety copies,
/// export, change log, reminders, reading / devices / Notion, about. Each section lives in its own Settings*.swift file.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showNotion = false
    var body: some View {
        NavigationStack {
            Form {
                SettingsPeopleSection()
                // The Notion page brings its own Avbryt / Klar, so it opens as a sheet. Directly under the people: it was hard to find at the bottom.
                Section { Button("Importera från Notion") { showNotion = true }.accessibilityIdentifier("settings-notion") } header: { SettingsHeader(text: "Importera", part: "tidslinje") }
                SettingsDeviceSection()
                SettingsLockSection()
                SettingsPapersSection()
                SettingsCloudSection()
                SettingsBackupsSection()
                SettingsExportSection()
                SettingsLogSection()
                SettingsRemindersSection()
                // These two bring their own sections (a section inside a section draws wrongly).
                ReadingSettingsSection()
                DevicesSettingsSection()
                SettingsAboutSection()
            }
            .formStyle(.grouped)
            .pictureScroll()
            .navigationTitle("Inställningar")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.accessibilityIdentifier("settings-done") } }
            .sheet(isPresented: $showNotion) { NotionImportView() }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 560, minHeight: 620)
        #endif
    }
}

enum AppVersion {
    static var shown: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }
}

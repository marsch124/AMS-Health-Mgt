import SwiftUI
import HealthCore

// Om: the version, the guide, what's new, the disclaimer, and how long this test build opens.

/// When this build was made: the date of the app's own executable.
enum AppBuild {
    /// Read once: the file does not change while the app runs.
    static let date: Date = {
        guard let url = Bundle.main.executableURL, let v = try? url.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey]) else { return Date() }
        return v.contentModificationDate ?? v.creationDate ?? Date()
    }()
}

struct SettingsAboutSection: View {
    var body: some View {
        Section {
            LabeledContent("Version", value: AppVersion.shown).accessibilityIdentifier("version")
            Text(BuildExpiry.line(built: AppBuild.date)).font(.footnote).accessibilityIdentifier("expiry-line")
            NavigationLink("Så fungerar det") { GuideView() }.accessibilityIdentifier("settings-guide")
            NavigationLink("Nyheter") { WhatsNewView() }.accessibilityIdentifier("settings-whatsnew")
            Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary)
        } header: { SettingsHeader(text: "Om", part: "dokument") }
    }
}

/// A clear line on the first screen from 15 days before this test build stops opening; nothing before that.
struct ExpiryNotice: View {
    var body: some View {
        if let text = BuildExpiry.warning(built: AppBuild.date) {
            Label(text, systemImage: "clock.badge.exclamationmark")
                .font(.footnote)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: Look.corner))
                .accessibilityIdentifier("expiry-notice")
        }
    }
}

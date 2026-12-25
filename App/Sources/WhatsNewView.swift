import SwiftUI
import HealthCore

/// "Nyheter": every version, newest first, grouped by part, one line each. The texts are in HealthCore's `Guide.releases`.
struct WhatsNewView: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        List {
            ForEach(Guide.releases) { release in
                Section {
                    Text(release.intro).font(.subheadline).foregroundStyle(.secondary)
                    ForEach(release.groups.filter(\.ready)) { group in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(group.title).font(.headline)
                            ForEach(Array(group.lines.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Circle().fill(Color.secondary).frame(width: 5, height: 5).offset(y: -2)
                                    Text(line).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text(verbatim: "Version \(release.version) · \(release.date)").font(.footnote.weight(.semibold))
                }
                .accessibilityIdentifier("whatsnew-\(release.version)")
            }
        }
        .pictureScroll()
        .pageGround()
        .navigationTitle("Nyheter")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .accessibilityIdentifier("whatsnew-view")
    }
}

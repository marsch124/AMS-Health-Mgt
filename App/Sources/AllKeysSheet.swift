import SwiftUI
import HealthCore
import AMSKeys

/// 1.5.5: the shared All keys window (AMS-Keys) in Swedish. ⇧⌘? (Hjälp ▸ Visa alla tangenter) opens it. The keys are
/// fixed, so there is no settings button. Hjälp opens "Så fungerar det" in a sheet of its own.
struct AllKeysSheet: View {
    @Binding var isShown: Bool
    @State private var how = false

    var body: some View {
        KeysWindow(groups: AllKeysSv.cards.map { c in
                       KeysGroup(title: c.title, rows: c.lines.map { KeysRow(id: $0.id, symbol: $0.symbol, title: $0.title, key: $0.key) })
                   },
                   tint: .green,
                   openHelp: { how = true },
                   done: { isShown = false })
        .keysLabels(.swedish)
        #if !os(macOS)
        .presentationSizing(.page)
        #endif
        .sheet(isPresented: $how) {
            NavigationStack {
                GuideView()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klar") { how = false } } }
            }
            #if os(macOS)
            .frame(minWidth: 520, minHeight: 600)
            #endif
        }
    }
}

extension Notification.Name {
    static let showKeys = Notification.Name("showKeys")
}

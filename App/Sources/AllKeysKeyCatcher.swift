import SwiftUI
#if os(macOS)
import AppKit
#endif

/// 1.5.6: ⇧⌘? opens the All keys window. macOS keeps ⇧⌘? for its own "open the Help menu" and takes it before a menu item
/// is asked, so Hjälp ▸ Visa alla tangenter never got the key (1.5.5 said ⌘?). On the Mac the key is caught here, ahead of the menus.
struct AllKeysKeyCatcher: ViewModifier {
    #if os(macOS)
    @State private var monitor: Any?
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock)
                    let key = event.charactersIgnoringModifiers
                    if flags == [.command, .shift], key == "?" || key == "/" {
                        NotificationCenter.default.post(name: .showKeys, object: nil)
                        // The Mac also opens its Help menu for ⇧⌘?; close it again so it does not take the window's keys.
                        for delay in [0.0, 0.05, 0.2] {
                            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { NSApp.helpMenu?.cancelTracking(); NSApp.mainMenu?.cancelTracking() }
                        }
                        return nil
                    }
                    return event
                }
            }
            .onDisappear { if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil }
        #else
        content
        #endif
    }
}

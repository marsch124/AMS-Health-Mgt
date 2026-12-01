#if DEBUG && os(macOS)
import AppKit

/// "-keyProbe:<return|cmdreturn|escape>" with "-keyProbeFile:<result file>" and a sheet shown by "-show:<key>":
/// after the sheet is up, types "abc" into its first text view, sends the REAL key event to the sheet window (in this
/// process — nothing is taken from the screen), and writes whether the sheet is still open and what the box holds.
/// Proof for "Enter never saves · ⌘Retur sparar · Esc avbryter" on the Mac.
enum KeyProbe {
    static func runIfAsked() {
        guard let key = RunMode.value("keyProbe"), let file = RunMode.value("keyProbeFile") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            guard let sheet = NSApp.windows.first(where: { $0.sheetParent != nil }) else { write(file, "FAIL no sheet"); return }
            guard let box = firstTextView(in: sheet.contentView) else { write(file, "FAIL no text view"); return }
            sheet.makeFirstResponder(box)
            box.insertText("abc", replacementRange: box.selectedRange())
            let flags: NSEvent.ModifierFlags = key == "cmdreturn" ? .command : []
            let code: UInt16 = key == "escape" ? 53 : 36
            let chars = key == "escape" ? "\u{1b}" : "\r"
            guard let down = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                                              windowNumber: sheet.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars,
                                              isARepeat: false, keyCode: code) else { write(file, "FAIL no event"); return }
            var how = ""
            if key == "cmdreturn" {
                sheet.makeKey()
                if sheet.performKeyEquivalent(with: down) { how = "window" }
                else if NSApp.mainMenu?.performKeyEquivalent(with: down) == true { how = "menu" }
                else { NSApp.sendEvent(down); how = "app" }
            } else { sheet.sendEvent(down) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let open = NSApp.windows.contains { $0.sheetParent != nil && $0.isVisible }
                let text = open ? (firstTextView(in: NSApp.windows.first { $0.sheetParent != nil }?.contentView)?.string ?? "?") : ""
                write(file, "key=\(key) via=\(how) sheetOpen=\(open) box=\(text.replacingOccurrences(of: "\n", with: "⏎"))")
                exit(0)
            }
        }
    }
    private static func firstTextView(in view: NSView?) -> NSTextView? {
        guard let view else { return nil }
        if let t = view as? NSTextView, t.isEditable { return t }
        for s in view.subviews { if let t = firstTextView(in: s) { return t } }
        return nil
    }
    private static func write(_ file: String, _ line: String) { try? (line + "\n").write(toFile: file, atomically: true, encoding: .utf8) }
}
#endif

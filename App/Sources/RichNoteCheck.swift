#if DEBUG
import SwiftUI
import HealthCore

/// The rich-note check: the app's REAL editor conversion (`RichNoteBridge`) run without any window — notes through
/// AttributedString and back, and typing / the format buttons / Return simulated on the editor's own text and selection.
/// Start a debug build with `-richNoteCheck:<file>` (a relative path is inside the app's home folder): one PASS/FAIL line
/// per check, then the app quits (exit code = the number of failures). Invented words only.
@MainActor
enum RichNoteCheck {
    static func runIfAsked() {
        guard let out = RunMode.value("richNoteCheck") else { return }
        var lines: [String] = []
        var fails = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            lines.append((ok ? "PASS  " : "FAIL  ") + name + (ok || detail.isEmpty ? "" : "  — " + detail))
            if !ok { fails += 1 }
        }
        let ctx = EnvironmentValues().fontResolutionContext
        #if os(macOS)
        lines.append("platform macOS · body \(RichNoteBridge.bodySize(ctx)) pt")
        #else
        lines.append("platform iOS · body \(RichNoteBridge.bodySize(ctx)) pt")
        #endif

        // 1. Stored note → editor → stored note.
        let notes = [
            "", "Värker i trappor.", "Första raden\n\nTredje raden\n", "   indraget\n\tflik", "Åsa, Örjan och Ängelholm – smörgås.",
            "5 * 3 = 15 och C++", "- mjölk\n- bröd", "# Inför samtalet\nSov **dåligt** tre *nätter*.\n- punkt med ++under++ och ~~struket~~\n- [ ] Ring vårdcentralen\n- [x] Boka tid",
            "**fet *fet och kursiv*** vanlig", "\\*inte kursiv\\*", "\\- inte en punkt", "#hashtag", "- [ ] ", "- ",
        ]
        for n in notes {
            let canonical = RichNote.text(RichNote.parse(n))
            let back = RichNoteBridge.string(RichNoteBridge.attributed(n), ctx)
            check("round trip \(n.debugDescription.prefix(40))", back == canonical, "got \(back.debugDescription)")
            check("untouched stays byte for byte \(n.debugDescription.prefix(30))", RichNoteBridge.write(RichNoteBridge.attributed(n), original: n, ctx: ctx) == n)
        }
        let oldBullet = "• skrivet med punkt förr"
        check("an old line starting with • is not rewritten when untouched",
              RichNoteBridge.write(RichNoteBridge.attributed(oldBullet), original: oldBullet, ctx: ctx) == oldBullet)

        // 2. Typing, the buttons and Return, on the editor's own text and selection.
        var a = AttributedString()
        var sel = AttributedTextSelection(insertionPoint: a.startIndex)
        func type(_ s: String) {
            for ch in s {
                let old = a
                a.replaceSelection(&sel, withCharacters: String(ch))
                RichNoteBridge.afterEdit(old: old, &a, &sel, ctx)
            }
        }
        func now() -> String { RichNoteBridge.string(a, ctx) }
        type("Hej ")
        RichNoteBridge.toggle(\.bold, &a, &sel, ctx)
        check("Fet with no selection is on for the next words", RichNoteBridge.isOn(\.bold, a, sel, ctx))
        type("fet")
        RichNoteBridge.toggle(\.bold, &a, &sel, ctx)
        type(" text")
        check("bold typed words", now() == "Hej **fet** text", now().debugDescription)
        type("\nandra raden")
        check("Return makes a new plain line", now() == "Hej **fet** text\nandra raden", now().debugDescription)
        type("\n")
        RichNoteBridge.toggleKind(.bullet, &a, &sel, ctx)
        type("mjölk\nbröd\n")
        check("Return after a bullet continues the list", now() == "Hej **fet** text\nandra raden\n- mjölk\n- bröd\n- ", now().debugDescription)
        type("\n")
        check("Return on an empty bullet ends the list", now() == "Hej **fet** text\nandra raden\n- mjölk\n- bröd\n", now().debugDescription)
        RichNoteBridge.toggleKind(.action, &a, &sel, ctx)
        type("Ring vården & boka\n")
        check("Return after an action starts the next action", now().hasSuffix("- [ ] Ring vården & boka\n- [ ] "), now().debugDescription)
        type("\n")
        RichNoteBridge.toggleKind(.heading, &a, &sel, ctx)
        type("Rubrik\nefter")
        check("a heading line and plain text after it", now().hasSuffix("\n# Rubrik\nefter"), now().debugDescription)
        // Select "andra" and make it italic + underlined, then strike "efter".
        let str = String(a.characters)
        if let r = str.range(of: "andra") {
            let lo = a.characters.index(a.startIndex, offsetBy: str.distance(from: str.startIndex, to: r.lowerBound))
            let hi = a.characters.index(lo, offsetBy: 5)
            sel = AttributedTextSelection(range: lo..<hi)
            RichNoteBridge.toggle(\.italic, &a, &sel, ctx)
            RichNoteBridge.toggle(\.underline, &a, &sel, ctx)
            check("Kursiv on a selection is shown as on", RichNoteBridge.isOn(\.italic, a, sel, ctx))
        }
        check("italic + underline on a selected word", now().contains("\n*++andra++* raden\n") || now().contains("\n++*andra*++ raden\n"), now().debugDescription)
        sel = AttributedTextSelection(insertionPoint: a.characters.index(a.startIndex, offsetBy: String(a.characters).count))
        RichNoteBridge.toggle(\.strike, &a, &sel, ctx)
        type(" slut")
        check("Genomstruken for the next words", now().hasSuffix("efter ~~slut~~") || now().hasSuffix("efter~~ slut~~") , now().debugDescription)
        // Punktlista twice = back to plain; the cursor line only.
        let before = now()
        RichNoteBridge.toggleKind(.bullet, &a, &sel, ctx); RichNoteBridge.toggleKind(.bullet, &a, &sel, ctx)
        check("Punktlista twice gives the line back", now() == before, now().debugDescription)
        let typed = now()
        check("the typed note reads back the same through the store string", RichNoteBridge.string(RichNoteBridge.attributed(typed), ctx) == typed)
        check("PARAGON: the typed action is found", RichNote.actions(typed).first?.text == "Ring vården & boka")
        if let act = RichNote.actions(typed).first {
            let sent = RichNote.markSent(typed, line: act.index)
            check("PARAGON: marked as sent, shown as ☑ in the editor", String(RichNoteBridge.attributed(sent).characters).contains("☑ Ring vården & boka"))
        }
        lines.append("typed note: \(typed.debugDescription)")

        // 3. Fast typing: several Returns arrive as ONE change (seen on the simulator) — handled as if typed one by one.
        var b = RichNoteBridge.attributed("- mjölk")
        var bsel = AttributedTextSelection(insertionPoint: b.endIndex)
        let bold = b
        b.replaceSelection(&bsel, withCharacters: "\nbröd\n\nslut")
        RichNoteBridge.afterEdit(old: bold, &b, &bsel, ctx)
        check("fast typing: two Returns in one change continue, then end the list", RichNoteBridge.string(b, ctx) == "- mjölk\n- bröd\nslut",
              RichNoteBridge.string(b, ctx).debugDescription)
        if case .insertionPoint(let i) = bsel.indices(in: b) {
            check("fast typing: the cursor stays after the typed words", b.characters.distance(from: b.startIndex, to: i) == b.characters.count)
        } else { check("fast typing: the cursor stays after the typed words", false, "a range") }

        lines.append(fails == 0 ? "ALL PASS" : "\(fails) FAILED")
        let url = out.hasPrefix("/") ? URL(fileURLWithPath: out) : URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(out)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        exit(Int32(fails))
    }
}
#endif

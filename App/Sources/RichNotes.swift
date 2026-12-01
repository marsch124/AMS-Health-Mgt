import SwiftUI
import HealthCore
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// MARK: - 🚨 "Enter never saves" — read this before you touch a sheet (0.8.1, the owner: "Enter shall not save.")
//
// WHY Return saved on the Mac until 0.8.1: a Button in `ToolbarItem(placement: .confirmationAction)` becomes the sheet's
// DEFAULT button on macOS — SwiftUI gives it the Return key by itself, with no `.keyboardShortcut` written anywhere. A
// many-line `TextField(…, axis: .vertical)` on the Mac does not keep Return for a new line (Option-Return makes one), so
// Return went on to the default button: Spara. (`.keyboardShortcut(.defaultAction)` or `.onSubmit { save() }` do the same.)
//
// THE FIX, in every sheet with Avbryt / Spara:
//
//     ToolbarItem(placement: .cancellationAction) {
//         Button { dismiss() } label: { Label("Avbryt", systemImage: "xmark") }
//             .keyboardShortcut(.cancelAction)                         // Escape = Avbryt (unchanged)
//     }
//     ToolbarItem(placement: .confirmationAction) {
//         Button(action: save) { Label("Spara", systemImage: "checkmark") }
//             .saveKey()                                               // = .keyboardShortcut(.return, modifiers: .command)
//             .disabled(!canSave)
//     }
//
// `.saveKey()` sits ON the Spara button: a button's own shortcut replaces the Return that the placement would give it, so
// ⌘Return saves and plain Return reaches the text box (a new line) or does nothing (one-line box). Never add
// `.keyboardShortcut(.defaultAction)` or `.onSubmit { save() }`. A sheet whose Spara is not a toolbar button uses
// `.saveKey(save, disabled: !canSave)` on its content (an invisible ⌘Return button). Every note box is a `RichNoteRow` /
// `RichNoteEditor` (a real text view: Return is always a new line) and says the keys in grey under itself.

extension View {
    /// On a Spara button: ⌘Return saves, plain Return never does (see the comment block above).
    func saveKey() -> some View { keyboardShortcut(.return, modifiers: .command) }

    /// For a sheet whose Spara is not a toolbar button: an invisible ⌘Return button that runs `action`.
    func saveKey(_ action: @escaping () -> Void, disabled: Bool) -> some View {
        background {
            Button("Spara", action: action).keyboardShortcut(.return, modifiers: .command).disabled(disabled)
                .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true).allowsHitTesting(false)
        }
    }
}

// MARK: - The one place where the editor's text ⇄ the stored string

/// The editor shows a note WYSIWYG: a heading is a larger bold font, a bullet starts with "• ", an action with "☐ " (in
/// PARAGON: "☑ "); bold / italic through the font, underline / strike through their own attributes. These are the only
/// things read back — anything else a paste brings (colours, other fonts' families) is dropped on saving.
/// Everything between `AttributedString` and `RichNote` happens HERE and is checked by `-richNoteCheck` (RichNoteCheck.swift).
enum RichNoteBridge {
    struct Style: Equatable {
        var heading = false, bold = false, italic = false, underline = false, strike = false
    }

    typealias FontKey = AttributeScopes.SwiftUIAttributes.FontAttribute
    typealias UnderlineKey = AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute
    typealias StrikeKey = AttributeScopes.SwiftUIAttributes.StrikethroughStyleAttribute

    static func prefix(_ k: RichNote.Kind) -> String {
        switch k { case .bullet: "• "; case .action: "☐ "; case .actionSent: "☑ "; default: "" }
    }
    static let listKinds: [RichNote.Kind] = [.bullet, .action, .actionSent]

    static func font(_ s: Style) -> Font {
        var f: Font = s.heading ? .title3.bold() : (s.bold ? .body.bold() : .body)
        if s.italic { f = f.italic() }
        return f
    }

    static func bodySize(_ ctx: Font.Context) -> CGFloat { Font.body.resolve(in: ctx).pointSize }

    static func style(_ c: AttributeContainer, _ ctx: Font.Context) -> Style {
        var s = Style()
        if let f = c[FontKey.self] {
            let r = f.resolve(in: ctx)
            s.bold = r.isBold; s.italic = r.isItalic; s.heading = r.pointSize > bodySize(ctx) + 1
        } else {
            #if os(macOS)
            if let f = c[AttributeScopes.AppKitAttributes.FontAttribute.self] {
                let t = f.fontDescriptor.symbolicTraits
                s.bold = t.contains(.bold); s.italic = t.contains(.italic)
                s.heading = f.pointSize > NSFont.preferredFont(forTextStyle: .body).pointSize + 1
            }
            #else
            if let f = c[AttributeScopes.UIKitAttributes.FontAttribute.self] {
                let t = f.fontDescriptor.symbolicTraits
                s.bold = t.contains(.traitBold); s.italic = t.contains(.traitItalic)
                s.heading = f.pointSize > UIFont.preferredFont(forTextStyle: .body).pointSize + 1
            }
            #endif
        }
        s.underline = c[UnderlineKey.self] != nil
        s.strike = c[StrikeKey.self] != nil
        #if os(macOS)
        if let u = c[AttributeScopes.AppKitAttributes.UnderlineStyleAttribute.self], u != [] { s.underline = true }
        if let u = c[AttributeScopes.AppKitAttributes.StrikethroughStyleAttribute.self], u != [] { s.strike = true }
        #else
        if let u = c[AttributeScopes.UIKitAttributes.UnderlineStyleAttribute.self], u != [] { s.underline = true }
        if let u = c[AttributeScopes.UIKitAttributes.StrikethroughStyleAttribute.self], u != [] { s.strike = true }
        #endif
        return s
    }

    static func container(_ s: Style) -> AttributeContainer {
        var c = AttributeContainer()
        c[FontKey.self] = font(s)
        if s.underline { c[UnderlineKey.self] = .single }
        if s.strike { c[StrikeKey.self] = .single }
        return c
    }

    /// Sets `s` on a container the editor hands over (typing attributes or a selected stretch).
    static func apply(_ s: Style, to c: inout AttributeContainer) {
        c[FontKey.self] = font(s)
        c[UnderlineKey.self] = s.underline ? .single : nil
        c[StrikeKey.self] = s.strike ? .single : nil
        #if os(macOS)
        c[AttributeScopes.AppKitAttributes.FontAttribute.self] = nil
        c[AttributeScopes.AppKitAttributes.UnderlineStyleAttribute.self] = nil
        c[AttributeScopes.AppKitAttributes.StrikethroughStyleAttribute.self] = nil
        #else
        c[AttributeScopes.UIKitAttributes.FontAttribute.self] = nil
        c[AttributeScopes.UIKitAttributes.UnderlineStyleAttribute.self] = nil
        c[AttributeScopes.UIKitAttributes.StrikethroughStyleAttribute.self] = nil
        #endif
    }

    private static func piece(_ text: String, _ s: Style) -> AttributedString { AttributedString(text, attributes: container(s)) }

    // MARK: String → editor

    static func attributed(_ text: String) -> AttributedString { attributed(RichNote.parse(text)) }

    static func attributed(_ lines: [RichNote.Line]) -> AttributedString {
        var out = AttributedString()
        for (i, l) in lines.enumerated() {
            let heading = l.kind == .heading
            if i > 0 { out += piece("\n", Style(heading: lines[i - 1].kind == .heading)) }
            let p = prefix(l.kind)
            if !p.isEmpty { out += piece(p, Style()) }
            for r in l.runs {
                out += piece(r.text, Style(heading: heading, bold: heading ? false : r.bold, italic: r.italic, underline: r.underline, strike: r.strike))
            }
        }
        return out
    }

    // MARK: Editor → string

    static func lines(_ a: AttributedString, _ ctx: Font.Context) -> [RichNote.Line] {
        var segs: [[(String, Style)]] = [[]]
        for run in a.runs {
            let st = style(run.attributes, ctx)
            let text = String(a[run.range].characters)
            for (i, part) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                if i > 0 { segs.append([]) }
                if !part.isEmpty { segs[segs.count - 1].append((String(part), st)) }
            }
        }
        return segs.map(line)
    }

    private static func line(_ segsIn: [(String, Style)]) -> RichNote.Line {
        var segs = segsIn
        let full = segs.map(\.0).joined()
        var kind = RichNote.Kind.plain
        if let k = listKinds.first(where: { full.hasPrefix(prefix($0)) }) {
            kind = k
            var drop = prefix(k).count
            while drop > 0, !segs.isEmpty {
                let n = min(drop, segs[0].0.count)
                segs[0].0 = String(segs[0].0.dropFirst(n)); drop -= n
                if segs[0].0.isEmpty { segs.removeFirst() }
            }
        } else if segs.first(where: { !$0.0.trimmingCharacters(in: .whitespaces).isEmpty })?.1.heading == true {
            kind = .heading
        }
        var runs: [RichNote.Run] = []
        for (t, s) in segs {
            let r = RichNote.Run(t, bold: kind == .heading ? false : s.bold, italic: s.italic, underline: s.underline, strike: s.strike)
            if let last = runs.last, last.bold == r.bold, last.italic == r.italic, last.underline == r.underline, last.strike == r.strike {
                runs[runs.count - 1].text += t
            } else { runs.append(r) }
        }
        return RichNote.Line(kind: kind, runs: runs)
    }

    static func string(_ a: AttributedString, _ ctx: Font.Context) -> String { RichNote.text(lines(a, ctx)) }

    /// What the editor writes back: an untouched note stays byte for byte the string it was (even where the editor
    /// would write it a little differently, e.g. an old plain line that starts with "• ").
    static func write(_ a: AttributedString, original: String, ctx: Font.Context) -> String {
        let now = string(a, ctx)
        return now == string(attributed(original), ctx) ? original : now
    }

    // MARK: Editing — the toolbar and Enter

    private static func offset(_ i: AttributedString.Index, in a: AttributedString) -> Int { a.characters.distance(from: a.startIndex, to: i) }
    private static func index(_ n: Int, in a: AttributedString) -> AttributedString.Index {
        a.characters.index(a.startIndex, offsetBy: max(0, min(n, a.characters.count)))
    }

    /// The selection as character offsets (start, end); an insertion point has start == end.
    static func span(_ sel: AttributedTextSelection, in a: AttributedString) -> (Int, Int) {
        switch sel.indices(in: a) {
        case .insertionPoint(let i): let o = offset(i, in: a); return (o, o)
        case .ranges(let rs):
            let all = rs.ranges
            guard let lo = all.map(\.lowerBound).min(), let hi = all.map(\.upperBound).max() else { return (0, 0) }
            return (offset(lo, in: a), offset(hi, in: a))
        }
    }

    static func isOn(_ key: WritableKeyPath<Style, Bool>, _ a: AttributedString, _ sel: AttributedTextSelection, _ ctx: Font.Context) -> Bool {
        let (s, e) = span(sel, in: a)
        if s == e { return style(sel.typingAttributes(in: a), ctx)[keyPath: key] }
        var any = false
        for c in sel.attributes(in: a) { any = true; if !style(c, ctx)[keyPath: key] { return false } }
        return any
    }

    /// Fet / Kursiv / Understruken / Genomstruken: on the selected words, or on what is typed next.
    static func toggle(_ key: WritableKeyPath<Style, Bool>, _ a: inout AttributedString, _ sel: inout AttributedTextSelection, _ ctx: Font.Context) {
        let on = isOn(key, a, sel, ctx)
        let (s, e) = span(sel, in: a)
        if s == e {
            var t = sel.typingAttributes(in: a)
            var st = style(t, ctx); st[keyPath: key] = !on; apply(st, to: &t)
            sel = AttributedTextSelection(insertionPoint: index(s, in: a), typingAttributes: t)
            return
        }
        a.transformAttributes(in: &sel) { c in
            var st = style(c, ctx); st[keyPath: key] = !on; apply(st, to: &c)
        }
    }

    /// The kind of the line the cursor stands in (for the Rubrik / Punktlista / Åtgärd buttons' look).
    static func kindAtCursor(_ a: AttributedString, _ sel: AttributedTextSelection, _ ctx: Font.Context) -> RichNote.Kind {
        let (s, _) = span(sel, in: a)
        let ls = lines(a, ctx)
        let n = lineNumber(of: s, in: String(a.characters))
        return ls.indices.contains(n) ? ls[n].kind : .plain
    }

    private static func lineNumber(of off: Int, in s: String) -> Int { s.prefix(off).filter { $0 == "\n" }.count }

    /// Rubrik / Punktlista / Åtgärd: every line the selection touches gets that kind, or loses it when all have it.
    static func toggleKind(_ k: RichNote.Kind, _ a: inout AttributedString, _ sel: inout AttributedTextSelection, _ ctx: Font.Context) {
        var ls = lines(a, ctx)
        let text = String(a.characters)
        let (s, e) = span(sel, in: a)
        let first = lineNumber(of: s, in: text), last = max(first, lineNumber(of: e, in: text))
        let touched = (first...last).filter { ls.indices.contains($0) }
        let same: (RichNote.Kind) -> Bool = { k == .action ? ($0 == .action || $0 == .actionSent) : $0 == k }
        let off = touched.allSatisfy { same(ls[$0].kind) }
        // Where the cursor stood, counted in the line's words (after its "• ").
        let oldLines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let startOfLine = oldLines.prefix(first).reduce(0) { $0 + $1.count + 1 }
        let col = max(0, s - startOfLine - prefix(ls.indices.contains(first) ? ls[first].kind : .plain).count)
        for i in touched {
            ls[i].kind = off ? .plain : k
            if k == .heading, !off { for r in ls[i].runs.indices { ls[i].runs[r].bold = false } }
        }
        a = attributed(ls)
        let newText = String(a.characters).split(separator: "\n", omittingEmptySubsequences: false)
        let newStart = newText.prefix(first).reduce(0) { $0 + $1.count + 1 }
        if s == e {
            let p = ls.indices.contains(first) ? prefix(ls[first].kind).count : 0
            let lineLen = newText.indices.contains(first) ? newText[first].count : 0
            // An empty line made a heading has no letters to carry the big font yet: the next typed words get it.
            let typing = container(Style(heading: ls.indices.contains(first) && ls[first].kind == .heading))
            sel = AttributedTextSelection(insertionPoint: index(newStart + min(p + col, lineLen), in: a), typingAttributes: typing)
        } else {
            let newEnd = newText.prefix(last + 1).reduce(0) { $0 + $1.count + 1 } - 1
            sel = AttributedTextSelection(range: index(newStart, in: a)..<index(max(newStart, newEnd), in: a))
        }
    }

    /// Called after every change the person makes. For every new line ("Return") in what was just typed — one or several,
    /// since fast typing or the keyboard's own correction can arrive as one change — in order, as if typed one by one:
    /// after a bullet / action line the next line starts with "• " / "☐ "; Return on an empty one ends the list (the line
    /// becomes an empty plain line); after a heading, the next words are typed as plain text. True when it changed the text.
    @discardableResult
    static func afterEdit(old: AttributedString, _ a: inout AttributedString, _ sel: inout AttributedTextSelection, _ ctx: Font.Context) -> Bool {
        let o = Array(old.characters), n = Array(a.characters)
        var p = 0
        while p < min(o.count, n.count), o[p] == n[p] { p += 1 }
        var q = 0
        while q < min(o.count, n.count) - p, o[o.count - 1 - q] == n[n.count - 1 - q] { q += 1 }
        let newLines = (p..<(n.count - q)).filter { n[$0] == "\n" }
        guard !newLines.isEmpty else { return false }
        let body = container(Style())
        // What stood after the cursor before the typing: the words a Return carries down (typed one by one, each Return
        // saw exactly these after it).
        var after = o.count - q
        while after < o.count, o[after] != "\n" { after += 1 }
        let carried = String(o[(o.count - q)..<after])
        var delta = 0, changed = false, plainNext = false
        for x in newLines {
            let cur = x + delta
            let c = Array(a.characters)
            var s = cur
            while s > 0, c[s - 1] != "\n" { s -= 1 }
            let ended = String(c[s..<cur])
            var rest = cur + 1
            while rest < c.count, c[rest] != "\n" { rest += 1 }
            let following = String(c[(cur + 1)..<rest])
            guard let k = listKinds.first(where: { ended.hasPrefix(prefix($0)) }) else {
                plainNext = s < cur && carried.isEmpty
                    && style(a[index(s, in: a)..<index(cur, in: a)].runs.first?.attributes ?? AttributeContainer(), ctx).heading
                continue
            }
            plainNext = false
            if ended == prefix(k), carried.isEmpty {
                a.removeSubrange(index(s, in: a)..<index(cur + 1, in: a))
                delta -= cur + 1 - s; changed = true
                continue
            }
            if listKinds.contains(where: { following.hasPrefix(prefix($0)) }) { continue }   // a pasted line that has its own
            let next = prefix(k == .actionSent ? .action : k)
            a.insert(AttributedString(next, attributes: body), at: index(cur + 1, in: a))
            delta += next.count; changed = true
        }
        if changed || plainNext {
            sel = AttributedTextSelection(insertionPoint: index(n.count - q + delta, in: a), typingAttributes: body)
        }
        return changed
    }
}

// MARK: - The note box

/// The box a note is typed in: WYSIWYG, a compact row of format buttons above it, the keys in grey under it.
/// Identifiers: `<id>` = the text box; `<id>-bold`, `-italic`, `-underline`, `-strike`, `-heading`, `-bullet`, `-action`.
struct RichNoteEditor: View {
    @Binding var text: String
    let module: Module
    var minLines: Int = 3
    let id: String

    init(text: Binding<String>, module: Module, minLines: Int = 3, id: String) {
        self._text = text; self.module = module; self.minLines = minLines; self.id = id
    }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.fontResolutionContext) private var ctx
    @State private var rich = AttributedString()
    @State private var selection = AttributedTextSelection()
    @State private var original: String?
    @State private var written: String?
    @State private var busy = false
    @FocusState private var focused: Bool

    static var keysLine: String {
        #if os(macOS)
        "⌘Retur sparar · Retur ger ny rad · Esc avbryter · ⌘B fet · ⌘I kursiv · ⌘U understruken"
        #else
        "Retur ger ny rad. Spara med knappen Spara."
        #endif
    }

    private var ink: Color { module.ink(scheme) }
    private var lineHeight: CGFloat {
        #if os(macOS)
        17
        #else
        22
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            toolRow
            TextEditor(text: $rich, selection: $selection)
                .font(.body)
                .focused($focused)
                .scrollContentBackground(.hidden)
                .frame(minHeight: CGFloat(minLines) * lineHeight + 8)
                .padding(.horizontal, 4).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 8).fill(boxFill))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(focused ? ink.opacity(0.7) : Color.secondary.opacity(0.35)))
                .accessibilityIdentifier(id)
                .onChange(of: rich) { old, new in edited(old: old) }
            Text(Self.keysLine).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id + "-keys")
        }
        .onAppear { if original == nil { load(text) } }
        .onChange(of: text) { _, new in if new != written { load(new) } }
    }

    private var boxFill: Color {
        #if os(macOS)
        Color(nsColor: .textBackgroundColor)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    private func load(_ s: String) {
        busy = true
        original = s; written = s
        rich = RichNoteBridge.attributed(s)
        DispatchQueue.main.async { busy = false }
    }

    private func edited(old: AttributedString) {
        guard !busy else { return }
        if RichNoteBridge.afterEdit(old: old, &rich, &selection, ctx) { return }   // the change above comes back here
        let s = RichNoteBridge.write(rich, original: original ?? "", ctx: ctx)
        if s != text { written = s; text = s }
    }

    // MARK: Buttons

    private var toolRow: some View {
        let kind = RichNoteBridge.kindAtCursor(rich, selection, ctx)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { styleButtons; kindButtons(kind); Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) { styleButtons; Spacer(minLength: 0) }
                HStack(spacing: 6) { kindButtons(kind); Spacer(minLength: 0) }
            }
        }
    }

    @ViewBuilder private var styleButtons: some View {
        styleButton(\.bold, "bold", "Fet", key: "b", suffix: "bold")
        styleButton(\.italic, "italic", "Kursiv", key: "i", suffix: "italic")
        styleButton(\.underline, "underline", "Understruken", key: "u", suffix: "underline")
        styleButton(\.strike, "strikethrough", "Genomstruken", key: nil, suffix: "strike")
    }

    @ViewBuilder private func kindButtons(_ kind: RichNote.Kind) -> some View {
        kindButton(.heading, "textformat.size", "Rubrik", on: kind == .heading, suffix: "heading")
        kindButton(.bullet, "list.bullet", "Punktlista", on: kind == .bullet, suffix: "bullet")
        kindButton(.action, Mark.noteAction.symbol, "Åtgärd", on: kind == .action || kind == .actionSent, suffix: "action")
    }

    private func styleButton(_ key: WritableKeyPath<RichNoteBridge.Style, Bool>, _ symbol: String, _ word: String, key letter: Character?, suffix: String) -> some View {
        let on = RichNoteBridge.isOn(key, rich, selection, ctx)
        let help = letter.map { "\(word) (⌘\(String($0).uppercased()))" } ?? word
        return Button {
            RichNoteBridge.toggle(key, &rich, &selection, ctx)
            focused = true
        } label: {
            ToolLabel(symbol: symbol, word: nil, on: on, ink: ink)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(letter.flatMap { focused ? KeyboardShortcut(KeyEquivalent($0), modifiers: .command) : nil })
        .help(help)
        .accessibilityLabel(word)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("\(id)-\(suffix)")
    }

    private func kindButton(_ k: RichNote.Kind, _ symbol: String, _ word: String, on: Bool, suffix: String) -> some View {
        Button {
            RichNoteBridge.toggleKind(k, &rich, &selection, ctx)
            focused = true
        } label: {
            ToolLabel(symbol: symbol, word: word, on: on, ink: ink)
        }
        .buttonStyle(.plain)
        .help(on ? "\(word): av för raden" : "\(word) för raden")
        .accessibilityLabel(word)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("\(id)-\(suffix)")
    }
}

/// One format button: the part's colour, filled while it is on.
private struct ToolLabel: View {
    let symbol: String
    let word: String?
    let on: Bool
    let ink: Color
    var body: some View {
        Group {
            if let word { Label(word, systemImage: symbol).labelStyle(.titleAndIcon) } else { Image(systemName: symbol) }
        }
        .font(.footnote.weight(.semibold))
        .lineLimit(1).fixedSize()
        .foregroundStyle(on ? Color.white : ink)
        .padding(.horizontal, word == nil ? 7 : 8).padding(.vertical, 4)
        .frame(minWidth: 30, minHeight: 26)
        .background(RoundedRectangle(cornerRadius: 7).fill(on ? ink : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(ink))
        .contentShape(Rectangle())
    }
}

// MARK: - A form row

/// The form row for a note: its label, then the box (Mac and iPhone alike). Replaces `TypingRow` + a many-line
/// `TextField` and `SinneTextRow`.
struct RichNoteRow: View {
    let label: String
    @Binding var text: String
    let module: Module
    var minLines: Int = 3
    let id: String
    init(_ label: String, text: Binding<String>, module: Module, minLines: Int = 3, id: String) {
        self.label = label; self._text = text; self.module = module; self.minLines = minLines; self.id = id
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
            RichNoteEditor(text: $text, module: module, minLines: minLines, id: id)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Showing a stored note

/// A stored note as it was formatted: headings larger and bold, bullets, action lines with their mark. With `onChange`,
/// an action not sent yet has the small button "Lägg i PARAGON": it opens PARAGON's capture link and marks the line.
/// `maxLines` (optional) shows only the first lines of a long note, for a card.
struct RichNoteView: View {
    let text: String
    let module: Module
    var context: String = ""
    var maxLines: Int? = nil
    var onChange: ((String) -> Void)? = nil
    init(text: String, module: Module, context: String = "", maxLines: Int? = nil, onChange: ((String) -> Void)? = nil) {
        self.text = text; self.module = module; self.context = context; self.maxLines = maxLines; self.onChange = onChange
    }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL

    var body: some View {
        let all = Array(RichNote.parse(text).enumerated())
        let shown = maxLines.map { Array(all.prefix($0)) } ?? all
        // A shortened note never hides an action line: the ones further down still show under the "…".
        let later = all.dropFirst(shown.count).filter { $0.element.kind == .action || $0.element.kind == .actionSent }
        VStack(alignment: .leading, spacing: 2) {
            ForEach(shown, id: \.offset) { i, line in row(i, line) }
            if shown.count + later.count < all.count {
                Text(verbatim: "…").foregroundStyle(.secondary)
            }
            ForEach(Array(later), id: \.offset) { i, line in row(i, line) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func row(_ i: Int, _ line: RichNote.Line) -> some View {
        switch line.kind {
        case .heading:
            Text(Self.words(line)).font(.headline).padding(.top, i == 0 ? 0 : 4)
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "•").foregroundStyle(module.ink(scheme))
                Text(Self.words(line)).frame(maxWidth: .infinity, alignment: .leading)
            }
        case .action, .actionSent:
            let sent = line.kind == .actionSent
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: (sent ? Mark.noteActionSent : Mark.noteAction).symbol).font(.footnote).foregroundStyle(module.ink(scheme))
                        .accessibilityLabel(sent ? Mark.noteActionSent.word : Mark.noteAction.word)
                    Text(Self.words(line)).foregroundStyle(sent ? .secondary : .primary).frame(maxWidth: .infinity, alignment: .leading)
                }
                if sent {
                    MarkLabel(mark: .noteActionSent).foregroundStyle(.secondary).padding(.leading, 20)
                } else if let onChange, let url = RichNote.paragonURL(line.plainText, context: context) {
                    SmallButton(word: "Lägg i PARAGON", module: module, symbol: Mark.noteAction.symbol) {
                        openURL(url)
                        onChange(RichNote.markSent(text, line: i))
                    }
                    .padding(.leading, 20)
                    .accessibilityIdentifier("richnote-paragon-\(i)")
                }
            }
        case .plain:
            if line.runs.isEmpty { Text(verbatim: " ").font(.caption2) } else { Text(Self.words(line)) }
        }
    }

    /// The words of a line with bold / italic / underline / strike, in the size around it.
    static func words(_ line: RichNote.Line) -> AttributedString {
        var out = AttributedString()
        for r in line.runs {
            var a = AttributedString(r.text)
            var intent: InlinePresentationIntent = []
            if r.bold { intent.insert(.stronglyEmphasized) }
            if r.italic { intent.insert(.emphasized) }
            if r.strike { intent.insert(.strikethrough) }
            if !intent.isEmpty { a.inlinePresentationIntent = intent }
            if r.underline { a[AttributeScopes.SwiftUIAttributes.UnderlineStyleAttribute.self] = .single }
            out += a
        }
        return out
    }
}

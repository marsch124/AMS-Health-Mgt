import Foundation

/// A note with a little formatting, kept as ONE plain `String` in the field it always lived in (data format stays 5).
///
/// The marking, line by line:
/// - `# Rubrik` heading · `- text` bullet · `- [ ] text` action not sent · `- [x] text` action put in PARAGON · anything else plain.
/// - inside a line: `**bold**`, `*italic*`, `++underline++`, `~~strike~~` (they may nest). A mark counts only when it
///   hugs its words (`*ord*`, never `5 * 3`) and has a partner later on the same line; everything else is the literal
///   character. A literal `*`, `+`, `~`, `\`, `[` or a line-start `#` / `-` that would otherwise read as a mark is written
///   with a backslash before it.
///
/// 🚨 An old plain note reads back exactly as it was typed, and `text(parse(s))` gives `s` back byte for byte for every
/// note this app or a person wrote before 0.8.1 (the only exception: a person who typed a backslash right before a mark
/// character, `a\*b`, gets `a*b` back — the same thing on screen).
public enum RichNote {
    public enum Kind: String, Equatable, Sendable { case plain, heading, bullet, action, actionSent }

    public struct Run: Equatable, Sendable {
        public var text: String
        public var bold: Bool
        public var italic: Bool
        public var underline: Bool
        public var strike: Bool
        public init(_ text: String, bold: Bool = false, italic: Bool = false, underline: Bool = false, strike: Bool = false) {
            self.text = text; self.bold = bold; self.italic = italic; self.underline = underline; self.strike = strike
        }
        var flags: Flags { Flags(bold: bold, italic: italic, underline: underline, strike: strike) }
    }

    public struct Line: Equatable, Sendable {
        public var kind: Kind
        public var runs: [Run]
        public init(kind: Kind = .plain, runs: [Run]) { self.kind = kind; self.runs = runs }
        public init(_ kind: Kind = .plain, _ text: String) { self.kind = kind; self.runs = text.isEmpty ? [] : [Run(text)] }
        /// The words of the line without any mark.
        public var plainText: String { runs.map(\.text).joined() }
        public var isAction: Bool { kind == .action || kind == .actionSent }
    }

    // MARK: Reading

    public static func parse(_ text: String) -> [Line] {
        splitLines(text).map(parseLine)
    }

    /// Splits on "\n" only (a "\r" stays part of its line, so "\r\n" notes come back unchanged).
    static func splitLines(_ text: String) -> [String] {
        var out: [String] = [], cur = String.UnicodeScalarView()
        for u in text.unicodeScalars {
            if u == "\n" { out.append(String(cur)); cur = String.UnicodeScalarView() } else { cur.append(u) }
        }
        out.append(String(cur))
        return out
    }

    static func parseLine(_ raw: String) -> Line {
        var kind = Kind.plain
        var body = Substring(raw)
        if raw.hasPrefix("- [ ] ") { kind = .action; body = body.dropFirst(6) }
        else if raw.hasPrefix("- [x] ") { kind = .actionSent; body = body.dropFirst(6) }
        else if raw.hasPrefix("- ") { kind = .bullet; body = body.dropFirst(2) }
        else if raw.hasPrefix("# ") { kind = .heading; body = body.dropFirst(2) }
        return Line(kind: kind, runs: parseRuns(String(body)))
    }

    struct Flags: Equatable, Hashable {
        var bold = false, italic = false, underline = false, strike = false
        subscript(_ m: MarkKind) -> Bool {
            get { switch m { case .bold: bold; case .italic: italic; case .underline: underline; case .strike: strike } }
            set { switch m { case .bold: bold = newValue; case .italic: italic = newValue; case .underline: underline = newValue; case .strike: strike = newValue } }
        }
    }

    enum MarkKind: CaseIterable {
        case bold, italic, underline, strike
        var token: [Character] {
            switch self { case .bold: ["*", "*"]; case .italic: ["*"]; case .underline: ["+", "+"]; case .strike: ["~", "~"] }
        }
    }

    static let escapable: Set<Character> = ["*", "+", "~", "\\", "["]
    /// A backslash escapes one of these; `#` and `-` only as the very first character of a line's words.
    static func escapes(_ c: [Character], at i: Int) -> Bool {
        guard c[i] == "\\", i + 1 < c.count else { return false }
        return escapable.contains(c[i + 1]) || (i == 0 && (c[1] == "#" || c[1] == "-"))
    }

    /// The mark that starts at `i`, longest first ("**" before "*").
    private static func mark(at i: Int, in c: [Character]) -> MarkKind? {
        func has(_ t: [Character]) -> Bool { i + t.count <= c.count && Array(c[i..<(i + t.count)]) == t }
        if has(["*", "*"]) { return .bold }
        if has(["*"]) { return .italic }
        if has(["+", "+"]) { return .underline }
        if has(["~", "~"]) { return .strike }
        return nil
    }
    private static func isSpace(_ ch: Character?) -> Bool { ch.map { $0.isWhitespace } ?? true }
    private static func canOpen(_ m: MarkKind, at i: Int, in c: [Character]) -> Bool {
        !isSpace(i + m.token.count < c.count ? c[i + m.token.count] : nil)
    }
    private static func canClose(_ m: MarkKind, at i: Int, in c: [Character]) -> Bool {
        !isSpace(i > 0 ? c[i - 1] : nil)
    }
    /// Is there a closing `m` after position `from` (not escaped)?
    private static func closerAhead(_ m: MarkKind, from: Int, in c: [Character]) -> Bool {
        var j = from
        while j < c.count {
            if escapes(c, at: j) { j += 2; continue }
            if let k = mark(at: j, in: c) {
                if j > from, k == m, canClose(m, at: j, in: c) { return true }
                // "**" read as bold also hides an italic "*" at the same spot; look at both.
                if j > from, m == .italic, k == .bold, canClose(.italic, at: j, in: c) { return true }
                j += k.token.count; continue
            }
            j += 1
        }
        return false
    }

    static func parseRuns(_ s: String) -> [Run] {
        let c = Array(s)
        var runs: [Run] = []
        var cur = "", flags = Flags()
        var openedAt: [MarkKind: Int] = [:]   // where the words inside an open mark start (a mark never wraps nothing)
        func closes(_ m: MarkKind, _ i: Int) -> Bool { i > (openedAt[m] ?? Int.max) && canClose(m, at: i, in: c) }
        func flush() {
            guard !cur.isEmpty else { return }
            if let last = runs.last, last.flags == flags { runs[runs.count - 1].text += cur }
            else { runs.append(Run(cur, bold: flags.bold, italic: flags.italic, underline: flags.underline, strike: flags.strike)) }
            cur = ""
        }
        var i = 0
        while i < c.count {
            let ch = c[i]
            if escapes(c, at: i) { cur.append(c[i + 1]); i += 2; continue }
            if var m = mark(at: i, in: c) {
                // "**" that cannot work as bold may still be an italic "*" followed by another.
                if m == .bold, !(flags.bold ? closes(.bold, i) : (canOpen(.bold, at: i, in: c) && closerAhead(.bold, from: i + 2, in: c))) {
                    m = .italic
                }
                let ok = flags[m] ? closes(m, i) : (canOpen(m, at: i, in: c) && closerAhead(m, from: i + m.token.count, in: c))
                if ok {
                    flush(); flags[m].toggle(); i += m.token.count
                    openedAt[m] = flags[m] ? i : nil
                    continue
                }
                cur.append(contentsOf: m.token); i += m.token.count; continue
            }
            cur.append(ch); i += 1
        }
        // A mark left open at the end of the line was not a mark: give its characters back.
        flush()
        if flags != Flags() { return reparseLiteralTail(s, runs: runs) }
        return runs
    }

    /// Rare: a mark opened and its partner turned out unusable. Read the whole line as literal text then, so nothing is lost.
    private static func reparseLiteralTail(_ s: String, runs: [Run]) -> [Run] {
        var out = "", i = 0
        let c = Array(s)
        while i < c.count {
            if escapes(c, at: i) { out.append(c[i + 1]); i += 2; continue }
            out.append(c[i]); i += 1
        }
        return out.isEmpty ? [] : [Run(out)]
    }

    // MARK: Writing

    public static func text(_ lines: [Line]) -> String {
        lines.map(writeLine).joined(separator: "\n")
    }

    static func prefix(_ k: Kind) -> String {
        switch k { case .plain: ""; case .heading: "# "; case .bullet: "- "; case .action: "- [ ] "; case .actionSent: "- [x] " }
    }

    static func writeLine(_ line: Line) -> String {
        let want = Line(kind: line.kind, runs: normalized(line.runs))
        // 1. as few backslashes as possible (an old plain note comes back byte for byte), 2. every special character
        //    escaped, 3. the words without formatting — the first that reads back as the same line is written.
        for attempt in 0..<3 {
            let runs = attempt == 2 ? (want.runs.isEmpty ? [] : [Run(want.plainText)]) : want.runs
            let body = writeRuns(runs, escapeAll: attempt >= 1, kind: line.kind)
            let candidate = prefix(line.kind) + body
            let back = parseLine(candidate)
            if back == Line(kind: line.kind, runs: runs) { return candidate }
        }
        return prefix(line.kind) + escapeAll(want.plainText, atStart: true)
    }

    private static func escapeAll(_ s: String, atStart: Bool) -> String {
        var out = ""
        for (n, ch) in s.enumerated() {
            if ["*", "+", "~", "\\", "["].contains(ch) || (atStart && n == 0 && (ch == "#" || ch == "-")) { out.append("\\") }
            out.append(ch)
        }
        return out
    }

    private static func writeRuns(_ runs: [Run], escapeAll esc: Bool, kind: Kind) -> String {
        var out = "", stack: [MarkKind] = [], first = true
        for r in runs {
            let f = r.flags
            // Close in the reverse order of opening (proper nesting); a mark closed only to reach an older one opens again.
            if let deepest = stack.firstIndex(where: { !f[$0] }) {
                let popped = stack[deepest...]
                for m in popped.reversed() { out += String(m.token) }
                stack.removeSubrange(deepest...)
                for m in popped where f[m] { out += String(m.token); stack.append(m) }
            }
            for m in MarkKind.allCases where f[m] && !stack.contains(m) { out += String(m.token); stack.append(m) }
            var t = esc ? escapeAll(r.text, atStart: first && out.isEmpty) : r.text
            if !esc, first, out.isEmpty, kind == .plain, t.hasPrefix("# ") || t.hasPrefix("- ") { t = "\\" + t }
            out += t
            first = false
        }
        for m in stack.reversed() { out += String(m.token) }
        return out
    }

    /// Spaces at the edge of a formatted stretch move outside it (a mark must hug its words), empty runs go, equal
    /// neighbours merge.
    static func normalized(_ runs: [Run]) -> [Run] {
        var chars: [(Character, Flags)] = runs.flatMap { r in r.text.map { ($0, r.flags) } }
        for m in MarkKind.allCases {
            var i = 0
            while i < chars.count {
                guard chars[i].1[m] else { i += 1; continue }
                var j = i
                while j < chars.count, chars[j].1[m] { j += 1 }
                var a = i, b = j - 1
                while a <= b, chars[a].0.isWhitespace { chars[a].1[m] = false; a += 1 }
                while b >= a, chars[b].0.isWhitespace { chars[b].1[m] = false; b -= 1 }
                i = j
            }
        }
        var out: [Run] = []
        for (ch, f) in chars {
            if let last = out.last, last.flags == f { out[out.count - 1].text.append(ch) }
            else { out.append(Run(String(ch), bold: f.bold, italic: f.italic, underline: f.underline, strike: f.strike)) }
        }
        return out
    }

    // MARK: Plain words, actions, PARAGON

    /// The note without marks: bullets as "• ", actions as "☐ " / "☑ ". For PDFs, search, exports, one-line previews.
    public static func plain(_ text: String) -> String {
        parse(text).map { l in
            switch l.kind {
            case .bullet: "• " + l.plainText
            case .action: "☐ " + l.plainText
            case .actionSent: "☑ " + l.plainText
            default: l.plainText
            }
        }.joined(separator: "\n")
    }

    /// Every action line: its line number (0-based, as in `parse`), its words, and whether it is already in PARAGON.
    public static func actions(_ text: String) -> [(index: Int, text: String, sent: Bool)] {
        parse(text).enumerated().compactMap { i, l in l.isAction ? (i, l.plainText, l.kind == .actionSent) : nil }
    }

    /// The same note with action line `line` marked as put in PARAGON. Only that line's "- [ ] " changes; every other
    /// byte stays as it was. A line that is not an open action leaves the note unchanged.
    public static func markSent(_ text: String, line: Int) -> String {
        var lines = splitLines(text)
        guard lines.indices.contains(line), lines[line].hasPrefix("- [ ] ") else { return text }
        lines[line] = "- [x] " + lines[line].dropFirst(6)
        return lines.joined(separator: "\n")
    }

    /// The address that hands an action to PARAGON's inbox (the form `ArendenRules.paragonURL` uses):
    /// `amspara://capture?text=<words> · <context>&target=inbox`. Only plain ASCII letters stay as they are; å, ä, ö, & and
    /// spaces are percent-encoded. Never opened by tests.
    public static func paragonURL(_ actionText: String, context: String) -> URL? {
        let words = actionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return nil }
        let ctx = context.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = ctx.isEmpty ? words : words + " · " + ctx
        var allowed = CharacterSet()
        allowed.insert(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        guard let t = full.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "amspara://capture?text=\(t)&target=inbox")
    }
}

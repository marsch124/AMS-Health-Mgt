import Foundation

/// Finds Swedish personnummer in a line of text read on the device, so they can be painted black on the page
/// images BEFORE anything leaves the device. Pure and tested: the app only paints what this says.
///
/// Hits: 19680412-1234 · 680412-1234 · 196804121234 · 6804121234 · 680412+1234 (100 years or older) ·
/// "19680412 - 1234" (spaces around the dash, as on-device reading sometimes gives) · samordningsnummer (day + 60).
/// Misses on purpose: phone numbers (011-555 01 20, 070-123 45 67, 0701234567), plain dates (2026-11-30, 20261130),
/// batch numbers (FN4072), lab values (5,6) and a date with a time (20261130 0815).
///
/// Leaning: a missed personnummer is worse than an extra black box, so the check digit is NOT required when the
/// number has a dash or plus (a misread digit must still be hidden). Only the shapes that look like other
/// numbers — a space as the only separator — must also pass the check digit.
public enum Masking {
    // 6 or 8 digits, an optional separator, 4 digits — never inside a longer run of digits.
    private static let pattern = try! NSRegularExpression(pattern: #"(?<![0-9])([0-9]{8}|[0-9]{6})(\s*[-+–]\s*| ?)([0-9]{4})(?![0-9])"#)
    private static let label = try! NSRegularExpression(pattern: #"(person\s*n(umme)?r|pers\.?\s*nr|pnr|p-nr|samordningsn)"#, options: [.caseInsensitive])

    /// Every personnummer in the text, as ranges of the text (for drawing boxes over exactly those characters).
    public static func personnummerRanges(in text: String) -> [Range<String.Index>] {
        let ns = text as NSString
        var out: [Range<String.Index>] = []
        for m in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let birth = ns.substring(with: m.range(at: 1))
            let sep = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
            let tail = ns.substring(with: m.range(at: 3))
            let hasSign = !sep.isEmpty
            let spaceOnly = !hasSign && m.range(at: 2).length > 0
            guard validBirth(birth) else { continue }
            let ten = String(birth.suffix(6)) + tail
            let labelled = label.firstMatch(in: text, range: NSRange(location: max(0, m.range.location - 30), length: min(30, m.range.location))) != nil
            if spaceOnly && !luhn(ten) && !labelled { continue }
            // Ten digits in one run starting with 0 is how a Swedish phone number looks (0701234567) — unless a label says otherwise.
            if !hasSign && !spaceOnly && birth.count == 6 && birth.hasPrefix("0") && !labelled { continue }
            if let r = Range(m.range, in: text) { out.append(r) }
        }
        return out
    }

    /// The personnummer as printed, for tests and for counting what was hidden.
    public static func personnummer(in text: String) -> [String] { personnummerRanges(in: text).map { String(text[$0]) } }

    /// "680412" or "19680412": a real month, and a real day (or a samordningsnummer day, + 60).
    static func validBirth(_ s: String) -> Bool {
        let d = s.compactMap { $0.wholeNumberValue }
        guard d.count == s.count else { return false }
        if s.count == 8 {
            let century = d[0] * 10 + d[1]
            guard century == 18 || century == 19 || century == 20 else { return false }
        }
        let k = s.count - 6
        let month = d[k + 2] * 10 + d[k + 3]
        var day = d[k + 4] * 10 + d[k + 5]
        if day > 60 { day -= 60 }
        guard (1...12).contains(month), day >= 1 else { return false }
        let maxDay = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
        return day <= maxDay
    }

    /// The check digit of the ten-digit form (Luhn).
    public static func luhn(_ ten: String) -> Bool {
        let d = ten.compactMap { $0.wholeNumberValue }
        guard d.count == 10 else { return false }
        var sum = 0
        for (i, v) in d.enumerated() {
            let x = i % 2 == 0 ? v * 2 : v
            sum += x > 9 ? x - 9 : x
        }
        return sum % 10 == 0
    }
}

// MARK: - Whole pages: what to paint black, and whether a page may be sent at all (L3: fail closed)

/// One piece of text the on-device reader found, with its place on the page (0…1, origin bottom-left, as Vision gives it).
public struct TextBox: Equatable {
    public var text: String
    public var x: Double, y: Double, w: Double, h: Double
    public init(_ text: String, x: Double = 0, y: Double = 0, w: Double = 1, h: Double = 0.02) { self.text = text; self.x = x; self.y = y; self.w = w; self.h = h }
    var midY: Double { y + h / 2 }
}

/// One spot to paint: part of a box (`range`) or the whole box (`range == nil`).
public struct MaskHit: Equatable {
    public enum Kind: Equatable { case personnummer, labelled, address }
    public var box: Int
    public var range: Range<String.Index>?
    public var kind: Kind
}

extension Masking {
    /// A page with fewer letters and digits than this was not really read (sideways photo, faint fax, handwriting):
    /// nothing on it can be said to be hidden, so it is never sent without the person's own choice.
    public static let minimumReadable = 80   // a header alone is not "read": the page must give real text before it may be sent

    private static let labelRest = try! NSRegularExpression(pattern: #"(person\s*n(umme)?r|pers\.?\s*nr|pnr|p-nr|samordningsn(umme)?r)\s*[:.]?\s*"#, options: [.caseInsensitive])
    private static let addressLabel = try! NSRegularExpression(pattern: #"(folkbokföringsadress|postadress|hemadress|adress)\s*[:.]?\s*"#, options: [.caseInsensitive])
    private static let postcode = try! NSRegularExpression(pattern: #"(?<![0-9])[0-9]{3} ?[0-9]{2}(?![0-9])\s+[A-ZÅÄÖ][A-Za-zÅÄÖåäöéü\-]+"#)
    private static let postcodeOnly = try! NSRegularExpression(pattern: #"^\s*[0-9]{3} ?[0-9]{2}\s*$"#)
    private static let placeStart = try! NSRegularExpression(pattern: #"^\s*[A-ZÅÄÖ][A-Za-zÅÄÖåäöéü\-]+"#)
    private static let street = try! NSRegularExpression(pattern: #"[A-Za-zÅÄÖåäöé]{3,}\.?\s+[0-9]{1,4}\s?[A-Za-z]?\b"#)

    /// The page was read well enough that the masking can be trusted.
    public static func pageReadable(_ boxes: [TextBox]) -> Bool {
        boxes.reduce(0) { $0 + $1.text.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.count } >= minimumReadable
    }

    /// The text with letters the reader often mistakes for digits (O/o → 0, I/l/| → 1, S → 5, B → 8) turned into
    /// digits — only inside a word that already has three digits. Same length, so ranges carry over.
    static func digitsGuessed(_ text: String) -> String {
        let map: [Character: Character] = ["O": "0", "o": "0", "I": "1", "l": "1", "|": "1", "S": "5", "B": "8"]
        return text.split(separator: " ", omittingEmptySubsequences: false).map { word in
            word.filter(\.isNumber).count >= 3 ? String(word.map { map[$0] ?? $0 }) : String(word)
        }.joined(separator: " ")
    }

    /// Personnummer in a line, also when a digit was read as a letter ("1968O412-1234").
    public static func personnummerRangesTolerant(in text: String) -> [Range<String.Index>] {
        var out = personnummerRanges(in: text)
        let guessed = digitsGuessed(text)
        if guessed != text, guessed.utf16.count == text.utf16.count {
            for r in personnummerRanges(in: guessed) {
                let ns = NSRange(r, in: guessed)
                if let back = Range(ns, in: text), !out.contains(where: { $0.overlaps(back) }) { out.append(back) }
            }
        }
        return out.sorted { $0.lowerBound < $1.lowerBound }
    }

    /// The boxes on the same line as box `i`, to its right.
    static func rightOf(_ i: Int, in boxes: [TextBox]) -> [Int] {
        let a = boxes[i]
        return boxes.indices.filter { j in
            j != i && boxes[j].x > a.x && abs(boxes[j].midY - a.midY) < 0.5 * max(a.h, boxes[j].h)
        }
    }

    /// Everything to paint black on one page. Leaning: a missed number is worse than an extra black box.
    /// - personnummer anywhere (also with a misread digit, and split over two neighbouring boxes on one line);
    /// - the rest of a line after "Personnummer", "Pers.nr", "Pnr", "Personnr";
    /// - the address: the rest of a line after "Adress", "Postadress", "Folkbokföringsadress", and a line with a
    ///   Swedish postcode and place ("123 45 Exempelstad") together with the street line just above it.
    /// The printed name stays: it is how the reader tells whose paper it is.
    public static func hits(in boxes: [TextBox]) -> [MaskHit] {
        var out: [MaskHit] = []
        var whole = Set<Int>()
        func all(_ i: Int, _ k: MaskHit.Kind) { if whole.insert(i).inserted { out.append(MaskHit(box: i, range: nil, kind: k)) } }
        func ns(_ s: String) -> NSRange { NSRange(location: 0, length: (s as NSString).length) }

        for (i, b) in boxes.enumerated() {
            let t = b.text
            for r in personnummerRangesTolerant(in: t) { out.append(MaskHit(box: i, range: r, kind: .personnummer)) }
            for (re, kind) in [(labelRest, MaskHit.Kind.labelled), (addressLabel, .address)] {
                guard let m = re.firstMatch(in: t, range: ns(t)), let after = Range(NSRange(location: m.range.location + m.range.length, length: ns(t).length - m.range.location - m.range.length), in: t) else { continue }
                if !t[after].trimmingCharacters(in: .whitespaces).isEmpty { out.append(MaskHit(box: i, range: after, kind: kind)) }
                for j in rightOf(i, in: boxes) { all(j, kind) }
            }
            if postcode.firstMatch(in: t, range: ns(t)) != nil { all(i, .address) }
            else if postcodeOnly.firstMatch(in: t, range: ns(t)) != nil,
                    let next = rightOf(i, in: boxes).min(by: { boxes[$0].x < boxes[$1].x }),
                    placeStart.firstMatch(in: boxes[next].text, range: ns(boxes[next].text)) != nil { all(i, .address); all(next, .address) }
        }
        // The street line right above a postcode line, starting at about the same place.
        for i in Array(whole) where out.contains(where: { $0.box == i && $0.kind == .address && $0.range == nil }) && postcode.firstMatch(in: boxes[i].text, range: ns(boxes[i].text)) != nil {
            let a = boxes[i]
            if let j = boxes.indices.first(where: { j in
                let b = boxes[j]
                return j != i && b.y > a.y && b.y - (a.y + a.h) < 1.5 * a.h && abs(b.x - a.x) < 0.05 && street.firstMatch(in: b.text, range: ns(b.text)) != nil
            }) { all(j, .address) }
        }
        // A number split over two boxes on one line ("19680412-" | "1234").
        for (i, a) in boxes.enumerated() {
            guard let j = rightOf(i, in: boxes).min(by: { boxes[$0].x < boxes[$1].x }) else { continue }
            let joined = a.text + " " + boxes[j].text
            let cut = joined.index(joined.startIndex, offsetBy: a.text.count)
            if personnummerRangesTolerant(in: joined).contains(where: { $0.lowerBound < cut && $0.upperBound > cut }) { all(i, .personnummer); all(j, .personnummer) }
        }
        // A whole box makes its smaller spots needless; overlapping spots in one box become one (never two replacements of the same characters).
        var merged: [MaskHit] = out.filter { $0.range == nil }
        for i in Set(out.compactMap { $0.range == nil || whole.contains($0.box) ? nil : $0.box }).sorted() {
            let spots = out.filter { $0.box == i && $0.range != nil }.sorted { $0.range!.lowerBound < $1.range!.lowerBound }
            var cur: MaskHit?
            for h in spots {
                if var c = cur, let cr = c.range, let hr = h.range, hr.lowerBound <= cr.upperBound {
                    c.range = cr.lowerBound..<max(cr.upperBound, hr.upperBound)
                    if h.kind == .personnummer { c.kind = .personnummer }
                    cur = c
                } else {
                    if let c = cur { merged.append(c) }
                    cur = h
                }
            }
            if let c = cur { merged.append(c) }
        }
        return merged.sorted { ($0.box, $0.range?.lowerBound.utf16Offset(in: boxes[$0.box].text) ?? -1) < ($1.box, $1.range?.lowerBound.utf16Offset(in: boxes[$1.box].text) ?? -1) }
    }

    /// The hidden pieces as text, for tests and for the words in the send log.
    public static func hidden(_ boxes: [TextBox]) -> [String] {
        hits(in: boxes).map { h in h.range.map { String(boxes[h.box].text[$0]) } ?? boxes[h.box].text }
    }
}

// MARK: - A paper that could not be masked (stored as a failed reading with a fixed first word, so no new stored field)

public extension Paper {
    static let unmaskedLead = "Kunde inte maskeras"
    static let keptUnreadLead = "Läses inte"
    /// On-device reading failed on a page: nothing was sent; the person decides ("Skicka ändå" or "Läs inte").
    var couldNotMask: Bool { status == .failed && failure.hasPrefix(Self.unmaskedLead) }
    /// The person chose "Läs inte": the paper and its original stay; it is never sent and is not on the to-do list.
    var keptUnread: Bool { status == .failed && failure.hasPrefix(Self.keptUnreadLead) }
    /// The line shown under the paper. `pages` are 1-based.
    static func unmaskedNote(pages: [Int]) -> String {
        let which = pages.count == 1 ? "sidan \(pages[0])" : "sidorna " + pages.map(String.init).joined(separator: ", ")
        return "\(unmaskedLead): \(which) gick inte att läsa på enheten, så personnumret kan inte döljas. Inget har skickats."
    }
    static let keptUnreadNote = "\(keptUnreadLead): du valde att inte skicka papperet. Originalet är sparat."
}

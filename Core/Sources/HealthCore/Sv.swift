import Foundation

/// Swedish numbers and ranges exactly as papers print them. Reading never changes the printed text —
/// the number is only a helper for charts and for the lab's own range.
public enum Sv {
    /// "0,5" → 0.5 · "<5" → 5 with "<" · "1 250" → 1250 · "5.1" → 5.1 · "Negativ" → nil.
    public static func number(_ printed: String) -> (value: Double?, comparator: String) {
        var t = printed.trimmingCharacters(in: .whitespacesAndNewlines)
        var cmp = ""
        for (sign, means) in [("<=", "<"), ("≤", "<"), ("<", "<"), (">=", ">"), ("≥", ">"), (">", ">")] where t.hasPrefix(sign) {
            cmp = means; t = String(t.dropFirst(sign.count)).trimmingCharacters(in: .whitespaces); break
        }
        // A space (also the narrow and the hard one) groups thousands: "1 250".
        t = t.replacingOccurrences(of: "\u{00A0}", with: "").replacingOccurrences(of: "\u{202F}", with: "").replacingOccurrences(of: " ", with: "")
        t = t.replacingOccurrences(of: "−", with: "-")
        guard !t.isEmpty, t.allSatisfy({ $0.isNumber || $0 == "," || $0 == "." || $0 == "-" }) else { return (nil, cmp) }
        // One comma = the decimal comma. A point is taken as a decimal point (some labs print it).
        guard t.filter({ $0 == "," }).count + t.filter({ $0 == "." }).count <= 1 else { return (nil, cmp) }
        return (Double(t.replacingOccurrences(of: ",", with: ".")), cmp)
    }

    /// "3,5–5,0" → (3.5, 5.0) · "<5" → (nil, 5) · ">1,0" → (1.0, nil) · "31 - 46" → (31, 46) · "" → (nil, nil).
    public static func range(_ printed: String) -> (low: Double?, high: Double?) {
        let t = printed.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return (nil, nil) }
        let one = number(t)
        if let v = one.value, one.comparator == "<" { return (nil, v) }
        if let v = one.value, one.comparator == ">" { return (v, nil) }
        for dash in ["–", "—", " - ", "-"] {
            let parts = t.components(separatedBy: dash)
            if parts.count == 2, let lo = number(parts[0]).value, let hi = number(parts[1]).value, lo <= hi { return (lo, hi) }
        }
        return (nil, nil)
    }

    /// A number as a Swedish paper prints it: 5.1 → "5,1", 36 → "36", 1250 → "1 250". Never for a year.
    public static func text(_ v: Double, decimals: Int? = nil) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "sv_SE"); f.numberStyle = .decimal; f.groupingSeparator = "\u{00A0}"
        if let decimals { f.minimumFractionDigits = decimals; f.maximumFractionDigits = decimals } else { f.maximumFractionDigits = 2 }
        return f.string(from: NSNumber(value: v)) ?? String(v)
    }

    /// Kronor: 1250 → "1 250 kr".
    public static func kronor(_ v: Double) -> String { text(v.rounded(), decimals: 0) + " kr" }
}

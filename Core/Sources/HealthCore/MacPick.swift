import Foundation

/// "Öppna det första direkt" (Mac): which item a wide split page has picked.
public enum MacPick {
    /// On: nothing picked, or the picked item is gone → the first of the list (nil for an empty list); a picked item still
    /// there is kept. Off: the pick is left as it is.
    public static func initial<T: Hashable>(current: T?, available: [T], openFirst: Bool) -> T? {
        guard openFirst else { return current }
        if let c = current, available.contains(c) { return c }
        return available.first
    }
}

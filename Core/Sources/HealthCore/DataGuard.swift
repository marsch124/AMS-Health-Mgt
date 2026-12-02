import Foundation

// The pure rules behind "health data must never be lost and never come back after it was erased"
// (safety review 1: D2, D7, L4, L6). No disk here — the Store calls these and they are tested.

public enum DataGuard {
    /// A record with only its id and its bookkeeping left: whose it was, when it was removed. No health words.
    public static func emptied<T: Record>(_ r: T, modifiedAt: Date) -> T {
        var meta = Meta(personID: r.meta.personID, now: r.meta.createdAt)
        meta.createdAt = r.meta.createdAt
        meta.modifiedAt = modifiedAt
        meta.deletedAt = r.meta.deletedAt ?? modifiedAt
        meta.changedBy = r.meta.changedBy
        let m = (try? JSONEncoder.line.encode(meta)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let id = (try? JSONEncoder.line.encode(r.id)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        return (try? JSONDecoder.app.decode(T.self, from: Data("{\"id\":\(id),\"meta\":\(m)}".utf8))) ?? r
    }

    /// True when a removed record still carries content.
    static func hasContent<T: Record>(_ r: T) -> Bool { emptied(r, modifiedAt: r.meta.modifiedAt) != r }

    /// How long a removed record keeps its content (for Undo and for "put it back" on another device).
    public static let keepRemovedContentDays = 30

    /// Removed records lose their CONTENT 30 days after the removal; the empty tombstone stays for good, so an old
    /// device can never bring the record back. Every device does this the same way and stamps it with the same
    /// moment (removal + 30 days), so they all end up with the same file.
    public static func blankOldTombstones(_ data: AppData, now: Date = Date()) -> (data: AppData, changed: Bool) {
        var d = data
        var changed = false
        let keep = TimeInterval(keepRemovedContentDays) * 86_400
        func go<T: Record>(_ list: inout [T]) {
            for i in list.indices {
                guard let gone = list[i].meta.deletedAt, now.timeIntervalSince(gone) > keep, hasContent(list[i]) else { continue }
                list[i] = emptied(list[i], modifiedAt: max(list[i].meta.modifiedAt, gone.addingTimeInterval(keep)).toMillisecond)
                changed = true
            }
        }
        go(&d.people); go(&d.papers); go(&d.doses); go(&d.labs); go(&d.measurements); go(&d.timeline); go(&d.conditions)
        go(&d.medicines); go(&d.ownCare); go(&d.contacts); go(&d.letters); go(&d.forms); go(&d.intakes); go(&d.caseNotes); go(&d.teeth); go(&d.dentalWorks); go(&d.painNotes); go(&d.exercises); go(&d.mindNotes); go(&d.formScores); go(&d.allergies); go(&d.pens); go(&d.payments); go(&d.skinMarks); go(&d.skinPhotos); go(&d.skinFlares); go(&d.sunburns); go(&d.sunscreens); go(&d.meals); go(&d.foodPlans); go(&d.diets); go(&d.sleepProblems); go(&d.snoreNotes); go(&d.sleepAids); go(&d.hearingTests); go(&d.hearingAids); go(&d.earProblems); go(&d.noiseNotes); go(&d.eyeTests); go(&d.glasses); go(&d.eyeProblems); go(&d.screenNotes)
        return (d, changed)
    }

    /// A person erased on purpose stays erased: any record of theirs that turns up again (an old device, a failed
    /// import finishing late) is emptied and removed at once.
    public static func enforceErased(_ data: AppData, now: Date = .stamp) -> (data: AppData, changed: Bool) {
        guard !data.erasedPersonIDs.isEmpty else { return (data, false) }
        let erased = Set(data.erasedPersonIDs)
        var d = data
        var changed = false
        func go<T: Record>(_ list: inout [T]) {
            for i in list.indices where erased.contains(list[i].meta.personID) || erased.contains(list[i].id) {
                guard !list[i].isRemoved || hasContent(list[i]) else { continue }
                var r = emptied(list[i], modifiedAt: now)
                r.meta.personID = ""          // not even whose it was
                r.meta.changedBy = ""
                r.meta.deletedAt = now
                if erased.contains(list[i].id) { r.meta.personID = "" }
                list[i] = r
                changed = true
            }
        }
        go(&d.people); go(&d.papers); go(&d.doses); go(&d.labs); go(&d.measurements); go(&d.timeline); go(&d.conditions)
        go(&d.medicines); go(&d.ownCare); go(&d.contacts); go(&d.letters); go(&d.forms); go(&d.intakes); go(&d.caseNotes); go(&d.teeth); go(&d.dentalWorks); go(&d.painNotes); go(&d.exercises); go(&d.mindNotes); go(&d.formScores); go(&d.allergies); go(&d.pens); go(&d.payments); go(&d.skinMarks); go(&d.skinPhotos); go(&d.skinFlares); go(&d.sunburns); go(&d.sunscreens); go(&d.meals); go(&d.foodPlans); go(&d.diets); go(&d.sleepProblems); go(&d.snoreNotes); go(&d.sleepAids); go(&d.hearingTests); go(&d.hearingAids); go(&d.earProblems); go(&d.noiseNotes); go(&d.eyeTests); go(&d.glasses); go(&d.eyeProblems); go(&d.screenNotes)
        // Entries this version could not read are checked as raw text: an erased person's are dropped altogether.
        for (key, raws) in d.unreadable {
            let kept = raws.filter { raw in
                guard case .object(let o) = raw else { return true }
                if case .string(let id)? = o["id"], erased.contains(id) { return false }
                if case .object(let m)? = o["meta"], case .string(let p)? = m["personID"], erased.contains(p) { return false }
                return true
            }
            if kept.count != raws.count { d.unreadable[key] = kept.isEmpty ? nil : kept; changed = true }
        }
        return (d, changed)
    }
    /// May this record be saved at all?
    public static func isErased<T: Record>(_ r: T, in data: AppData) -> Bool {
        data.erasedPersonIDs.contains(r.meta.personID) || data.erasedPersonIDs.contains(r.id)
    }

    public struct Restored: Equatable {
        public var data: AppData
        /// Records that exist now but not in the copy — they are removed (with a tombstone), visibly.
        public var removed: Int
        public var broughtBack: Int
    }

    /// Everything as it was in a safety copy — in a form that HOLDS on every device: each restored record is stamped
    /// "now", so it wins over the newer (unwanted) versions the other devices still have; what exists now but not in
    /// the copy is removed with a tombstone, never silently. Erased people stay erased.
    public static func restored(copy: AppData, current: AppData, now: Date = .stamp, by: String) -> Restored {
        var out = copy
        var removed = 0, back = 0
        func go<T: Record>(_ path: WritableKeyPath<AppData, [T]>) {
            var list = copy[keyPath: path]
            let inCopy = Set(list.map(\.id))
            for i in list.indices { list[i].meta.modifiedAt = now; list[i].meta.changedBy = by; if !list[i].isRemoved { back += 1 } }
            for var r in current[keyPath: path] where !inCopy.contains(r.id) {
                if !r.isRemoved { removed += 1; r.meta.deletedAt = now }
                r.meta.modifiedAt = now; r.meta.changedBy = by
                list.append(r)
            }
            out[keyPath: path] = list
        }
        go(\.people); go(\.papers); go(\.doses); go(\.labs); go(\.measurements); go(\.timeline); go(\.conditions)
        go(\.medicines); go(\.ownCare); go(\.contacts); go(\.letters); go(\.forms); go(\.intakes); go(\.caseNotes); go(\.teeth); go(\.dentalWorks); go(\.painNotes); go(\.exercises); go(\.mindNotes); go(\.formScores); go(\.allergies); go(\.pens); go(\.payments); go(\.skinMarks); go(\.skinPhotos); go(\.skinFlares); go(\.sunburns); go(\.sunscreens); go(\.meals); go(\.foodPlans); go(\.diets); go(\.sleepProblems); go(\.snoreNotes); go(\.sleepAids); go(\.hearingTests); go(\.hearingAids); go(\.earProblems); go(\.noiseNotes); go(\.eyeTests); go(\.glasses); go(\.eyeProblems); go(\.screenNotes)
        out.settings.modifiedAt = now
        out.erasedPersonIDs = Array(Set(copy.erasedPersonIDs).union(current.erasedPersonIDs)).sorted()
        out.unreadable = AppData.merged(current, copy).unreadable
        out.format = max(copy.format, current.format)
        out.savedAt = now
        return Restored(data: enforceErased(out, now: now).data, removed: removed, broughtBack: back)
    }
}

#if DEBUG
import Foundation
import HealthCore

/// The store drill: the REAL saving code run against real files in a throwaway folder — two "devices" on one
/// shared file, a file that cannot be read, a damaged file, a restore, an erase, the change log.
/// Start a debug build with `-storeDrill:/path/to/result.txt`: it writes one PASS/FAIL line per check and quits
/// (exit code = the number of failures) before any window opens. Invented data only; nothing of the app's real
/// folders, iCloud or settings is touched. (iCloud's own behaviour — downloads, eviction — cannot be drilled here.)
@MainActor
enum StoreDrill {
    static func runIfAsked() {
        guard let out = RunMode.value("storeDrill") else { return }
        var lines: [String] = []
        var fails = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            lines.append((ok ? "PASS  " : "FAIL  ") + name + (detail.isEmpty ? "" : "  — " + detail))
            if !ok { fails += 1 }
        }
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("AMSHealthMgt-drill-\(UUID().uuidString)")
        func dir(_ name: String) -> URL { let u = base.appendingPathComponent(name); try? fm.createDirectory(at: u, withIntermediateDirectories: true); return u }
        func device(_ shared: URL, _ name: String) -> Store {
            let suite = "AMSHealthMgt-Drill-\(name)-\(UUID().uuidString)"
            return Store(root: shared, local: dir("local-" + name + "-" + String(UUID().uuidString.prefix(4))), drillDefaults: UserDefaults(suiteName: suite))
        }
        func file(_ shared: URL) -> URL { shared.appendingPathComponent(Store.fileName) }
        func onDisk(_ shared: URL) -> AppData? { (try? Data(contentsOf: file(shared))).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) } }
        func bytes(_ shared: URL) -> Data? { try? Data(contentsOf: file(shared)) }
        func lock(_ url: URL, _ on: Bool) { try? fm.setAttributes([.posixPermissions: on ? 0o000 : 0o644], ofItemAtPath: url.path) }
        func dose(_ id: String, _ person: String, _ product: String) -> VaccineDose { VaccineDose(id: id, meta: Meta(personID: person), product: product, day: "2024-01-10") }

        // 1. Two devices, one file: nothing either of them saved is lost.
        let R = dir("shared-1")
        let a = device(R, "A"), b = device(R, "B")
        a.putAll([Person(id: "p1", name: "Erik Testsson"), Person(id: "p2", name: "Maria Testsson")], in: \.people, action: "ny")
        a.put(dose("d1", "p1", "FSME-Immun"), in: \.doses); a.saveNow()
        b.load()
        check("1a a second device reads what the first saved", b.data.doses.map(\.id) == ["d1"] && b.data.livePeople.count == 2)
        b.put(LabValue(id: "l1", meta: Meta(personID: "p1"), analysis: "B-HbA1c", printed: "36"), in: \.labs); b.saveNow()
        a.put(dose("d2", "p1", "Twinrix"), in: \.doses); a.saveNow()       // A has not loaded B's save
        let after1 = onDisk(R)
        check("1b both devices' records are in the file", Set(after1?.doses.map(\.id) ?? []) == ["d1", "d2"] && after1?.labs.map(\.id) == ["l1"])
        check("1c the saving device now holds the other's record too", a.data.labs.map(\.id) == ["l1"])

        // 2. A file that exists but cannot be read is never written over.
        let before2 = bytes(R)
        lock(file(R), true)
        a.put(dose("d3", "p1", "Shingrix"), in: \.doses); a.saveNow()
        lock(file(R), false)
        check("2a an unreadable file is left exactly as it was", bytes(R) == before2 && before2 != nil)
        check("2b the change waits on the device", a.waitingToShare && a.data.doses.contains { $0.id == "d3" })
        a.load(); a.saveNow()
        check("2c once readable, the change goes in and nothing else is lost", Set(onDisk(R)?.doses.map(\.id) ?? []) == ["d1", "d2", "d3"] && onDisk(R)?.labs.count == 1 && !a.waitingToShare)

        // 3. A new, empty device: never the first-start state while the file is there but unreadable, never a write.
        lock(file(R), true)
        let c = device(R, "C")
        check("3a a new device waits instead of starting from nothing", c.fileState == .waiting && c.data.livePeople.isEmpty)
        let before3 = { lock(file(R), false); let x = bytes(R); lock(file(R), true); return x }()
        c.saveNow()
        lock(file(R), false)
        check("3b the waiting device wrote nothing", bytes(R) == before3)
        c.load()
        check("3c once readable it shows everything", c.fileState == .ready && c.data.livePeople.count == 2 && c.data.doses.count == 3)
        let R2 = dir("shared-2")
        let d0 = device(R2, "D"); d0.saveNow()
        check("3d a store that holds nothing never creates a file", !fm.fileExists(atPath: file(R2).path))

        // 4. A damaged shared file: parked, never written over by itself; the person can choose to go on.
        let R3 = dir("shared-3")
        let e0 = device(R3, "E")
        e0.put(Person(id: "p1", name: "Erik Testsson"), in: \.people); e0.put(dose("e1", "p1", "Encepur"), in: \.doses); e0.saveNow()
        let eLocal = e0.drillLocalFolder
        try? Data("{ this is not a readable file".utf8).write(to: file(R3))
        let garbage = bytes(R3)
        let e = Store(root: R3, local: eLocal, drillDefaults: UserDefaults(suiteName: "AMSHealthMgt-Drill-E2-\(UUID().uuidString)"))
        check("4a a damaged file is noticed, and the device still shows its own copy", e.fileState == .damaged && e.data.doses.map(\.id) == ["e1"])
        e.put(dose("e2", "p1", "Comirnaty"), in: \.doses); e.saveNow()
        check("4b the damaged file is not written over by itself", bytes(R3) == garbage)
        let parked = ((try? fm.contentsOfDirectory(atPath: e.copiesURL.path)) ?? []).filter { $0.hasPrefix("Kunde inte läsas") }
        check("4c its bytes are parked once", parked.count == 1, "\(parked.count) parked")
        e.keepThisDevice()
        check("4d after the person's choice the file holds this device's records", Set(onDisk(R3)?.doses.map(\.id) ?? []) == ["e1", "e2"])

        // 5. A restore holds against another device that still has the newer (unwanted) versions.
        b.load()
        check("5pre a safety copy can be made", a.writeCopy(named: "Drill"))
        let copy = a.safetyCopies.first { $0.lastPathComponent.hasPrefix("Drill") }
        var wrong = a.data.doses.first { $0.id == "d1" }!; wrong.product = "WRONG"
        a.put(wrong, in: \.doses); a.put(dose("d9", "p1", "Added by mistake"), in: \.doses); a.saveNow()
        b.load()                                                    // B now holds the mistakes too
        let restored = copy.map { a.restore(from: $0) } ?? false
        b.put(Contact(id: "c1", name: "Exempel Vårdcentral"), in: \.contacts); b.saveNow()     // B saves a minute later, with its old memory
        a.load()
        let d1 = onDisk(R)?.doses.first { $0.id == "d1" }
        check("5a the restore is not undone by the other device", restored && d1?.product == "FSME-Immun" && a.data.doses.first { $0.id == "d1" }?.product == "FSME-Immun")
        check("5b what was added after the copy is removed with a tombstone, on both", onDisk(R)?.doses.first { $0.id == "d9" }?.isRemoved == true && b.data.doses(for: "p1").contains { $0.id == "d9" } == false)
        check("5c the other device's own new record is kept", onDisk(R)?.contacts.contains { $0.id == "c1" && !$0.isRemoved } == true)

        // 6. An erased person stays erased when another device brings records back.
        b.load()
        b.put(dose("m1", "p2", "HersOnlyOne"), in: \.doses)            // typed on B before it hears of the erase
        a.put(dose("m0", "p2", "HersOnlyTwo"), in: \.doses); a.saveNow()
        a.applyErasure(Erase.blanked(a.data, personID: "p2"))
        b.saveNow(); a.load(); a.saveNow(); b.load()
        let text6 = String(data: bytes(R) ?? Data(), encoding: .utf8) ?? ""
        check("6a no record of the erased person is live on either device", a.data.doses(for: "p2").isEmpty && b.data.doses(for: "p2").isEmpty && a.data.livePeople.map(\.id) == ["p1"] && b.data.livePeople.map(\.id) == ["p1"])
        check("6b the file holds none of her words", !text6.contains("Maria") && !text6.contains("HersOnlyOne") && !text6.contains("HersOnlyTwo"), text6.contains("Maria") ? "name still there" : "")
        b.put(dose("m2", "p2", "Dukoral"), in: \.doses); b.saveNow()
        check("6c a new record for an erased person is refused", !(onDisk(R)?.doses.contains { $0.id == "m2" } ?? true))

        // 7. The change log is only ever added to.
        func logLines(_ s: Store) -> Int { s.readLog(limit: .max).count }
        let n0 = logLines(a)
        let logFile = ((try? fm.contentsOfDirectory(at: a.logURL, includingPropertiesForKeys: nil)) ?? []).first { $0.lastPathComponent.contains(a.drillDeviceMark) }
        if let logFile {
            lock(logFile, true)
            a.put(dose("g1", "p1", "Havrix"), in: \.doses)           // cannot be written now: must wait, never replace
            lock(logFile, false)
            a.put(dose("g2", "p1", "Engerix-B"), in: \.doses)
            check("7a no log line is lost and none replaced", logLines(a) == n0 + 2, "\(n0) → \(logLines(a))")
        } else { check("7a this device has its own log file", false) }

        // 8. An entry the app cannot read stays in the file through loads and saves; the proof of a copy works.
        let R4 = dir("shared-4")
        try? Data(#"{"format":1,"people":[{"id":"p1","name":"Erik Testsson"}],"doses":[{"id":"ok","product":"Twinrix"},{"id":"odd","product":"KeepMe","doseNumber":"two"}]}"#.utf8).write(to: file(R4))
        let f = device(R4, "F")
        f.put(dose("new", "p1", "Havrix"), in: \.doses); f.saveNow(); f.load(); f.saveNow()
        let text8 = String(data: bytes(R4) ?? Data(), encoding: .utf8) ?? ""
        check("8a an unreadable entry survives", text8.contains("KeepMe") && f.data.unreadableCount == 1 && Set(f.data.doses.map(\.id)) == ["ok", "new"])
        check("8b a safety copy is proved by reading it back", f.proveRestore())

        // 9. Old removed records lose their content once — and that does not start a round of saves.
        let R5 = dir("shared-5")
        var old = LabValue(id: "gone", meta: Meta(personID: "p1", now: Date().addingTimeInterval(-50 * 86_400)), analysis: "S-TSH", printed: "2,1")
        old.meta.deletedAt = Date().addingTimeInterval(-40 * 86_400).toMillisecond; old.meta.modifiedAt = old.meta.deletedAt!
        var seed = AppData(); seed.people = [Person(id: "p1", name: "Erik Testsson")]; seed.labs = [old]
        try? JSONEncoder.app.encode(seed).write(to: file(R5))
        let g = device(R5, "G"); g.saveNow()
        let first9 = onDisk(R5)?.labs
        g.load(); g.saveNow(); g.load(); g.saveNow()
        check("9a a record removed 40 days ago has no content left", first9?.first?.analysis == "" && first9?.first?.isRemoved == true)
        check("9b and later loads and saves change nothing more", onDisk(R5)?.labs == first9)

        // 10. The yearly proof (1.0): real papers in a real folder — it must find the changed one and the missing one.
        let R6 = dir("shared-6")
        let h = device(R6, "H")
        h.putAll([Person(id: "p1", name: "Erik Testsson")], in: \.people, action: "ny")
        func paper(_ id: String, _ title: String, _ text: String, print: Bool = true) -> URL? {
            let bytes = Data(text.utf8)
            guard let rel = h.papers.add(bytes, personName: "Erik Testsson", day: "2026-01-10", title: title, ext: "txt") else { return nil }
            let p = Paper(id: id, meta: Meta(personID: "p1"), title: title, file: rel, sha256: print ? PapersFolder.sha256(bytes) : "")
            h.put(p, in: \.papers)
            return h.papers.url(of: p)
        }
        let whole = paper("pa", "Labbsvar", "ett"), old10 = paper("pb", "Gammalt intyg", "två", print: false)
        let altered = paper("pc", "Remiss", "tre"), gone = paper("pd", "Kvitto", "fyra")
        h.saveNow()
        Task { @MainActor in
            let r1 = await h.runYearlyProof()
            check("10a four papers filed and all four read back", whole != nil && old10 != nil && r1.passed && r1.whole && r1.papers == 4 && r1.same == 3 && r1.present == 1, ProofRules.note(r1))
            check("10b the proof leaves its date and its line", h.data.settings.lastRestoreProofAt != nil && h.data.settings.lastRestoreProofNote == ProofRules.note(r1))
            if let altered { try? Data("tre, ändrad".utf8).write(to: altered) }
            if let gone { try? fm.removeItem(at: gone) }
            let before10 = h.data.papers
            let r2 = await h.runYearlyProof()
            check("10c a changed paper and a missing paper are named", !r2.passed && r2.changed == ["Remiss"] && r2.missing == ["Kvitto"] && r2.same == 1 && r2.present == 1, ProofRules.note(r2))
            check("10d the proof changes no record", h.data.papers == before10)

            lines.append(fails == 0 ? "ALL \(lines.count) CHECKS PASSED" : "\(fails) CHECKS FAILED")
            try? lines.joined(separator: "\n").appending("\n").write(to: URL(fileURLWithPath: out), atomically: true, encoding: .utf8)
            try? fm.removeItem(at: base)
            exit(Int32(fails))
        }
    }
}

extension Store {
    /// For the drill only: where this "device" keeps its own copy, and the mark in its log file's name.
    var drillLocalFolder: URL { localCopyFolder }
    var drillDeviceMark: String { defaults.string(forKey: "deviceID") ?? "?" }
}
#endif

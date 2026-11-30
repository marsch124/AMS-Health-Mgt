# Safety review 2: are the fixes real? (commit 6dbe52a, 2026-11-30)

This is a second, read-only pass over the fixes for `safety-review-1.md` (commits d48e761 and 6dbe52a). The code was read by hand.

- `swift test` passes: 153 tests in a copy of `Core/`.
- 11 throwaway probe tests were run in that copy to prove the Core findings below (N3, N8, N9).
- The app itself has still never been run. Everything marked "unverified" needs a real device.

People are called "person 1" and "person 2". This repository is public.

---

## 1. Finding → verdict

| # | Verdict | In one line |
|---|---|---|
| D1 | **Partly** | `waiting` / `damaged` and the save guard work. But "known not to exist" is decided by a 45-second timer or by an empty first answer from iCloud's list, and after that an empty or new file is written over the real one (N1). The read runs on the main thread and may freeze the app (N2). |
| D2 | **Fixed** | The restore wins on every device (re-stamped "now"). It writes no change-log lines, and a device whose clock runs ahead keeps its versions for that difference. |
| D3 | **Fixed** | Erase and restore both merge. |
| D4 | **Fixed, with small new faults** | It does not create a new single point of failure for the whole file (proved): settings, `savedAt` and `erasedPersonIDs` are read leniently, and only `format` or broken JSON stop the whole file. New: a number too large for a Double drops the REST of that list (N8). Unreadable entries keep an erased person's content (N9). Very large integers are rewritten (N9). One wrong value in a series file hides that series and stops it from updating, silently (N12). |
| D5 | **Partly** | Records typed while iCloud was off come back. Papers, change log, safety copies, series and the "Skickat" lines of that time stay in the local folder: never merged, and never reached by an erase (N7). The local copy is not tied to the Apple Account (N7). |
| D6 | **Partly** | The log file is now per device and appended under coordination. But if the append cannot open an existing file, it REPLACES that month's log with the new lines (N4). iCloud conflict copies of log and "Skickat" files are never merged or cleaned. |
| D7 | **Fixed** | No purge, and the presenter is passed. Own writes still wake the app through the metadata query, but those loads do not save, so no loop. |
| L1 | **Fixed** | Only `LockView` is in the tree. ⌘I does nothing while locked, and opened files are queued. Left over: unsaved typing in an open form is thrown away without a word, and the content may flash for one frame on return (N10). |
| L2 | **Fixed in code, unverified** | Resign-active, sleep and session lock are watched, and there is an idle timer. Not checked on a Mac: whether the idle call works in the sandbox. Risk of a Face ID loop with "Direkt" (N6). |
| L3 | **Fixed** | Masking fails closed when Vision throws or a page has fewer than 20 letters and digits. "Skicka ändå" is per paper, one sending, and logged as `sentAnyway`. Left over: a page that is only partly read counts as "read" (N13). |
| L4 | **Partly** | Series, Garmin key, "Skickat" lines, the whole folder and the erased-id list are now covered. Gaps: (a) a crash mid-erase cannot be resumed; (b) an offline device's daily copy and log lines bring the data back; (c) papers stay in another device's chosen folder or an earlier chosen folder; (d) the local folder from the iCloud-off time stays; (e) unreadable entries stay; (f) iCloud's old versions stay. The folder guard deletes the WHOLE papers root for some names (N5). |
| L5 | **Partly** | The current files are cleaner. Still public: the Notion fixture maps the owners' real initials, the home municipality and region (Guide, vaccin-facts), the team id, and the surname in the bundle id. **The git history still holds** the old release script (full name, private paths, ADMIN key id, App Store Connect app id), the "couple in <town>" line and the private papers path. The history is not rewritten and the repository is public. |
| L6 | **Fixed** for `health.json` | Content is blanked after 30 days. Copies keep it for 60 days, and the change log keeps the full "before" forever (by design). |
| W1 | **Partly** | A conflict is now announced; this device's version is kept and the other is in the log. The tie-break is deterministic, but only ~50 % of stamps read back equal (N3). |
| W2 | **Partly** | Clashes get a new name and the record follows. But a device still on the fallback cannot find papers that another device moved into its own chosen folder. A file that did not move out of an EARLIER chosen folder is not found any more, although the screen says it is (N11). `choose()` moves everything in the old folder, not only the app's papers (as before). |
| W3 | **Fixed** | Free name plus `.withoutOverwriting`. |
| W4 | **Fixed** | A removed or erased paper is not brought back. On a failure the copy from before the call still overwrites other fields of a paper changed meanwhile (minor). |
| W5 | **Fixed** | The tray's choice decides; the printed name only asks. |
| M1 | **Fixed** | A "skickas" line is written before the request. The ceiling reserves the estimate and waits for the sent log first. |
| M2 | **Fixed** | Never written over a file it could not read. See N12. |
| M3 | Not re-checked in depth | The export now includes Serier and Skickat and reads entry by entry. |
| M5 | **Fixed** | `…AfterFirstUnlockThisDeviceOnly`. |
| M6 | Not re-checked | Trusted from the diff. |
| M7 | **Fixed** | The restore stops when the "Före återställning" copy fails. |

---

## 2. New findings, most serious first

### N1. A new device can decide "there is no file" too early, then write an empty or new file over the real one (data loss risk; high)
- `App/Sources/Store.swift:172-179`, `:148-152`, `:302-316`; `FileWatcher.queryUpdated` `:637-643`; `HealthApp.swift:63` (`syncNow` on every return).
- **The gap:** `absent` becomes `ready` when either of two things happens:
  - 45 s have passed since launch (`WaitingView` calls `load()` every 3 s, so this happens by itself).
  - The metadata query has answered at all (`cloudListIsKnown = true` on the FIRST `DidFinishGathering`, also when that answer is 0 results).
  
  On a brand-new device the first gathering can easily come back empty before iCloud has listed the folder.
- **What happens next:**
  1. `sharedLoaded = true`, and the first-start page shows.
  2. The next `syncNow()` (any return to the app) calls `saveNow()`. The file is not there locally, so `toWrite = data` (EMPTY). An empty `health.json` is written into iCloud. Typing the two names writes a file with only those two people.
  3. iCloud now has two versions. If it keeps the real one as a conflict version, `mergeConflictCopies()` merges it, but only if it can read it at that moment. Otherwise it marks it resolved and deletes it (N2b).
  4. What saves the data is that every other device holds its own `health-local.json` and merges it back at its next save.
  5. Whatever happens, the people end up twice (the new device's first-start people plus the real ones). Records typed on the new device hang on the duplicate.
- **Smallest fix:**
  1. Never write the shared file while `data.isEmpty && data.unreadableCount == 0`.
  2. Stay in `.looking` until the query has reported the file, or until the person pressed "börja här". No timer, and no "known" on an empty first answer.
  3. In `mergeConflictCopies`, resolve only versions that were read AND decoded (N2b).

### N2. File reads and writes run on the main thread through `NSFileCoordinator` (frozen app; unverified)
- `Store.swift:141` (`readShared`, called from `init` at launch, from `WaitingView` every 3 s, from `retrySoon` every 20 s, and from every watcher event) and `:302` (`saveNow`).
- **Why it matters:** a coordinated read of an iCloud file that is not downloaded makes the system download it first, and it blocks while doing so. At launch, inside `@StateObject Store()`, a slow download can trip the launch watchdog (the app is killed). Offline, the time until it fails is unknown.
- **N2b:** `mergeConflictCopies()` (`:248-255`) sets `isResolved = true` and calls `removeOtherVersionsOfItem` even for versions it could NOT read or decode. That throws away another device's save.
- **Smallest fix:** before coordinating, check `ubiquitousItemDownloadingStatus`. If it is not `.current`, call `startDownloadingUbiquitousItem`, return `.unreadable` at once, and let the presenter or the query call `load()` again. Better still, do the read off the main actor. For N2b, skip versions that did not decode.

### N3. About half of all millisecond stamps read back 1 ms earlier (proven); the erased person's record is re-stamped and re-saved
- `Core/Sources/HealthCore/Decoding.swift:63` vs `:115-117`.
- **Why:** `toMillisecond` rounds, but `ISO8601FormatStyle(includingFractionalSeconds:)` truncates the binary value, so `.163` is written as `.162`.
- **Proof:**
  - 9 961 of 20 000 stamps, and 496 of 1 000 consecutive milliseconds, are not equal after one save and read.
  - `.0005` is written as `.000`.
  - The existing test only passes because of the values it happens to use.
- **Effects:**
  - (a) `hasContent` sees a difference that is not there. The erased person's own Person record (matched by id) is re-stamped "now" and saved on loads. Simulated: 100 of 200 erasures re-save, with chains of up to 14 saves. It is bounded (each step is a 50 % coin flip), but each step is an iCloud write that wakes the other device.
  - (b) Memory is always "1 ms newer" than the file for the same record.
  - (c) "What is read back equals what was in memory" is not true.
- **Smallest fix:** write the moment from whole milliseconds yourself (`Int64((t*1000).rounded())` → seconds + ms string), or add 0.0005 s before formatting. Add a test that round-trips 1 000 consecutive stamps. `DataGuard.swift:57` should also not store a raw `now` after `emptied()`.

### N4. A change-log append that cannot open the file REPLACES the whole month's log (data loss of the log)
- `Store.swift:552-559`.
- **The fault:** if `FileHandle(forWritingTo:)` fails for any reason, the fallback is `bytes.write(to: u, .atomic)`. That overwrites an existing file with just the new lines. Reasons it can fail:
  - The file is evicted and the device is offline.
  - It is protected by `.completeFileProtectionUnlessOpen` in the ~10 s after the iPhone locks, while an import finishes.
  - An I/O error.
- **Contrast:** `ImportEngine.logSent` (`:242`) correctly uses `.withoutOverwriting`.
- **Smallest fix:** create the file only when `!fileExists`, and with `.withoutOverwriting`. Otherwise keep the lines in memory and retry, and never replace.

### N5. Erasing a person whose name cleans to "", "." or ".." deletes the WHOLE papers folder, or its parent (leak in reverse: loss of the other person's papers; rare)
- `App/Sources/Grund.swift:83-89` with `PapersFolder.swift:134-136`, `:198-201`.
- **How:** `safe("/")`, `safe(":")` or `safe("?")` become `""`, so `root.appendingPathComponent("")` is the root itself. `"."` is the root, and `".."` is its parent. For the fallback root, the parent is the app's Data folder, which holds `health.json`, the logs and the copies.
- **The guard** checks only that the raw name is not blank and is not "Vi två".
- **Smallest fix:**
  1. Refuse when `folder` is empty, is "." or "..", or starts with ".".
  2. Check `dir.deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL`.
  3. Better: delete only the files the person's records point to, plus the folder only if it is then empty or holds only files whose names carry the person's paper ids.

### N6. Face ID can loop with "Lås igen efter: Direkt" (0 min) (unverified; lock unusable)
- `HealthApp.swift:58-66`, `:113-134`.
- **How:** the Face ID sheet makes the app `.inactive`, so `left()` stamps `leftAt`. If the unlock continuation runs before the `.active` phase arrives, `cameBack(0)` sees an elapsed time ≥ 0. It calls `lockNow()` and then `unlock()` again, and the loop repeats.
- **Smallest fix:** ignore `left()` and `cameBack()` while `asking`, and clear `leftAt` when the unlock succeeds.

### N7. The local folder outlives iCloud and the Apple Account (D5 gap; leak and stranded data)
- `Store.swift:80-96`, `:115-117`.
- **Gap 1, papers and files:** while iCloud is off, papers go to `localRoot/Original`, and logs, copies, series and "Skickat" go to `localRoot/...`. When iCloud returns, only the records are merged. Those papers show "Originalfilen hittades inte". The log lines of that time never show, and erase and export never reach them.
- **Gap 2, the account:** `health-local.json` is merged into whatever iCloud account is signed in next. Signing the device into the other spouse's Apple Account (two accounts, review 1 M4) copies one person's whole record into the other account.
- **Smallest fix:**
  1. Key the local file by `ubiquityIdentityToken`.
  2. Move `localRoot/{Original,Logg,Säkerhetskopior,Serier,Skickat}` into the cloud root when iCloud appears.
  3. Let the erase also walk `localRoot`.

### N8. One number too big for a Double drops the rest of a list (D4 class; proven; needs a hand edit or foreign tool)
- `Decoding.swift:24` (`break` when `JSONValue` cannot decode).
- **Proof:** `doses: [ok, {"x":1e400}, ok2]` reads as `[ok]`. `ok2` is gone and is written back without it.
- **Smallest fix:** decode the list once as `[Any]` with `JSONSerialization` (which keeps such numbers), or give `JSONValue` a string fallback for numbers.

### N9. Unreadable entries: an erase does not touch them, and big numbers are rewritten (minor)
- `DataGuard.enforceErased` (`:46-66`) and `blankOldTombstones` skip `unreadable`. An erased person's unreadable entry keeps its content in `health.json` forever (proven).
- `JSONValue` (`Decoding.swift:48`) rewrites `12345678901234567890` → `1.2345678901234567e+19`, `9007199254740993` → `…992`, and drops decimals beyond 17 digits (proven; stable after the first rewrite).
- **Fix:** match `meta.personID` / `id` inside raw objects for the erase.

### N10. Unsaved typing is thrown away without a word when the lock comes; content may flash on return (minor)
- `HealthApp.swift:51-56` (MainView leaves the tree), `:108-109` (the cover is hidden on `didBecomeActive` before `cameBack` locks).
- **Fix:** keep a draft, or say "Låst — det du skrev sparades inte". Hide the cover only after the lock decision.

### N11. "The files that did not move are still found there" is false for an earlier chosen folder (wrong value)
- `PapersFolder.swift:128-131` (`roots` = new choice + fallback only) vs `SettingsBasics.swift:47`.
- **How:** a file that failed to move out of a previously CHOSEN folder is not in `roots`, so it is "not found", and its security scope is gone after a restart.
- **A second problem:** a device still on the fallback cannot find papers another device moved into its chosen folder (the folder is per device).
- **Fix:**
  1. Store the chosen folder's location in the synced settings, or keep a list of previous roots.
  2. Move only the files `Paper.file` points to.

### N12. One odd value in a series file hides that series and stops it from updating, silently (minor)
- `Core/Sources/HealthCore/Series.swift:64`, `SeriesFolder.swift:127`, `:140`.
- **How:** strict `get` makes the whole file unreadable. `all()` skips it, and `save()` returns without writing, forever, with no notice.
- **Fix:** read the points with `lossy`, and show a notice.

### N13. Smaller ones
- **Misleading message:** "Kunde inte spara. Ändringarna är inte lagrade än." (`Store.swift:357`) shows when the shared file is unreadable, but the change IS on the device (`:321` says so). Contradicting messages may make a person type it again.
- **Copies kept forever:** "Kunde inte läsas …" is parked again at every launch while damaged (`:168`), and it, "Kopia", "Bevis" and "Före återställning" are never pruned. Copy names have one-second resolution, so two copies in one second overwrite each other.
- **No local choice when damaged:** in the damaged state the only way out is to restore a copy, and that tombstones every record typed after the copy (also this device's local ones). Offer "Behåll det som finns på den här enheten".
- **Restore is not in the log:** the restore writes no change-log lines (D2 asked for "återställd"), and its toast is the only sign that newer records were removed.
- **"Läst" threshold is low:** a page counts as "read" at 20 letters and digits (`Masking.swift:94`). A page whose header is read but whose personnummer is handwritten or in a stamp is sent unmasked.
- **Erased person on another device:** B's open form for the erased person is dropped silently (`put` returns). B's in-memory sent list keeps the erased person's lines until a restart.

---

## 3. Walked scenarios a–j: what really happens

**a. New second device.**
1. `init` finds no local files, so `load()` → `absent` → `.looking` → `WaitingView`. Nothing is written to the shared file: saves go to `health-local.json` only.
2. When the list shows the file: if it is dataless, the coordinated read downloads it on the main thread (N2). Then `.read`, merge, `ready`, and one save.
3. **But** if the first gathering is empty, or 45 s pass, the state becomes `ready` → first-start page → an empty or new file is written at the next return to the app (N1).
4. When the real file turns up later, it is merged, so nothing is lost as long as the other devices' local copies exist. The people are duplicated.
5. "Börja här" only appears after 20 s and only flips the state. The write comes with the next save.

**b. Offline, file evicted, a dose added.**
1. Running app: `writeLocal` keeps the dose on the device. The coordinated write either errors or is `blocked`, so `waitingToShare` and a retry every 20 s (each a main-thread read, N2). The toast wrongly says it is not stored (N13).
2. Relaunched offline: the local copy loads, the shared file is `.unreadable` → `.waiting`, and the main view shows with the notice. A save goes local only, with no retry timer. The next load comes from the presenter or query when the download finishes, or from `syncNow` on the next return.
3. Back online: `.read` → merge → `first`, so save → `merged(onDisk, memory)`. **The dose is in the shared file. Nothing is overwritten.**

**c. Shared file damaged.**
- **At launch:** the bytes are parked ("Kunde inte läsas <time>", again at every launch) → `.damaged`. Saves go local only. The person can work on and can restore a copy (this tombstones everything newer than the copy, N13). The app never writes over it by itself after a relaunch.
- **On a device that is running and had read it before:** the next `saveNow` parks the bytes and writes its own memory over the file, silently. That is acceptable, because memory is the last good read plus local changes.
- **A 0-byte file** counts as "absent" (or "unreadable" in iCloud).

**d. iCloud off for a week, then on.** While off, everything is in `localRoot`, and the notice "Sparas bara på den här enheten" shows. At the next launch with iCloud on, the local files are merged into memory, then the cloud file is merged (`.looking` / `.waiting` meanwhile). The first save writes the union, and the offline `health.json` becomes "Sparat utan iCloud …".

**End state:**
- The records are the union.
- The papers, log, copies, series and sent lines from that week stay stranded locally (N7).
- If the device started empty during that week, the people are duplicated.
- A running app does not notice iCloud coming on until it restarts.

**e. A restores; B holds bad edits and saves a minute later.** A re-stamps every copy record with "now" and tombstones what is not in the copy, then merges and writes. B's save merges A's file with its own memory, and A's newer stamps win. **Both devices end on the restored state.**

**Records added on B before the restore that A knew about are tombstoned.**
- The confirmation says "Allt blir som det var då". The toast gives a count for 4 s, with no undo button and no log lines.
- They can be got back only by restoring "Före återställning", which brings back everything bad too.
- Records B added offline that A never saw survive (not tombstoned).
- A device whose clock runs ahead keeps its edits for that difference.

**f. A erases person 2; B was offline with new records of person 2.**
1. When B comes back, it loads A's file. The `erasedPersonIDs` union reaches B. `enforceErased` empties B's new records ("now" wins) and saves.
2. `checkPeopleOnThisDevice` moves B's shown person and operator to the first living person. B's open form for person 2 is dropped silently.
3. B's `health-local.json` is rewritten emptied at its next save, so it brings nothing back.
4. **But these bring data back:**
   - B's daily copy written while offline after a failed shared write (`dailySafetyCopy` runs in the `problem` branch).
   - B's log and "Skickat" lines appended offline. iCloud conflict versions of those files are never cleaned.
   
   All of these sync up after A's erase and stay: copies for 60 days, the log forever.

**g. Data protection.**
- The app has no background modes, so it is never launched while the device is locked. The Mac has no data protection.
- In the ~10 s after a lock: a shared read fails → `.unreadable`. `sharedLoaded` is already true, so nothing changes. A save is `blocked`, and `writeLocal` writes the full memory (a new file is allowed).
- **No path writes an empty `data`** in this state. **The one fault is the log append** (N4).

**h. `coordinator` / threads.**
- `watcher` is set before the first `load()` in `init`. With tests or a given root it is nil, and the coordinator has no presenter. Fine.
- No deadlock: the store's own presenter is skipped, and it implements no relinquish or save hooks.
- **The main thread does block** on coordinated iCloud reads and writes. At launch that can be a freeze or a watchdog kill (N2, unverified).

**i. Every `write(to:` in App/Sources.**
- The shared write (`:316`) is always `merged(onDisk, data)` ⊇ the file, except in two cases:
  - When the file is "absent" (N1, possibly empty).
  - When it is damaged (parked first).
- `writeLocal` (`:334`) writes memory unguarded. That is only harmful if the local read failed at init (not seen in practice).
- Log fallback (`:558`): replaces the file (N4).
- Erase rewrites, copy stripping and paper writes are coordinated and only shrink on purpose. `writeCopy` never writes when `data` is empty for the daily copy.

**j. Loops.**
- `load` saves only on the first read, while waiting, after a conflict merge, or when `tidy` changed something.
- `blankOldTombstones` is idempotent: it stamps `deletedAt + 30 d`, the same on every device.
- `enforceErased` is idempotent once round-tripped. In memory, the erased Person record is re-stamped on about half of the loads (N3): a bounded chain, not an endless loop.
- Own writes wake `load()` through the metadata query (2 calls per update), but those loads do not save.
- `retrySoon` repeats every 20 s while the file stays unreadable (reads only).

## Could not check without running
- Whether a coordinated read or write of a dataless iCloud file blocks the main thread, and for how long offline (N2).
- What the first `NSMetadataQuery` gathering returns on a fresh device (N1).
- Whether `CGEventSource.secondsSinceLastEventType` works in the Mac sandbox.
- The Face ID phase order with "Direkt" (N6).
- Whether iCloud makes a conflict version or a replacement when a new device creates `health.json` (N1).

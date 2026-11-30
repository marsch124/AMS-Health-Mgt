# Safety review 1 — data loss and privacy (commit 5cbe621, 2026-11-30)

Read-only review before real health data goes in. Code read by hand. `swift test --package-path Core` passes (104 tests, plus 15 extra runs with no crash). One throwaway script proved the decoding faults (D4). Nothing here was run in the app itself: the app has never been started.

Severity: **data loss** · **leak** · **wrong value** · **minor**. The most serious come first.

---

## Data loss

### D1. A file that cannot be read is treated as "no file" and written over (data loss)
- `App/Sources/Store.swift:183-190` (saveNow), `:94-98` (load), `App/Sources/HealthApp.swift:50` (first-start page).
- How it goes wrong: `try? Data(contentsOf:)` comes back nil when the file exists but cannot be read. That happens when iCloud has not downloaded it yet, when iOS has evicted it to save space and the device is offline, on an I/O error, or when the device is locked (`.completeFileProtectionUnlessOpen`). In all those cases `merge` is skipped silently, nothing is set aside, and memory is written over the shared file. The "Kunde inte läsas" copy is only made when the bytes were read but could not be decoded. At launch the same failed read leaves `data` empty, so `livePeople.isEmpty` shows **FirstStartView**.
- Scenario: a new Mac or iPad, or an iPhone at the clinic with no network whose `health.json` iOS has evicted. The app opens on "Välkommen", the person types the two names and taps "Börja". `putAll` → `saveNow` writes a file holding only those two new people over the whole record. Whether the coordinated `.forMerging` write downloads the file first is NOT verified. If it does not, everything is gone except the daily copies. If it does, the result is four people (two duplicates).
- Fix: (1) Keep a state "the file exists but is not loaded": check `fileExists` and the ubiquitous status. While it holds, show "Väntar på iCloud…" instead of the first-start page, and refuse every save. (2) In `saveNow`, if the file exists and its bytes cannot be read, do not write. Keep the change pending and tell the person. (3) Keep a local cache of the last good file in Application Support. Load it first, then merge iCloud on top, so the app works offline even when the iCloud copy has been evicted.

### D2. Restore from a safety copy is undone by the other devices (data loss of the restore)
- `Store.swift:257-263`.
- How it goes wrong: `restore` puts the old copy in memory and writes it with `merge: false`. The restored records keep their OLD `modifiedAt`. Every other device still holds the newer, bad versions in memory, tombstones included. On its next save it merges the disk with its memory, and newer wins, so the bad versions come back.
- Scenario: a wrong bulk change (or an import that went wrong) has reached the iPhone and the Mac. The person restores yesterday's copy on the Mac. Within seconds the iPhone saves, and the bad values and deletions are back. The toast still says "Återställd".
- Fix: re-stamp every restored record (`modifiedAt = now`, logged as "återställd"). Then save with `merge: true`. A record that exists now but not in the copy should be kept, or tombstoned on purpose and visibly, never silently.

### D3. Erase and restore write without merging, which drops another device's latest records (data loss)
- `Store.swift:261`, `:276-280` (`saveNow(merge: false)`).
- Scenario: Device B saves a new record (say a dose) and is then closed or suspended. Device A has not loaded that save yet when the person erases the other person, or restores. A writes its memory over the file and B's dose is gone. B gives it back only if B is still running with the dose in memory. After B restarts, only B's change-log line still holds it.
- Fix: erasing does not need `merge: false`. The blanked tombstones are newer, so they win a normal merge. Use `merge: true` for erase, and for restore as described in D2.

### D4. One malformed element empties a whole list, and the next save writes the empty list (data loss; proven)
- `Core/Sources/HealthCore/Decoding.swift:8` (`get` = `try? decodeIfPresent ?? fallback`), `Model.swift:609-611`.
- Proven with a script that compiled `Decoding.swift` and `Model.swift`:
  - `"doses": [ {dose}, null, {dose} ]` decodes as **0 doses**. Merging it with an equally fresh memory writes **0 doses** back. The same happens to every list field inside a record: one bad element in `paperIDs` empties the links.
  - A record whose `id` has the wrong type, or is missing, gets a NEW random id on every decode. Each load then adds one more copy: the merge gave 2 after two loads, and the number keeps growing.
  - A record whose `meta` is not an object becomes `personID ""` ("Vi två") with `modifiedAt = now`. It moves to the shared view and wins every merge, again on every decode.
- Top-level decoding succeeds, so the "Kunde inte läsas" parking copy is NOT made. Nothing tells the person, and only the daily copies (60 days) still hold the data.
- How it could happen: a hand edit, a sync or repair tool, a future version that changes a type, or a partial write.
- Fix: decode lists element by element with a lossy wrapper. Keep every element that fails as raw JSON and write it back untouched. Set a flag `hadUndecodable`, refuse a save that would shrink a list, and show the problem. If `id` is missing or wrong, keep the raw element instead of inventing an id. If `meta` is unreadable, use `modifiedAt = .distantPast` and keep the raw `personID`, never "now" and never "".

### D5. Records typed while iCloud is off live in a local file that is never merged back (data loss, invisible)
- `Store.swift:79-85`.
- How it goes wrong: when the ubiquity container is nil (iCloud signed out, iCloud Drive off for the app, or a sign-in in progress), the app silently uses Application Support. It starts empty, so the first-start page shows. When iCloud comes back, the app switches to the cloud file and ignores the local one.
- Fix: whenever the container becomes available, merge the local file into the cloud file, and keep the local one as a named copy. Until then, show a clear banner ("Sparas bara på den här enheten").

### D6. The change log can lose lines (data loss of "every saved version")
- `Store.swift:378-390`, `:297-303`; `App/Sources/Grund.swift:65-69`.
- How it goes wrong:
  - Lines are appended with an uncoordinated `FileHandle` into an iCloud file.
  - On iOS 16 and later, `UIDevice.current.name` returns just "iPhone" or "iPad" without a special entitlement. Two iPhones on one account therefore append to the same "iPhone 2026-11.jsonl", and iCloud conflict copies of log files are never merged.
  - The erase rewrites every device's log files with an atomic replace while those devices may be appending, so either the appended lines or the erasure can be lost.
- Fix: name the log file per device with a stable random id kept in UserDefaults (the shown name can stay "iPhone"). Use coordinated writes, and merge conflict versions of log files too.

### D7. Removed records are never really purged, and the purge starts an endless save loop after 180 days (serious; battery, iCloud churn)
- `Store.swift:283-291` with `:185` and `FileWatcher` `:461-466`.
- How it goes wrong: `purgeRemoved` drops tombstones older than 180 days from memory and calls `saveNow()`. `saveNow` merges the disk file, which still holds those tombstones, so they come straight back. The file is written, and the app's own write fires `presentedItemDidChange`: the coordinator is created without the presenter, so the presenter hears its own writes. That leads to `load` → purge → save → write → notification, without end. This starts once any record was removed more than 180 days ago. The good side effect: the tombstones never leave the file, so an old offline device cannot bring a deleted record back.
- Fix: delete `purgeRemoved` and keep tombstones forever (they are small). For privacy, empty the CONTENT of a tombstone after the undo window, the way `Erase.blank` does (see L6). Pass the presenter to the store's own `NSFileCoordinator(filePresenter:)` so it does not hear its own writes.

## Leaks

### L1. The lock can be passed: sheets, ⌘I and "Open in" appear above it (leak)
- `App/Sources/HealthApp.swift:50-54`; `App/Sources/MainView.swift:30-34`.
- How it goes wrong: `MainView` stays alive under `LockView` in a `ZStack`, and its `.sheet`s are presented ABOVE the whole ZStack. That gives three ways past the lock:
  - (a) A sheet that was open when the app locked (an edit form, Settings, the import tray) is still on top and still usable after the lock returns. Cancelling Face ID leaves it open.
  - (b) On the Mac, ⌘I "Importera dokument…" works while locked and opens the tray.
  - (c) `onOpenURL` ("Open in AMS Health Mgt" from Files or Mail) adds the paper, opens the tray, and can start sending it for reading while the app is locked.
- The app-switcher cover (`:54`) is in the same ZStack, so the switcher snapshot shows any open sheet, for example a blood value form.
- Fix: when locked, render only `LockView`, not `MainView`. That also dismisses every sheet. Queue opened URLs and ⌘I until unlocked. Put the switcher cover in a separate top-level window, or dismiss sheets on `.inactive`.

### L2. On the Mac the lock probably never re-arms (leak; needs running to confirm)
- `HealthApp.swift:56-64`.
- How it goes wrong: re-locking depends only on `scenePhase`. On macOS a visible window normally stays `.active` through app switching, the screen saver and screen lock. The app would stay open for hours.
- Fix: on macOS, also lock on `NSApplication.didResignActiveNotification` plus the set minutes, and on `NSWorkspace.screensDidSleepNotification` and `sessionDidResignActiveNotification`. Add an idle timer.

### L3. Masking fails open: a page is sent unmasked whenever on-device reading fails (leak)
- `App/Sources/ImportPages.swift:74` (`try? ... perform`), `:113-123`.
- How it goes wrong: if Vision throws or reads nothing (a sideways phone photo, a faint fax, handwriting, low contrast), there are no boxes, and the page is still JPEG'd and sent with the personnummer visible. It also happens when OCR misreads one digit as a letter ("1968O412-1234"), or splits the number across two observations (table cells). Name and address are never masked, although A57 asks for the address.
- Fix:
  - Do not send when `perform` throws, or when a page yields almost no text. Mark the paper "kunde inte maskeras" and let the person decide.
  - Black out the whole line after a "Personnummer/Pnr" label, and the text right of it.
  - Mask the known people's names and the address line, found by matching the label "Adress" or the postcode pattern.
  - Show `masked == 0` in the send log in a different word.

### L4. "Erase one person everywhere" misses several places, and other devices can bring data back (leak)
- `App/Sources/Grund.swift:56-88`; `Core/Sources/HealthCore/Export.swift:130-199`.
- Not reached:
  - `Serier/` (daily pulse, HRV, weight, blood pressure and sleep files named by person id).
  - `Skickat/` (paper titles, which are the original file names; `SentLine` has no personID).
  - The person's Garmin key in the Keychain (`GarminClient.swift:24-46`).
  - Files in the person's folder that no record points to.
  - Originals stored under ANOTHER device's papers folder (P1).
  - Conflict copies of log files.
  - iCloud's previous versions of `health.json` (not checked).
- Brought back:
  - A reading that fails after the erase recreates the full paper record (R2).
  - A device that was offline merges records it created meanwhile, and they are not blanked.
  - Another device keeps the erased id as its active person or operator (`Store.swift:68-69` checks this only at init), so new records and series files keep going to the erased person.
  - A device still offline writes its daily safety copy before syncing.
- Fix: erase `Serier/<id>__*`, Garmin keys and `Skickat` lines (add personID to `SentLine`). Delete the whole person folder in every known root. Keep a synced "erased ids" list that every device checks on load, putAll and series save, refusing records with those ids. Re-check activePerson/operator on every load.

### L5. The public repository names the owner and his private paths (leak)
- `App/Sources/PapersFolder.swift:6` gives the owner's first name and the exact private folder path of his health papers. The same path is on screen in `App/Sources/SettingsBasics.swift:44`.
- `Tools/release.sh:3,9-10` holds the user name, private folder paths and the App Store Connect ADMIN key id (the .p8 itself is not in the repo).
- `Docs/LANE-RULES.md:6` says "two people in Sweden". Together with the bundle id (surname) and the subject, that identifies who holds health records where.
- The Notion fixture (`Core/Tests/HealthCoreTests/Fixtures/notion/notion-export.json`) maps users "P1" and "P2", which look like the real owners' initials. Its visit titles look modelled on a real Notion; please confirm they are invented.
- Fix: scrub these, move `release.sh` out of the public repo, and remember that git history keeps them. Rewrite history, or accept the exposure.

### L6. A removed record keeps its full content forever (leak)
- `Store.swift:342-358`.
- A removed record keeps its full content in `health.json` (synced) and in every safety copy, forever (D7 means it is never purged). "Ta bort" does not remove the health words.
- Fix: after the undo window (for example 30 days), blank the tombstone's content the way `Erase.blank` does, keeping only id, meta and deletedAt. The change log already holds the version.

## Wrong values

### W1. Whole-record last-writer-wins drops a change made on another device (wrong value / lost edit)
- `Store.swift:306-318`; `Decoding.swift:25-34`.
- How it goes wrong: an edit form holds a copy of the record. "Spara" stamps `modifiedAt = now` and replaces the whole record, so a change another device made to OTHER fields while the form was open is overwritten. The FileWatcher merge does reach memory meanwhile, but not the form's copy.
- Ties: equal `modifiedAt` is decided by argument order (proven: `merged(a,b)` keeps a, `merged(b,a)` keeps b). `load` prefers memory and `saveNow` prefers the disk. `JSONEncoder .iso8601` drops sub-seconds (proven), while memory keeps them. Two devices editing the same record within one second can each keep showing their own version indefinitely.
- Fix: in `put`, compare the record's `modifiedAt` when the form opened with the one in the store now. If it changed, merge field by field, or ask. Store dates with fractional seconds, or truncate in memory too. Break ties deterministically, for example by `changedBy` plus device id.

### W2. Changing the papers folder can make a record open the WRONG paper; originals scatter between devices (wrong value / leak)
- `App/Sources/PapersFolder.swift:45-62`, `:16-31`.
- How it goes wrong:
  - The folder is chosen per device, while `Paper.file` is relative to whichever root each device uses.
  - `choose()` MOVES the shared fallback "Original" folder into this device's choice, so the other device (still on the fallback) loses the originals: "Originalfilen hittades inte".
  - A move that fails (not downloaded, an error) is ignored silently.
  - On a name clash (`if !fileExists(to)`) the move is skipped. The record then points at the OTHER file of the same name in the new folder. "2026-11-30 Labbsvar.pdf" is a very likely clash.
- Export lists these papers as missing, and erasing misses them.
- Fix: on a clash, move under a unique name and update `Paper.file` (put, logged). Use coordinated moves, and report what did not move. Store the chosen folder in synced settings, or look in both roots before saying "not found".

### W3. A paper filename clash can overwrite another original (data loss, rare)
- `PapersFolder.swift:84-89`.
- How it goes wrong: on a clash, the name gets a 4-hex tail without checking that the new name is free, and the write is `.forReplacing` + `.atomic`. Two different papers with the same day, title and 4-hex prefix overwrite each other.
- Fix: loop until a free name, and write with `.withoutOverwriting`.

### W4. A failed reading brings back a removed or erased paper (wrong value / leak)
- `App/Sources/ImportEngine.swift:161`, `:179-183`.
- How it goes wrong: `fail(id, …, base: p)` uses the copy taken BEFORE the up-to-180-second network call. If the paper was removed or erased during the call, `put` writes it back un-removed, with title and `searchText`.
- Fix: re-fetch with `store.data.paper(id)`, which skips removed papers, and do nothing if it is gone.

### W5. The printed name overrides the tray's person choice (wrong value, minor)
- `Core/Sources/HealthCore/ReadingMap.swift:221-224`.
- How it goes wrong: a paper that prints the other spouse's full name (as next of kin, or on a family invoice) is filed to that spouse. The confirm view shows the guess, so the person can correct it.
- Fix: when the tray's choice and the printed name disagree, ask instead of moving the paper.

## Minor

- **M1. The "what left this device" line is written only AFTER the reply** (`ImportEngine.swift:155-159`). A kill or crash during the request leaves no trace of a sending. The ceiling uses `sent`, which loads asynchronously after `attach` (`:54`, `:202-215`) and is not reserved between two parallel reads, so the first sends after a launch can pass the ceiling. Fix: write a "skickas" line before the request and complete it after. Await `loadSent` before the first read, and add an estimated cost to the running total before sending.
- **M2. The device-series save writes over a file it could not read** (`Core/Sources/HealthCore/SeriesFolder.swift:96-101`), the same pattern as D1. The values can be fetched again from Garmin or Apple Health, so this is minor.
- **M3. Export.**
  - Everything is held in memory about three times over (`Grund.swift:92-111`, `Export.swift:45-58`). A large set of papers can get the app killed on an iPhone.
  - The export omits `Serier/` and `Skickat/`.
  - `Tools/open-export.py` needs the third-party `cryptography` package, not "standard tools" as the recovery sheet says.
  - The crypto itself is sound: PBKDF2-SHA256 600 000 rounds with a random 16-byte salt, AES-256-GCM with a random CryptoKit nonce, the header (magic, rounds, salt) authenticated as AAD, rounds capped at 20 M, and `safePath` blocks "..".
- **M4. Two Apple Accounts do not share this file.** The ubiquity container is per account (`Store.swift:79`), so the wife's devices see an empty app and start a separate record. That is not a code fault, but it decides A55. Today it means two separate files, and the "Vi två" view never sees the other account's records.
- **M5. The Garmin key is stored `kSecAttrAccessibleAfterFirstUnlock`** (`GarminClient.swift:32`), not `…ThisDeviceOnly` like the reader key. It travels in encrypted device backups and to a new phone.
- **M6. The Notion re-import "changed in Notion" path drops some app-only fields** that are not in the fingerprint (`NotionImport.swift` around `:526`): a dose's `cost`, `meta.source`, and a confirmed provenance. Fix: copy them from the existing record as is done for `paperIDs`.
- **M7. `restore` ignores whether the "Före återställning" copy succeeded** (`Store.swift:259`). If the disk is full, it restores anyway with no copy of "now".

## Test crash "Index out of range" (seen once)
- Not reproduced in 15 extra runs.
- In `Core/Sources/HealthCore/*.swift`, no Array subscript was found whose index depends on Dictionary or Set order or on the clock. `median`, the `Vaccines.evaluate` indices, the `Masking` digits, `Labs.number` (`digits[$0]`) and the grouping maps are all guarded.
- Most likely sources, in order:
  1. A stale incremental build right after the merge. The merge changed record layouts in many files at once, and a mismatch can corrupt an array.
  2. A test that indexes a result after a non-fatal `XCTAssertEqual`, so an empty result crashes instead of failing: `EnheterTests.swift:115` (`Trend.lines(...)[0]`), `NotionTests.swift:161` (`p.visits[0]` right after asserting the count), `BlodTests.swift:89-93` (`draws[0]`), `ImportTests.swift:71` (`out.labs[0...3]`).
- Fix: use `try XCTUnwrap(x.first)` or guard the count in those tests, so a real failure is reported with its message.

## Checked and found sound
- The reader key is in the Keychain (`ThisDeviceOnly`, not synchronizable, data-protection keychain on the Mac). It is sent only as the `x-api-key` header and is never in a URL, the data file or a log. The Garmin key and token are headers only.
- The reply must fit the fixed form: unknown keys, missing required keys and wrong types are all rejected, and the whole reply fails (`ReadingMap.swift:85-126`). `max_tokens` and `refusal` stop it. Nothing in a reply can trigger an action.
- Only re-rendered, masked JPEGs are sent: no PDF text layer and no metadata. The original file is copied in and never changed or sent. Duplicates by sha256 point to the existing paper, which keeps its "Försök igen".
- Nothing is written to Apple Health (`toShare: []`).
- No `print`, `NSLog` or `Logger` calls. The notification text is only a count. The clipboard is only read (paste).
- The Notion import copies files (never moves them), refuses ".." paths, and leaves "untouched" any record edited or removed in the app.
- Safety copies are read back and counted before they count. The newer-format guard holds writes back.

## Could not check without running the app
- Whether a coordinated `.forMerging` write downloads a not-yet-local iCloud file first (decides how bad D1 is).
- `scenePhase` on the Mac (L2).
- The `presentedItemDidChange` self-notification loop in practice (D7).
- What `UIDevice.name` returns on these iPhones (D6).
- Whether a sheet really draws above `LockView` on both platforms (L1). Standard SwiftUI says it does.
- Masking on real photographed papers (L3).
- iCloud old versions after an erase.
- Memory use of a large export.

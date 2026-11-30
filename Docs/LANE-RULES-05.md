# Lane rules for 0.5 — Hälsoärenden + Läkemedel (read after `Docs/LANE-RULES.md`, which still holds in full)

Two helpers build two parts at the same time, each in its OWN worktree. The lead merges. Everything in `LANE-RULES.md` applies (where you work, data, look, words, tests, report) — this file only adds what changed since 0.1.

## The look since 0.4 — copy it, do not invent a new one
Every part page is built the same way. Read these two pages as your template before you write a line: `App/Sources/KontakterScreen.swift` and `App/Sources/LivslangdScreen.swift` (and `VaccinScreen.swift` for the pieces).
1. Top: three **tiles** (`VaccinTile`) — a figure with its name under it; amber (`Look.missing`) ONLY when the tile counts something that is missing / left to do.
2. Beside / under the tiles: the page's ONE full-colour main button (`MainButtonStyle(module:)`).
3. Then **cards** (`VaccinCard(module:symbol:title:)`), each a list of lines in columns (`DoseLine` — columns from 560 pt wide, stacked on iPhone; `CardLine`, `MissingChip(word:)`, `SmallButton`, `MoreButton`, `PaperCount` in `VaccinScreen.swift` / `PagePieces.swift`). 15 lines shown, then "Visa alla N".
4. Edit forms are sheets with "Avbryt" / "Spara", `.macSheetFrame` on the Mac (see `VaccinForm.swift`, `TidslinjeEditView.swift`).
Use your part's colour everywhere on your pages: `Modules.module("arenden")` (blue) / `Modules.module("lakemedel")` (violet). Links and small buttons take the PART's colour too (`.tint(m.ink(scheme))`), never the app accent.

## Traps already paid for (do not pay again)
- `.accessibilityIdentifier` on a plain `VStack`/`HStack` overrides its children's ids — put ids on a `Text` or `Button`.
- An empty cell in a column row gives up its width and shifts the other columns: give it a "—".
- A year is never grouped: `Text(verbatim:)` or `String(year)`.
- A `Button` wrapping a whole card hides the ids inside it.
- On the Mac the sidebar takes ~345 pt: a narrow Mac window is not an iPhone. iPhone = stacked layout (`ViewThatFits` / width checks as in `DoseLine`).
- New `c.get(` / `c.opt(` calls need `try`.
- Lists inside a `Form` on the Mac: `.onMove` does nothing there — do not build reordering with it.

## Data for 0.5 (format 2 — already in `Model.swift` on your branch; do NOT add or rename stored fields without saying so in your report)
- `Medicine` has new fields: `kind, strength, reason, prescriber, atc, productNumber, slots, asNeeded, timeCritical, withdrawalsLeft, validUntil, stopReason, note`.
- `Intake` (list `data.intakes`): one moment a medicine was due and what the person did — `status` "tagit" / "senare" / "hoppat", `why`. ALWAYS make its id with `Intake.id(medicine:day:slot:)` so the same tick on two devices is one record.
- `CaseNote` (list `data.caseNotes`): a line in a case folder — `kind` "fraga" / "steg" / "dagbok".
- `TimelineEntry` has `said`, `next`, `afterAskedAt` (the 30-second note after a visit). `Person` has `medicineListCheckedDay`.
- A visit belongs to a case through `TimelineEntry.conditionIDs`; a medicine through `Medicine.conditionIDs`; own care through `OwnCare.conditionIDs`.
- The owner's real records came from older notes: conditions, medicines (most with only name, substance, dosage, in use, dates), own-care lines and visits. Most new fields are EMPTY on them — every screen must look right with empty fields (no "nil", no lonely labels, no amber alarm for every old record: amber only where the person would really want to fill something in).

## Stubs that are yours (replace the whole file)
- arenden lane: `Core/Sources/HealthCore/Arenden.swift` (`ArendenRules.figure`, `.todayItems` keep their signatures), `Sample+Arenden.swift`, `App/Sources/ArendenScreen.swift`.
- lakemedel lane: `Core/Sources/HealthCore/Lakemedel.swift` (`LakemedelRules.figure`, `.todayItems`), `Sample+Lakemedel.swift`, `App/Sources/LakemedelScreen.swift`.
New files start with your prefix (`Arenden…` / `Lakemedel…`). `Today.swift`, `MainView.swift`, `Modules.swift`, `Model.swift`, `Sample.swift` are already wired — do not edit them (need a change there? say it in your report).
Sample days: `addArenden(to:today:)` / `addLakemedel(to:today:)` get today's day, so "a visit in two days" and "due today" are true whenever the sample is shown. Keep every id fixed (`"cond_…"`, `"med_…"`), people `Sample.erik` / `Sample.maria`.

## Facts
`Docs/research/facts-lakemedel.md` (checked 2026-11-30) is the ONLY source for Swedish medicine facts, links and phone numbers. What it lists as NOT VERIFIED stays out of the app. Dated facts shown on screen go into `Core/Sources/HealthCore/Resources/<lane>-facts.json` with `source` and `checked`, as `vaccin-facts.json` does.

## The app informs, it never advises
No "du bör", no "ta", no "säkert", no clash verdict, no judgement of a dose, a symptom level or a trend. A diary level is the person's own number, shown against their own past only. Never write a diagnosis code that is not printed on a paper or typed by the person.

## Do not
Start a simulator, run UI tests, open the app on screen, open any `amspara://` address (it opens the owner's real task app), touch Guide texts / What's new / SPEC / version numbers (the lead's texts helper does that from your report), touch the other lane's files.

## Build and test in your own worktree (all three must pass before you commit)
- `swift test --package-path Core`
- `xcodegen generate && xcodebuild -project AMSHealthMgt.xcodeproj -scheme AMSHealthMgt -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error|BUILD"`
- the same with `-destination 'generic/platform=iOS Simulator'` (compiles only).
Commit on your branch (`git add -A && git commit`). Do not push, do not merge.

## Picture arguments (the lead's screen walker needs them)
Add your screens to `App/Sources/PictureArgs.swift` the way the others are (see `Docs/PICTURE-ARGS.md`): every sheet and every deeper page of yours must be reachable with `-show:<key>` so it can be photographed without tapping. List your keys in your report.

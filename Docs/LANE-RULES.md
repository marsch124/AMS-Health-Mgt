# Lane rules — AMS Health Mgt 0.1 (read all of it before you write a line)

You are one of several helpers building one app at the same time, each in your OWN copy of the repository (a git worktree) on your own branch. The owner is not technical; the lead (who briefed you) merges your branch.

## The app in five lines
A private health-records app for exactly two people in Sweden, iPhone + iPad + Mac, SwiftUI, in SWEDISH. Never sold or offered to anyone else. Aim: a doctor, nurse, dentist or medical secretary would be proud of it. It shows a person's own records and published sources; it NEVER gives personal medical advice, never judges a value, never suggests a treatment.
Read: `README.md`, `Core/Sources/HealthCore/*.swift` (the records — `Model.swift` first), `App/Sources/Store.swift`, `Theme.swift`, `MainView.swift`. Research with sources and dates: `Docs/research/` (facts-costs.md, facts-vaccines-helplines-sources.md, panel-2.md = 12 professionals' corrections, design-panel.md).

## Where you work
- ONLY in your own worktree folder (given in your brief). Never touch `~/Developer/AMS-Health-Mgt` itself, another lane's worktree, another app, the owner's iCloud or Documents folders, Notion, or any real data.
- ONLY the files your brief gives you, plus NEW files whose names start with your lane's prefix. If you must touch a shared file (`Model.swift`, `Store.swift`, `Theme.swift`, `MainView.swift`, `Modules.swift`, `Today.swift`, `Sample.swift`, `project.yml`), keep the edit to a few lines and name it in your report.
- Stubs marked `// STUB — replaced by the "<lane>" lane` are yours only if they name your lane. Call other lanes' types by name (they exist as stubs and will be real after the merge): `BlodScreen()`, `TrendsScreen()`, `ShowScreen()`, `ProfileScreen()`, `LifestyleFormView()`, `NotionImportView()`, `GuideView()`, `WhatsNewView()`, `ReadingSettingsSection()`, `DevicesSettingsSection()`, `ImportTray()`.
- Never start a simulator, never run UI tests, never open the app on screen (other work is using the screen and the simulators). You build and run rule tests only:
  - `swift test --package-path Core`
  - `xcodegen generate && xcodebuild -project AMSHealthMgt.xcodeproj -scheme AMSHealthMgt -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error|BUILD"`
  - the same with `-destination 'generic/platform=iOS Simulator'` (this only compiles; it starts nothing).
  All three must pass before you commit. Commit on your branch (`git add -A && git commit`), do not push, do not merge.

## Data — nothing may ever be lost, nothing real in the repository
- All records go through `Store`: `store.put(record, in: \.doses)`, `store.putAll`, `store.remove(id, in:, undoWord:)`, `store.confirm(id, in:)`, `store.updateSettings`. Never write `health.json` yourself. Every change is logged with before and after by `Store`.
- Read with `store.data.of(store.data.doses, store.personFilter)` and friends (`store.personFilter` is "" when "Vi två" is shown; a new record's person is `store.personForNew`).
- A new STORED field: add it to the record in `Model.swift` with tolerant decoding (`c.get(.key, default)`), in the init, and say so in your report. Never rename or remove a stored field.
- Dated facts (schedules, amounts, phone numbers, ranges, formula tables) are DATA with source and date: a JSON file in `Core/Sources/HealthCore/Resources/` (your lane's prefix), each fact with `"source"` (URL) and `"checked"` ("2026-11-30") and shown with them on screen. Never hard-coded in a screen. Only facts marked verified in `Docs/research/` or looked up by you today on the official page (give the URL) — a fact you could not verify is left out and listed in your report as "NOT VERIFIED". Nothing from memory.
- Invented data only: people "Erik Testsson" (born 1968-04-12) and "Maria Testsson" (born 1970-09-03) from `Sample.swift`, invented values, clinics called "Exempel…". No personnummer that could be real (write "19680412-XXXX"). No logos or page layouts of 1177, regions or pharmacies.
- Units, names and numbers stay EXACTLY as printed: decimal comma ("0,5"), the prefix is part of a lab name ("fP-Glukos", "B-HbA1c"), HbA1c stays mmol/mol, nothing is converted silently. Dates show as 2026-11-30 (as 1177 prints them); a space as thousands separator; years never grouped ("2026", not "2 026" — in SwiftUI use `Text(verbatim:)` or String(year), never a number formatter on a year).
- Health words stay out of side channels: no `print`/log of record contents, no health word in a notification on the lock screen ("Dags för din påminnelse"), no record text to Spotlight or the clipboard.

## Look (the owner picked look 2 "Flikar": full-width colour bands)
- Icons: Apple's SF Symbols ONLY (`Image(systemName:)`). No emoji, no custom drawings, no glow.
- Each part has its own colour: `Modules.module("vaccin")` → `.fill` (full colour, white text on it) and `.ink(scheme)` (headings, symbols, marks on the page). Use your part's colour for headings (`PartHeading`), the main button and marks. NEVER teal/turquoise. RED means only "Försenad" (overdue) — `Look.overdue`. A value outside a lab's range is never red.
- Compact: minimal padding, Apple's standard text styles only (`.headline`, `.body`, `.subheadline`, `.footnote` — never a fixed size), rows as tall as their words. But every tappable thing keeps a 44 × 44 pt hit area, and every screen must still work at the largest accessibility text size (side-by-side things stack: use `ViewThatFits` or `dynamicTypeSize` checks).
- The main button of a page is ALWAYS full colour: `.buttonStyle(MainButtonStyle(module: m))`. Never grey.
- Every page where something is changed has "Avbryt" and "Spara" (or "Klar") in the toolbar (`.cancellationAction` / `.confirmationAction`); on the Mac Escape is Avbryt (`.keyboardShortcut(.cancelAction)` comes with cancellationAction — check it works in a sheet).
- A figure stands directly BESIDE its name ("9 doser", "Vikt 78,4 kg") — never alone at the far right of a row.
- Order is changed by drag and drop, never by arrow buttons. A drag or key-hold step is said in words on the screen itself.
- A mark never stands alone and means ONE thing in the whole app: use `Mark` + `MarkLabel` from `Modules.swift`/`Theme.swift` (e.g. `MarkLabel(mark: record.meta.provenance.mark)`). Every value shows where it came from (the provenance mark with its word) and, when it has a paper, the paperclip "Original" one tap away. Need a new mark? Add a case to `Mark` (symbol, word, meaning) and say so in your report. A button that is only a symbol gets a word unless everyone knows it (+ and the gear).
- When a tap is not obvious, the screen says what it does. Empty screens invite ("Lägg till din första dos"), never apologise.
- Charts (Swift Charts): one calm style — the lab's range as a pale band, real measurements as DOTS on a true time axis (three values in ten years are three dots, not a smooth curve), a one-sentence text summary above every chart, `.accessibilityLabel` with that sentence. Never draw two different measuring methods on one line.
- VoiceOver: every row has a full spoken label; values are spoken in Swedish. Colour is never the only cue (shape + word). Honour Reduce Motion.
- Mac: it is a Mac app, not a wide iPhone — keyboard shortcuts for the main actions, drag and drop of files where it fits, sheets with a sensible `frame(minWidth:minHeight:)`.

## Words
- Everything the user reads is Swedish, plain, short. Sentence case. "Dagbok" for a personal diary ("journal" means the medical record). Use the words on the papers: grundvaccination, dos 1, påfyllnadsdos, batchnummer, vaccinatör, remiss, kallelse, referensintervall, provtagningsdatum.
- The app informs. Never "du bör", never "farligt", never "säkert", never "bra/dåligt" about a value or trend. A trend is shown against the person's own past, never against others, never as cause and effect.
- Code comments and identifiers in English; comments say WHY.

## Tests (lean)
- Every new RULE gets one small test in `Core/Tests/HealthCoreTests/<Lane>Tests.swift` (seconds). Put rules in Core (no SwiftUI there) so they can be tested.
- Every new SCREEN gets `.accessibilityIdentifier`s on its main things and ONE screen test in `UITests/<Lane>UITests.swift` that finds things by identifier, launching with `["-uiTesting", "-sample", "-open", "<part key>"]`. Write it; do NOT run it.

## Your report (at most 25 lines)
1. What you built, screen by screen, with the exact Swedish words and numbers a user sees with the sample data.
2. Files changed/added; any shared file touched and why; any new stored field; any new mark.
3. Hooks the lead must wire after the merge (a line for `Today.items`, `Figures.line`, `Sample.make`, Settings sections …).
4. Facts used with source + date, and every fact NOT VERIFIED.
5. What you did not finish, and anything you are unsure of. Say it plainly — an honest gap is fine, a hidden one is not.

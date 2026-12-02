# Lane rules for 1.3 — Sömn (read after LANE-RULES.md, LANE-RULES-1.1.md and LANE-RULES-1.2.md; they still hold in full)

Colour `Modules.module("somn")` (vinröd 8E1B3A / F29AB0). No teal. Amber = "something is missing" ONLY, red = "Försenad" ONLY — in Sömn
nothing is red or amber for a night: a short night has no colour, no score, no "bör". Mac first. Mac text fields `TypingRow` / `.macBoxed()`;
days by own day button + `.graphical` picker; every sheet Avbryt + Spara, Escape = Avbryt, `macSheetFrame`; SF Symbol + word on every
button; invented values only (Erik / Maria); Swedish words. Never touch another app (Magic Morning Routine included).

## What 1.3 is (his answers, 2 Dec 2026)
1 Garmin nights on one page: hours + stages (djup/lätt/REM/vaken), bed + wake time, overnight HRV + resting pulse, body battery + stress,
night breathing (SpO2 average + lowest, breaths/min). READ when the page opens (`SleepNight`, `SleepRules`), NEVER stored. No Garmin key → say so plainly.
2 Tone: plain and calm. A goal bar only: hours against the person's goal (`SleepRules.goalFraction/goalLine`; goal = `Person.sleepGoalMinutes`, default 7 h,
changed on the page). No Garmin score, no colour for short nights, no streak.
3 NO diary, NO evening tracking (he said so). Weekly note Sunday 19:00 (`SleepRules.weekNote`), local notification, own switch "Veckonotis om sömn" (UserDefaults, device only, default ON).
4 Problems list (`SleepProblem` + `SleepAttempt`): kind, since, still-there, what was tried (free text OR a medicine picked from `SleepRules.sleepMedicines`), helped ja/lite/nej.
5 Snoring / breathing section (`SnoreNote`, `SleepAid`): notes (mine or someone else noticed), aids (CPAP, mouthguard, nose, side-sleeping, sleep study "utredning") with from/to and helped.
6 Links: sleep medicines already in Läkemedel (tap opens the medicine), evening meals from Kost (`SleepRules.eveningMeals`, tap opens Kost), a small "Sinne" button (hearing/tinnitus part comes later), and ONE button
`MorningAppLink.word` → `openURL(MorningAppLink.url)` ("Morgonrutinen är inte installerad på den här enheten" if it cannot open) + `MorningAppLink.note`. Copying the Morning app's nights in is a LATER release of that app.
7 Doctor page "Visa för läkaren" from `SleepRules.doctorPage`: last 30 nights summary, problems + what was tried, snoring/apnea, aids/studies, sleep medicines in use. "Skriv ut" + "Dela som PDF" like `KostDoctorView`/`KostDoctorPDF`.

## Data format 11 (fixed — never add another stored field)
`SleepProblem`, `SleepAttempt`, `SnoreNote`, `SleepAid`, `Person.sleepGoalMinutes` in `Core/…/Sleep.swift` + Model (done, tested, wired into Model/DataGuard/Export/SettingsLog/Modules/Sample/Guide colour word).
Lists `data.sleepProblems / snoreNotes / sleepAids`. Sample nights: `Sample.nights(today:)` (public; use it for pictures and `-sample` runs).

## Lanes (Sonnet, each in its own worktree; report once, at most 15 lines; do not touch files of the other lane)
**"sida"** — `SomnScreen.swift`, `SomnForms.swift`, `SomnDoctorView.swift`, `SomnDoctorPDF.swift`, MainView/ShowScreen/PictureArgs hooks for part `somn` (copy how `kost` is hooked;
Today strip: NOTHING for Sömn). Page top → bottom: tiles (nätter 7 dagar / problem som pågår / hjälpmedel) → main pair "Nytt problem" + "Ny anteckning om snarkning" →
card "Senaste natten" (goal bar + `goalLine`, stages line, bed/wake, then the small figures HRV / vilopuls / body battery / stress / `breathingLine`) → card "Senaste 7 nätterna" (one small bar per night,
bars grey-scale of the module colour, NO red) → "Sömnproblem" (+ "Det jag provat") → "Snarkning och andning" (notes + aids, "Nytt hjälpmedel") → "Läkemedel för sömn" → "Kvällsmat de senaste dagarna" + Sinne button
→ card "Morgonrutinen" (the one link button + note) → "Visa för läkaren" → footer `SleepRules.footer`. Mac wide: nights left, the rest in the side column (`MacColumns`).
Sheets: `SleepProblemForm`, `SleepAttemptForm` (medicine picker), `SnoreForm`, `SleepAidForm`, `SleepGoalForm` (goal in 15-min steps). The page gets its nights from the data lane's `SomnNights.load(person:)`
(async; until then use `Sample.nights()` when `RunMode` is sample/UI test). Picture keys `-show:somnProblem|somnSnore|somnAid|somnDoctor|somnGoal`. One screen test `UITests/SomnUITests.swift` (open Sömn → "Nytt problem" exists → open + Avbryt).
**"data"** — `Core/…/SeriesSleep.swift` (pure, forgiving readers of Garmin replies → `[SleepNight]`: the nights range `/sleep-service/sleep/dailySleepSummariesByDate?startDate&endDate` (items may be wrapped in `dailySleepDTO`;
fields sleepTimeSeconds, deepSleepSeconds, lightSleepSeconds, remSleepSeconds, awakeSleepSeconds, sleepStartTimestampLocal/GMT, sleepEndTimestampLocal/GMT, averageSpO2Value, lowestSpO2Value, averageRespirationValue, avgOvernightHrv,
restingHeartRate, bodyBatteryChange, sleepScores ignored), plus per-day `/usersummary-service/v2/dailysummaries` for stress.avgLevel, bodyBattery latest/charged, and `SeriesGarmin.hrvDays/restingDays` for HRV + pulse
(merge by day; every field optional; unknown → nil). Tests in `Core/Tests/HealthCoreTests/SomnReadTests.swift` with INVENTED JSON.) App: `App/Sources/SomnNights.swift` (`SomnNights.load(person:days:)` → [SleepNight], 30 days,
in-memory cache for 10 minutes, `[]` without a key / in a UI test / offline, never on the main thread, same client as `KostGarmin`), `SomnNotes.swift` (the Sunday 19:00 weekly note: a switch row view `SleepWeeklyNoteSwitch` for the page,
scheduling like `UVNotifier`, text from `SleepRules.weekNote`, skipped when fewer than 3 nights), `Store.erasePerson` needs nothing (no files). Settings › Garmin text: no change.
**"texter"** (after both) — What's new 1.3 (extensive), How it works part "Sömn" + Signs, SPEC.md, `Docs/what-to-test/1.3.txt` + `1.3.mac.txt`.

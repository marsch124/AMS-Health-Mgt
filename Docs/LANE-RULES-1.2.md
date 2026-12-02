# Lane rules for 1.2 — Kost (read after LANE-RULES.md and LANE-RULES-1.1.md; they still hold in full)

Colour `Modules.module("kost")` (himmelsblå 0A7EC2 / 7CC4F2). No teal. Amber = "something is missing" ONLY, red = "Försenad" ONLY —
and in Kost NOTHING is red or amber for food: a day outside the plan has no colour, no count, no streak anywhere.
Mac first. Mac text fields `TypingRow` / `.macBoxed()`; days by own day button + `.graphical` picker; every sheet Avbryt + Spara,
Escape = Avbryt, `macSheetFrame`; SF Symbol + word on every button; invented values only (Erik / Maria); Swedish words.

## What 1.2 is (his answers, 2 Dec 2026)
He is a sugar addict (sockerberoende) and works the Anonymous Overeaters way. The tone is QUIET AND KIND: the app never judges food,
never counts calories, never counts days in a row, never shows a "streak lost". Anna sees it like every other part.
1 Food diary, light: a meal = day, time, kind (`MealKind.all`), a few words, "Enligt min plan / Utanför min plan" (`MealNote.plan`,
optional, plain words, no colour), symptom chips (`FoodSymptom.all`, "Mådde bra" included), optional photo.
2 "Min matplan": his own written lines (`FoodPlan`, newest `validFrom` in force, older ones history). The app never edits or grades it.
3 Sugar side lives in the **Big 12S** app: a card "Big 12S" with the three links `Big12SLinks.all` (open with `openURL`; if it cannot
open, say "Big 12S är inte installerad på den här enheten") + `Big12SLinks.note`. NOTHING is copied from Big 12S.
4 Medical diets (`DietPlan`: name, who advised, from/to day, rules, optional case) — "Kost på ordination".
5 Nutrient blood values (`KostRules.latestNutrients`, tap opens the existing blood value detail), supplements
(`KostRules.supplements` = Läkemedel kind "kosttillskott", tap opens the medicine), weight (`KostRules.weightLine`; weight values come
from Apple Health / Garmin / typed `Measurement`s — "Ny vikt" can reuse the existing measure form `EnheterMeasureForm`).
6 Meal photo → Claude lists what is on the plate AND checks it line by line against the plan (`PlatePrompt` / `PlateReply`, fixed footer
`PlatePrompt.footer`, cost line shown before sending like `HudPhotos.compare`; only when a key is set and reading is on). The check is
only ever shown as plain words "stämmer / stämmer inte / kan inte ses" per plan line — no colour, no score, never a verdict on the person.
7 Garmin: hydration / nutrition read like the other Garmin series (`GarminClient`, `SeriesGarmin`); if the Garmin key is missing show nothing.
8 Doctor / dietitian page "Visa för dietisten" from `KostRules.doctorPage`: plan, diets, supplements, nutrient values, weight, last 14 days
diary + symptom line; "Skriv ut" + "Dela som PDF" (like `HudDoctorView` / `HudDoctorPDF`).

## Data format 10 (fixed — never add another stored field)
`MealNote`, `FoodPlan`, `DietPlan` in `Core/…/Kost.swift` (done, tested, wired into Model/DataGuard/Export/SettingsLog/Modules/Sample).
Lists `data.meals / foodPlans / diets`. Photos: `<container>/Data/Kostfoton/<personID>/<id>.jpg` (same code pattern as `HudPhotos`:
downscale 2400 px, JPEG 0.85, sha256, coordinated write; erase removes the folder). Sample photos "sample/…" drawn in code like `HudPix`.

## Lanes (Sonnet, each in its own worktree; report once, at most 15 lines; do not touch files of the other lane)
**"sida"** — `KostScreen.swift`, `KostForms.swift`, `KostDoctorView.swift`, `KostDoctorPDF.swift`, MainView/ShowScreen/PictureArgs
hooks for the part `kost` (copy how `hud` is hooked). Page top → bottom: tiles (måltider 7 dagar / dagar skrivna 14 / kosttillskott) →
main pair "Ny måltid" (⌘N) + "Min matplan" → card "Big 12S" (3 link buttons + note) → card "Min matplan" (current lines, since day,
"Ändra planen" = new version, "Tidigare planer" folded) → card "Dagbok" (last 14 days grouped by day, each meal `KostRules.mealLine`,
plan word `KostRules.planWord`, symptoms; tap = edit; photo thumb; the small line `KostRules.symptomLine` under the heading "Det jag skrivit efter maten")
→ "Kost på ordination" (+ "Ny ordination") → "Näringsvärden" → "Kosttillskott" → "Vikt" → "Visa för dietisten" → footer `KostRules.planFooter`.
Mac wide: diary left, plan + Big 12S + the rest in the side column (`MacColumns`). Sheets: `MealForm(existing:personID:)` (day, time,
kind chips, text, plan three-way ja / nej / inte sagt, symptom `ChipFlow`, photo via `KostPhotoButton`, note), `FoodPlanForm` (one rule per line
in a multi-line field, `validFrom`), `DietForm`. Picture keys `-show:kostMeal|kostPlan|kostDiet|kostDoctor|kostPhoto`. One screen test
`UITests/KostUITests.swift` (open Kost → "Ny måltid" exists → open + Avbryt). Today strip: NOTHING for Kost (no nagging).
**"foto"** — `KostShared.swift`: `KostPhotos.save/image/remove/read` (`ClaudeReader`-style call built like `ReadingClient.compareSkin`, one image
block + `PlatePrompt`; log the cost; `store.put(reply.applied(to: meal), in: \.meals)`), `KostPhotoButton(person:mealID:onSaved:)`
(iPhone: camera via `UIImagePickerController` or the existing `GhostCamera` without ghost; Mac: file importer, drop, "Ta bild med iPhone"),
`KostPix` (sample plates drawn in code), `KostGarmin` (hydration / nutrition days from Garmin, shown in the page's "Vikt och vatten" line;
never on the main thread, never in a test run), `Store.erasePerson` removes `Kostfoton/<personID>`. Plate reading result card
`PlateResultCard(meal:)` (foods, sweet word, plan lines with plain words, footer).
**"texter"** (after both) — What's new 1.2 (extensive), How it works part "Kost" + Signs, SPEC.md, `Docs/what-to-test/1.2.txt` + `1.2.mac.txt`.

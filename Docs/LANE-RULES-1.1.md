# Lane rules for 1.1 — Hud (read after LANE-RULES.md, -05, -06, -07, -081, -09, -10, -11, which still hold in full)

**Mac first** (the owner's pick): the Mac page and sheets are what he looks at; the iPhone must work, and only the iPhone
has the ghost camera. Colour: `Modules.module("hud")` (terrakotta A34A36 / F2A58E). No teal. Amber (`Look.missing`) =
"something is missing" ONLY. Red = "Försenad" ONLY. Main button always full colour. Every edit sheet: Avbryt + Spara,
Escape = Avbryt, `macSheetFrame`. Swedish words. Invented values only (Erik / Maria, "Exempel…"). SF Symbols, symbol +
word on every button. Mac text fields: `TypingRow` / `.macBoxed()` (text from the left — see LANE-RULES-07/071).
Days: own day button + `.graphical` picker (see Tandvård "Ny åtgärd"), never the compact DatePicker. Drag to arrange,
never arrows. A line leaving a list is "Ta bort" from the list ("Remove"), never "Radera" unless really gone.

## What 1.1 is (his 12 answers, 2 Dec 2026)
1 Marks (moles) on the SAME body map zones as Kroppsvård (`BodyZone.all`), tap a zone → its marks → a mark's photos over time.
2 Photos on the iPhone with a ghost of the last photo on top; the Mac shows and compares side by side. Photos stay INSIDE
the app (behind the lock, iCloud) — never Apple Photos, no import from Photos. (Mac: "Välj fil", drop, "Ta bild med iPhone".)
3 Claude compares two photos of one mark: list of differences + ABCDE each ja / nej / kan inte ses; under it ALWAYS the fixed
`SkinComparePrompt.footer`. Cost line shown before sending (~0,30 kr per comparison). Only when a key is set and reading is on.
4 Flare-ups (Hudbesvär): kind, place on the map, 0–10, photo(s), medicines from Läkemedel + typed "used", helped?, trigger chips.
5 Sun: UV today (Open-Meteo, any place; attribution "Väderdata från Open-Meteo.com (CC BY 4.0)" on the card), sunburns (day,
places, level, where), skin type per person (set once, SSM's six lines), sunscreens (brand, SPF, opened day, open-jar months).
6 Reminders: own skin check every 3 months (Today line `.skinCheck`, via the existing evening summary), yearly doctor check
(Today line `.skinDoctor`, gone when a "hudlakare" visit is booked), strong-sun morning note (08:00, local notifications planned
from the forecast each time the app opens; a per-device switch "Stark sol på morgonen", ON by default).
7 Doctor page "Visa för hudläkaren": every mark first vs latest photo + Claude's notes; sunburns by year + skin type; flare-ups
last 12 months with what helped; "Skriv ut" + "Dela som PDF" (one A4 per… as many A4 pages as the photos need).
8 Nothing old to bring in.

## Data format 9 (fixed — never add another stored field)
`SkinMark`, `SkinPhoto`, `SkinFlare`, `Sunburn`, `Sunscreen` in `Core/…/Hud.swift`; lists `data.skinMarks / skinPhotos /
skinFlares / sunburns / sunscreens`; `Person.skinType` ("1"–"6"), `Person.skinCheckDay`. Visit kind "hudlakare" (Hudläkare).
Rules: `HudRules` (marks, followed, ended, photos(mark:|flare:|sunburn:), ghost, defaultPair, markLine, placeLine, flares,
ongoing, flareLine, usedLine, triggerCounts, sunburns, sunburnsByYear, sunscreens, goodUntil, isOld, sunscreenLine,
skinTypeWord, map → [zone: HudZone(marks, flareNow)], mapLine, lastOwnCheck, ownCheckDue, toPhotograph, doctorVisits,
bookedDoctor, doctorDue, todayItems, figure, doctorPage), `UVRules`, `HudFacts.shared`, `SkinComparePrompt`, `SkinCompareReply`,
word tables `SkinTrouble`, `SkinTrigger`, `BurnLevel`, `Helped`. Marks: `Mark.compared` "Jämförd", `Mark.strongSun` "Stark sol".
Sample: `Sample.addHud` (photo files "sample/mark-a.jpg", mark-b, mark-c, mark-d, flare — DRAWN IN CODE by HudPhotos.image).

## Shared App pieces (App/Sources/HudShared.swift) — signatures FIXED
`HudPhotos.folder/save/image/jpeg/remove/compare`, `HudPhotoView(photo:showDay:)`, `HudPhotoButton(word:person:markID:flareID:
sunburnID:ghost:id:onSaved:)`, `UVCard()`. Lane "foto" owns that file's bodies; lane "sida" only calls them.

## Lanes (Sonnet, each in its own worktree; report once, at most 15 lines)
**"sida"** — `HudScreen.swift` + new files `HudKartaView.swift`, `HudMarkView.swift`, `HudForms.swift`, `HudDoctorView.swift`,
`HudDoctorPDF.swift`: page top → bottom: Today-like cards for a due check ("Dags för hudkollen" + list of marks to photograph
+ "Klar med hudkollen" sets `skinCheckDay`) → tiles (märken följs / besvär pågår / solbrännor i år) → main button pair
"Nytt märke" (⌘N) + "Nytt besvär" → `UVCard()` → map card per shown person (`HudKartaView`: same zone geometry as
KroppskartaView, front + back; a zone with marks = part colour tint with the NUMBER of marks drawn on it; a zone with a flare
going on = stronger fill; picked = thick outline; legend in words "Har märken (siffran = antal)", "Besvär nu", "Valt ställe";
tap a zone → its marks listed under the map, each opening `HudMarkView`) → card "Märken" (all followed marks: first-photo
thumb, name, place line, markLine) → "Besvär" (ongoing first, then past; photo thumbs) → "Sol" (skin type row "Ändra",
sunburns list + "Ny solbränna", sunscreens list + "Nytt solskydd", old sunscreen line in words) → "Hudläkare" (last visit,
next due day, "Visa för hudläkaren") → "Avslutade märken" (folded) → Disclaimer. Mac wide: map left, picked zone / mark list
right (`MacSplit` pattern of MacLayout.swift). `HudMarkView`: name + place, "Ta nytt foto" (HudPhotoButton with ghost =
HudRules.ghost), photos as a row oldest → newest, side by side of two chosen photos (default first + latest; tap a thumb to
choose left/right), "Jämför med Claude" (`HudPhotos.compare`, cost line + confirmation first) → result card: changes, ABCDE five
rows with `HudFacts.shared.abcdeWord` + ja/nej/kan inte ses, footer `SkinComparePrompt.footer`, mark `Mark.compared`; "Ändra",
"Sluta följa" / "Borttaget av vården". Sheets (HudForms.swift): `SkinMarkForm(existing:personID:zone:)` (name, place on a compact
HudKartaView pick-one, spot words, first day, note), `SkinFlareForm(existing:personID:)` (kind chips, start/end day, map multi-pick,
0–10, Läkemedel multi-pick + used text, helped chips, trigger chips `ChipFlow`, note, photos via HudPhotoButton after save),
`SunburnForm`, `SunscreenForm` (open-jar months stepper, default `HudFacts.shared.monthsAfterOpeningDefault`), `SkinTypeSheet`
(six rows with SSM's lines, source line). `HudDoctorView` + `HudDoctorPDF` from `HudRules.doctorPage` (like TherapistPDF +
SummaryPDF.print). Picture keys (PictureArgs.swift): `-show:hudMark`, `hudMarkForm`, `hudFlare`, `hudSunburn`, `hudSunscreen`,
`hudSkinType`, `hudDoctor`, `hudCompare` (the mark view scrolled to the comparison). One screen test `UITests/HudUITests.swift`:
open Hud → "Nytt märke" exists → open + Avbryt the mark form; find by identifier.
**"foto"** — HudShared.swift bodies: save (downscale to max 2400 px, JPEG 0.85, sha256 via `PapersFolder.sha256`, coordinated
write, start iCloud download on read), image (sample/… → an invented mole drawn with Core Graphics: soft brown oval on a skin-tone
background, a few variants by name; flare = a reddish patch), remove, compare (`ReadingClient.compareSkin(old:new:)` built like
`readReceipt`: two image blocks, `SkinComparePrompt.system/ask/schema` with output_config json_schema, `SkinCompareReply.parse`, log
the cost like a paper read; then `store.put(reply.applied(...), in: \.skinPhotos)`). `GhostCamera` (iPhone, AVFoundation: preview,
last photo on top at 35 % with a slider and "Spöke på/av", shutter, "Använd foto" / "Ta om"; simulator without camera → a
"Ingen kamera" note + "Välj fil"). Mac: `.fileImporter` images, drop on the button area, `ImportFromDevicesCommands` already exists.
`UVClient` (Open-Meteo daily uv_index_max, 7 days, `forecast_days=7`, `timezone=auto`; place from CoreLocation "when in use",
reduced accuracy is fine; Info.plist usage text in project.yml; no place → Norrköping 58.59/16.18 with the words "Norrköping (ingen
plats vald)"; cache the forecast + place name in UserDefaults; never on the main thread; never in a test run) + `UVCard` body
(today's line `UVRules.line`, level advice, "Stark sol" mark when strong, the next strong day, attribution) + `Today.extra`
closure adding a `.strongSun` line ("Stark sol idag · UV 7 · Hög", module "hud") from the cache + `UVNotifier` (08:00 notes for
`UVRules.strongDays`, ids `UVRules.identifierPrefix + day`, text `UVRules.morningText`, re-planned at app start and when the
forecast changes; switch in SettingsReminders "Stark sol på morgonen"). Erase: `Store.erasePerson` also removes
`Hudfoton/<personID>` and counts it on the confirmation page (Erase.Places has no field for it — show it inside folderFiles).

**"texter"** (after the two) — What's new 1.1 (extensive), How it works part "Hud" with Signs ("Jämförd", "Stark sol", the map
looks), SPEC.md, `Docs/what-to-test/1.1.txt` + `1.1.mac.txt`.

# Lane rules for 0.9 — Allergier + nödkort + Medicinskt ID (read after LANE-RULES.md, -05, -06, -07, -081, which still hold in full)

Three helpers build the part at the same time, each in its OWN worktree. **Mac first** (the owner's pick): the Mac page and Mac sheets
are what he looks at; the iPhone must work but gets no extras. Colour: `Modules.module("allergier")` (7B5600 day / F8DE68 night, "senapsbrun").
No teal. Red = overdue only. Amber (`Look.missing`, `MissingChip`) = "something is missing" only.

## What is already on your branch — read it first, use it, never re-invent it, never add a stored field (data format 6 is fixed)
- `Core/Sources/HealthCore/Model.swift`: `Allergy` (list `data.allergies`), `RescuePen` (list `data.pens`), `EmergencyContact`, and the new
  `Person` fields `bloodType`, `bloodTypeSource`, `implants`, `importantToKnow`, `cardConditions`, `language`, `noKnownDrugAllergies`,
  `emergencyContacts`, `allergyPlan`, `allergyPlanPaperIDs`, `cardOpen`, `cardPersonnummer`, `medicalIDDay`, `medicalIDPrint`.
- `Core/Sources/HealthCore/Allergier.swift`: `AllergyCategory.all` (key, word, symbol), `AllergyType.all` (word, plural, about, cardByDefault),
  `AllergyCertainty` (`word`, `short`), `PenStatus`, `EmergencyCard` (+ `notFilled` "Ej ifyllt", `noDrugAllergies`, `planLine`, `footer`),
  `CardAllergy`, `CardMedicine`, `MedicalIDField`, `AllergiFacts.shared` (`medicalIDSteps`, `medicalIDLocked`, `sources` — the file is filled in
  by the lead later; with an empty list show nothing, never stop), and `AllergiRules`: `active`, `ended`, `byType`, `onCard`, `title`,
  `certaintyLine`, `reactionText`, `cardDefault(type:)`, `canSave`, `pens`, `lastGoodDay`, `status`, `expiryText`, `penLine`, `expiryIsValid`,
  `card(_:person:today:)`, `cardText`, `allergiesText`, `contactLine`, `thinnerHeading`, `print`, `medicalIDState`, `medicalIDLine`,
  `markedInLine`, `medicalIDFields`, `figure`, `notFilledCount`, `sources`.
- `Sample+Allergier.swift`: invented entries for Erik (`al_geting` anaphylaxis, `al_pen`, `al_bjork`, `al_jord`, `al_laktos`, ended `al_kodein`),
  Maria (`al_katt`, "Inga kända läkemedelsallergier"), pen `pen_e1`, Erik's card fields, plan and two emergency contacts.
- New mark `Mark.onCard` ("På nödkortet", `cross.case`). Use `MarkLabel(mark:)` — a mark never stands without its word.
- Stubs with FIXED signatures (call the other lanes' types exactly so): `AllergierScreen()`, `AllergiForm(existing:personID:)`,
  `AllergiPenForm(existing:personID:)`, `AllergiPlanSheet(personID:)`, `AllergiCardEditForm(personID:)`, `NodkortView(personID:locked:)`,
  `MedicalIDGuide(personID:)`.

## The app records; it never advises, infers or judges (a panel of an allergist, an ambulance nurse and a medical secretary, 1 Dec 2026)
- "Överkänslighet" is the word for all entries; "allergi" is one type. Types are kept visibly apart.
- Never infer a cross-reaction, never widen a substance to a group, never compare an entry with the medicines list, never grade a reaction.
  "Anafylaxi" is a switch the person sets when CARE has used the word. No "du bör", no risk words, no red or amber for an allergy itself.
- An empty answer reads "Ej ifyllt" — never "Inga", never blank. "Inga kända läkemedelsallergier" exists only as the person's own explicit choice.
- The emergency card shows card fields only: never a note, never a paper, never the plan's text, never how many pens, never an address.
- Words fixed: "Bekräftad av vården" / "Misstänkt, egen uppgift"; "Gäller inte längre"; "Adrenalinpenna"; "Läkarens plan"; "Nödkort"; "Medicinskt ID".
  A line leaving a list is "Ta bort"; an entry that no longer applies is NOT removed — it gets "Gäller inte längre" and stays as history.

## Lanes
**"sida" — the page.** Replace `App/Sources/AllergierScreen.swift` whole; new files start with `AllergierPage…`. Follow `SinneScreen` /
`KroppsvardScreen` for the person choice ("Vi två" = one block per person, headings "… · Erik"), cards (`VaccinCard`), tiles (`VaccinTile`),
`SmallButton(word:module:symbol:)`, `MacColumns` (side column from 880 pt), sheets, context menus, paper counts. Screen id `allergier-screen`
on a Text or Button. Top to bottom:
1. Three tiles: "överkänsligheter" (`active` count; `allergier-tile-count`), "på nödkortet" (`onCard` count; `allergier-tile-card`),
   "ej ifyllt på nödkortet" (`notFilledCount(card)`; amber only when > 0; `allergier-tile-missing`). With "Vi två" the sums.
2. Two EQUAL buttons side by side (same width and height), each SF Symbol + word: full-colour "Lägg till överkänslighet" (⌘N, `allergier-add`)
   → `AllergiForm(personID:)`; outlined "Visa nödkortet" (`allergier-card`, symbol `cross.case`) → `NodkortView(personID:)` (with "Vi två"
   a menu of the people).
3. Card "Nödkort · <first name>" (`allergier-cardbox-<person id>`): the card's first lines as plain text — "Överkänslighet:" + `allergiesText`,
   then each further line of `cardText(card)` (max 6 lines, then "…"); grey line "Öppnas utan att låsa upp appen" or "Öppnas bara när appen
   är upplåst" (`cardOpen`); the Medical ID line: `medicalIDLine(medicalIDState)` — for `.changed` and `.never` (when the card is not blank)
   with `MarkLabel(mark: .due)` before it, for `.inLine` with `.done`; small buttons "Ändra nödkortet" (`allergier-card-edit`, pencil)
   → `AllergiCardEditForm`, "Medicinskt ID" (`allergier-medicalid`, `heart.text.square`) → `MedicalIDGuide`, "Visa" → `NodkortView`.
4. One card per type from `byType` — heading `type.plural` + " · N", the type's `about` in grey beside or under the heading. Columns from
   560 pt (stacked on iPhone): Ämne (`title(a)` bold; under it the category's symbol + word in grey; first name with "Vi två") · Reaktion
   (`reactionText`, "—" when empty; "Anafylaxi" in bold, NOT red) · Visshet (`certaintyLine`) · Nödkort (`MarkLabel(.onCard)` or "—").
   Paper count where papers exist. Row → `AllergiForm(existing:)`; ids `allergier-row-<id>`. Context menu "Ändra".
5. Card "Adrenalinpenna · N" (shown always; empty text "Ingen adrenalinpenna inskriven."): per pen `penLine` bold-name + `expiryText` right
   beside it (figure next to its name, never far right); status `.expired` → `Mark.overdue` red with the words "gick ut …" ; `.soon` →
   `MarkLabel(.due)`; `.unknown` → `MissingChip(word: "datum saknas")`. Row → `AllergiPenForm(existing:)` (`allergier-pen-<id>`).
   Small buttons "Lägg till penna" (`allergier-add-pen`), "Läkarens plan" (`allergier-plan`) → `AllergiPlanSheet`. When a plan exists:
   sub-heading "Läkarens plan, avskriven från pappret" and `RichNoteView(text: person.allergyPlan, module:, context: "Allergier · Läkarens plan",
   onChange: save back to the person)` + the plan's papers.
6. Card "Tidigare, gäller inte längre · N" (`ended`, only when not empty): Ämne · typ · "sedan <endedDay>" · `endedWhy`. Row opens the form.
7. Card "Källor och hjälp": `AllergiRules.sources` as links (name, what, checked date in grey), then the grey lines
   "Vården har sin egen uppmärksamhetssignal i journalen. Det här är din egen anteckning." and "Appen jämför aldrig en överkänslighet med dina läkemedel. Fråga vården eller apoteket."
8. The standing disclaimer line the other parts end with.
Mac wide: main column = the type cards + ended; side column = Nödkort card(s), Adrenalinpenna, Källor. Empty page (no entry, no pen):
tiles, buttons, the Nödkort card, and "Lägg till din första överkänslighet" + "Allergi, intolerans och biverkning hålls isär. Det viktigaste hamnar på nödkortet." (`allergier-empty`).

**"form" — the four sheets, picture arguments, the screen test.** Replace `App/Sources/AllergiForms.swift` whole (keep the four signatures);
new files start with `AllergiForm…`. Also yours: `App/Sources/PictureArgs.swift` (+ `Docs/PICTURE-ARGS.md`), `UITests/AllergierUITests.swift`.
Forms the Apple way (`Form`, `.formStyle(.grouped)`, pickers over typing, calendar for a full day as `TandvardWorkForm` does, `TypingRow` /
`.macBoxed()` for text on the Mac, `RichNoteRow` for notes, Avbryt + Spara, Escape = Avbryt, ⌘Return = Spara, Enter never saves, `.macSheetFrame`).
- `AllergiForm` — "Ny överkänslighet" / "Ändra överkänslighet". Person (new only, when two exist); "Ämne" (required; `allergi-form-substance`);
  "Grupp" (picker over `AllergyCategory.all`, symbol + word; `allergi-form-category`); "Typ" (picker over `AllergyType.all`, the chosen type's
  `about` as a grey line under it; `allergi-form-type`); "Substansgrupp enligt vården" (only for lakemedel / kontrast / anestesi; grey line
  "Skriv bara det vården har skrivit. Appen lägger aldrig till en grupp själv."); "Reaktion" (text); switch "Vården har kallat det anafylaxi"
  (`allergi-form-anaphylaxis`); "Visshet" (two segments from `AllergyCertainty.keys`; `allergi-form-certainty`); only when bekraftad:
  "Bekräftad av" (text) + "När" (text, "ÅÅÅÅ" or "ÅÅÅÅ-MM-DD"); "Först märkt" and "Senaste reaktion" (text, year / month / day; invalid
  text keeps Spara off with a grey reason under the field); switch "På nödkortet" (`allergi-form-oncard`) — for a NEW entry it follows
  `cardDefault(type:)` until the person touches it, with the grey line "Nödkortet kan läsas utan att låsa upp appen."; section "Gäller inte längre":
  switch → day (calendar, default today) + "Varför" (text); turning it on turns "På nödkortet" off; "Anteckning" (`RichNoteRow`); papers attached
  the way a visit or an exercise attaches a paper; red "Ta bort" for an existing one (`store.remove(id, in: \.allergies, undoWord: "Överkänsligheten")`).
  Ids `allergi-form-cancel`, `allergi-form-save`, `allergi-form-remove`.
- `AllergiPenForm` — "Ny adrenalinpenna" / "Ändra adrenalinpenna": Person; "Namn och styrka, som det står på pennan" (required); "Går ut"
  = two pickers, month (januari … december) and year (this year − 1 … + 4), plus "Inte sagt" → stored "ÅÅÅÅ-MM" or ""; "Antal" (Stepper 1–6);
  "Förvaras" (text); "Anteckning"; red "Ta bort" (`undoWord: "Pennan"`). Ids `allergi-pen-*`. No advice about renewing.
- `AllergiPlanSheet(personID:)` — "Läkarens plan": `RichNoteRow` → `person.allergyPlan`, the plan's papers (attach / remove →
  `allergyPlanPaperIDs`), grey lines "Skriv av planen från pappret, eller lägg till pappret." and "Appen skriver aldrig en plan själv. Planens text står inte på nödkortet."
- `AllergiCardEditForm(personID:)` — "Nödkortet för <first name>": switch "Inga kända läkemedelsallergier" (off and disabled, with the grey reason
  "Du har en överkänslighet mot läkemedel i listan.", when an active entry has category lakemedel); "Tillstånd och diagnoser"; "Implantat"
  (prompt "Pacemaker, insulinpump …"); "Viktigt att veta"; "Språk"; "Blodgrupp, som du själv uppger" + "Enligt" (prompt "blodgivarkort") with the
  grey line "Vården testar alltid blodgruppen själv."; section "Nödkontakter": rows name · relation · phone, "Lägg till kontakt" (SF Symbol + word),
  "Ta bort" per row, drag to arrange (no arrows); section "Utan upplåsning": switch "Nödkortet får öppnas utan att låsa upp appen" (`cardOpen`,
  id `card-edit-open`) and switch "Visa personnummer på nödkortet" (`cardPersonnummer`); grey lines "Överkänsligheter kommer från listan här i Allergier."
  and "Läkemedel kommer från delen Läkemedel." Save → `store.put(person, in: \.people)`. Ids `card-edit-*`.
- Picture arguments: sheet keys `allergiForm` (new, Erik), `allergiFormEdit` (`al_geting`), `allergiPen` (`pen_e1`), `allergiPlan` (Erik),
  `allergiCardEdit` (Erik), `nodkort` (`NodkortView(personID: erik)`), `nodkortLocked` (`NodkortView(personID: erik, locked: true)`),
  `medicalID` (`MedicalIDGuide(personID: erik)`); documented in `Docs/PICTURE-ARGS.md` with `-open:allergier`.
- `UITests/AllergierUITests.swift`: ONE test, launch `["-uiTesting", "-sample", "-open", "allergier"]`: finds `allergier-screen`, `allergier-add`,
  `allergier-card`, taps `allergier-add`, finds `allergi-form-substance` and `allergi-form-save`, taps `allergi-form-cancel`. Write it; do NOT run it.

**"kort" — the emergency card (look 2 "Kort", the owner's pick), the lock page, print, the Medical ID guide.** Replace `App/Sources/NodkortView.swift`
whole (keep both signatures); new files start with `Nodkort…` / `MedicalID…`; you also edit `LockView` in `App/Sources/HealthApp.swift` (a few lines).
- The look: open `Docs/research/nodkort-options.html` in a browser or read its markup — option 2 is the pick: a full-colour header band in the part
  colour (night: the night colour with dark text) holding "NÖDKORT", the name large, and the born line (+ personnummer only when the card has it,
  + "Språk: …"); directly under it "Överkänslighet" with the entries as the LARGEST text on the page (substance large and bold, then type ·
  reaction · certainty in normal size beside/under it; an anaphylaxis entry starts with the word "ANAFYLAXI" in bold — not red); or the one line
  "Inga kända läkemedelsallergier", or "Ej ifyllt". Then small cards in two columns (one column on iPhone / under 560 pt), in THIS order
  (the order an ambulance crew reads): Adrenalinpenna ("Ja · " + each line of `card.pens`, and `EmergencyCard.planLine` when `hasPlan`) ·
  Tillstånd och diagnoser · `AllergiRules.thinnerHeading` (only when not empty) · Läkemedel · Implantat · Viktigt att veta (only when not empty) ·
  Nödkontakter (name bold, relation grey, phone as a `tel:` link in the part colour) · Blodgrupp (small, last, only when not empty).
  Every card: SF Symbol + heading in the part colour, the value right under/beside its name. Empty ones say "Ej ifyllt" in grey.
  Foot: `EmergencyCard.footer` in grey, then the buttons, all EQUAL width and height, SF Symbol + word: "Skriv ut", "Medicinskt ID …",
  and full-colour "Klar" (Escape closes too). `.macSheetFrame(minWidth: 620, minHeight: 640)`; content scrolls, the foot is pinned.
  Build it ONLY from `AllergiRules.card(store.data, person:)` — it is the dead-end contract.
- `locked: true` (opened from the lock page): the same card but ONLY "Klar" at the foot — no print, no guide, no link into the app.
- Lock page: under the unlock button of `LockView`, one outlined button per person whose `cardOpen` is true and whose card is not blank:
  "Nödkort · <first name>" (`cross.case`; id `lock-card-<person id>`) → `.sheet { NodkortView(personID:, locked: true) }`, and one grey line
  "Nödkortet kan läsas utan att låsa upp." Check how `RootGate`/`LockState` work: nothing else of the app may enter the view tree while locked, and
  the data must already be readable there (if the store has not read the file yet, show no button — never wait, never block). A UI-test run is never locked.
- "Skriv ut": one A4 page through the app's existing `SummaryPDF.print` way (see `TherapistPDF`): the same content and order as the card, large
  allergy text, the footer, "Utskriven ÅÅÅÅ-MM-DD". Debug argument `-nodkortPDF:<file>` writes the PDF to a file the way `-therapistPDF:` does.
- `MedicalIDGuide(personID:)` — "Medicinskt ID på iPhone": line "Appen kan inte skriva i Apples Medicinskt ID. Gör så här på din iPhone:";
  the numbered steps from `AllergiFacts.shared.medicalIDSteps`; then per `AllergiRules.medicalIDFields(card)`: Apple's field name bold, the text under
  it (selectable), a small button "Kopiera" (SF `doc.on.doc` + word; copies to the pasteboard; then reads "Kopierat" for two seconds) when `copyable`,
  else the grey line "Väljs i Hälsa-appen, går inte att klistra in."; a tick button per field "Inskrivet" (kept only while the sheet is open);
  `medicalIDLocked` lines under "Så ser andra det"; the state line `medicalIDLine(medicalIDState)`; foot: "Avbryt" and full-colour
  "Klart, jag har fört över" (`medicalid-done`) → `store.put(AllergiRules.markedInLine(person, data: store.data), in: \.people)`.
  On the Mac add the grey line "Medicinskt ID finns bara på iPhone. Öppna den här sidan där, eller kopiera härifrån." Empty card → "Nödkortet är inte ifyllt än." and no fields.

## Do not
Start a simulator, run UI tests, open the app on screen, touch `Model.swift`, `Allergier.swift`, `Today.swift`, `Modules.swift`, `MainView.swift`,
Guide texts / What's new / SPEC / versions / `project.yml`, another lane's files, the main folder, the owner's installed app or his data.
Need a change there? Say it in your report.

## Build and test in your own worktree (all three must pass before you commit)
- `swift test --package-path Core`
- `rm -rf build build-ios; xcodegen generate && xcodebuild -project AMSHealthMgt.xcodeproj -scheme AMSHealthMgt -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error|BUILD"`
- the same with `-destination 'generic/platform=iOS Simulator' -derivedDataPath build-ios` (compiles only).
Commit on your branch (`git add -A && git commit`; message ends with `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`). Do not push, do not merge.
Report ONCE in at most 15 lines: what a user sees with the sample data (exact Swedish words and numbers), files, anything shared you touched,
hooks for the lead, what you did not finish.

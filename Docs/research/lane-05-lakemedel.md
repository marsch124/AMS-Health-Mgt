# Lane 05 — Läkemedel (for the texts writer)

Everything below is what a user sees with the sample data (Erik Testsson shown; "Vi två" adds Maria). "Idag" = the day the app is opened. Dated facts: `Core/Sources/HealthCore/Resources/lakemedel-facts.json` (source + checked 2026-11-30 on each). The app informs; it never says a medicine is safe, never checks clashes, never suggests starting or stopping.

## 1. The page "Läkemedel" (`-open:lakemedel`, colour violet = `Modules.module("lakemedel")`)
Band figure: "3 används nu · 2 kvar idag" (Erik) · Vi två: "4 används nu · 3 kvar idag". With nothing left: "3 används nu".

**Tiles** (neutral colour, never amber/red): `3` "används nu" · `2` "kvar att ta idag" (= medicines that still have a moment open or put off today) · `1` "recept går ut snart" (validUntil within 30 days, passed, or 0 uttag kvar). **Main button** (full colour): "Lägg till läkemedel" (⌘N).

**Card "Idag"** (sun.max; shown when a medicine has a moment today, or a medicine is taken when needed). One line per medicine and moment, times first by the clock, then routines in the order written:
- `08:00` · "Exempeltablett 10 mg" · "1 tablett morgon och kväll" · ticked: mark "Klar 08:12" + small "Ångra".
- `20:00` · same · three buttons side by side, same size: "Tagit", "Senare", "Hoppa över".
- `Efter frukost` · "D-vitamin 20 µg" · "1 tablett" · the three buttons.
- At the end: `Vid behov` · "Desloratadin 5 mg" · "1 tablett vid behov" · ONE button "Tagit nu". Each press = one intake "vb-HHmm"; the line then says "Idag: 07:15 · 13:40" with a small "Ångra" (removes the latest).
- "Tagit" → mark "Klar 08:12" (time of the press). "Senare" → mark "Senare" + buttons "Tagit" and "Hoppa över" + "Ångra". "Hoppa över" → small sheet (below); the line then shows "Hoppade över — ont i magen" (just "Hoppade över" with no reason) + "Ångra". "Ångra" takes the tick away (line shows the buttons again).
- With "Vi två": the person's first name stands as a grey caption on the line.

**Card "Används nu · 3"** (sorted by sort, then name; no sort last). Columns (≥560 pt wide; stacked on iPhone): name + strength (violet, opens the detail page) with the reason as grey caption · "Dos: 1 tablett morgon och kväll" + "08:00 · 20:00" (or "Vid behov", or "Efter frukost") · the sort word + for a prescription "Uttag kvar: 2 · Giltig till <today+20>".
Sample: Exempeltablett 10 mg (mot högt blodtryck) · Receptbelagt läkemedel · Uttag kvar: 2 · Giltig till …; Desloratadin 5 mg (mot pollenallergi) · Receptfritt läkemedel · Vid behov; D-vitamin 20 µg · Kosttillskott · Efter frukost.

**Card "Recept"**: grey line "Appen kan inte hämta recept från 1177 — det kräver BankID. Skriv av uttag kvar och giltig till härifrån:" + link "Se dina läkemedel och recept på 1177" + small grey "Källa: 1177: Se dina läkemedel och recept · kontrollerad 2026-11-30"; a line "Ett recept gäller oftast ett år, men det kan gälla kortare tid. Titta på receptet." with its source line; per shown person "Jämförd med 1177 eller apoteket: <day>" (Erik: 40 days ago; "aldrig" when empty; with Vi två the line starts "Erik: ") + small button "Jämfört idag" (sets `Person.medicineListCheckedDay`).

**Card "Används inte nu · 1"** (15 lines, then "Visa alla N"): `2025-08-04 – 2025-08-18` · "Exempelsalva" · "Besvären gick över" (opens the detail page).

**Card "Källor och hjälp"**, every line with "Källa: … · kontrollerad 2026-11-30":
- link "Sök på FASS" — "FASS visar läkemedel med namn och förpackningar. Söker du på läkemedlets namn kan du jämföra med förpackningen."
- link "Janusmed interaktioner" — "Gjord för hälso- och sjukvårdspersonal. Du läser på eget ansvar — det är inte medicinsk rådgivning." + bold "Appen kontrollerar inga krockar mellan läkemedel. Fråga läkare eller apotek."
- "Giftinformationscentralen" — "Akut: ring 112 och begär Giftinformationscentralen." + "Mindre akut, dygnet runt:" + link "Ring 010-456 67 00".
- "1177 på telefon" — "Du kan ringa 1177 dygnet runt." + link "Ring 1177".
- "Läkemedelslista till läkarbesöket" — "1177 råder dig att alltid ta med din läkemedelslista till läkarbesöket."
Under it the app's standing line (Disclaimer). Empty page (no medicine at all): "Lägg till ditt första läkemedel" + "Läkemedel, receptfria medel, växtbaserade produkter och kosttillskott — allt i en lista." (the Källor card still shows).

## 2. Detail page (pushed, `LakemedelRoute`; `-show:medDetail`)
Title = name. Header: "Exempeltablett 10 mg" (violet), the provenance mark with its word ("Skrivet av mig"), "Används nu", paperclip "Original" when papers exist. Card "Uppgifter": a labelled line ONLY when filled — Gäller (only with Vi två), Sort, Handelsnamn, Substans, Form, Förpackning, Dos, Anvisning, När, Påminnelse ("Vid klockslaget"), Varför, Område, Effekt, Skrev ut eller rekommenderade, Startdag, Slutdag, Slutade för att (only when not in use), Uttag kvar, Giltig till, ATC-kod, Varunummer, Hör till ärende (names), Anteckning. An old Notion-style record therefore shows just name, substance, dose, dates. Card "Senaste intag" (14 dagar): day · moment ("08:00", "Vid behov 07:15") · mark+word ("Klar 08:05", "Hoppade över") · why in grey. Buttons: "Ändra" (full colour), "Sluta använda" / "Börja använda igen" (outlined), link "Sök på FASS" (`https://fass.se/search?query=<name, percent-encoded>`) with the fact's text and source line under it.
**Sheet "Sluta använda"** (`-show:medStop`): "Slutdag: 2026-11-30" (+ "Idag"), "Varför? (valfritt)", Avbryt/Spara → inUse false, endDay, stopReason. "Börja använda igen": inUse true, endDay cleared (stopReason kept, shown only while not in use).
**Sheet "Varför?"** (`-show:medSkip`): header "Exempeltablett 10 mg · 20:00", field "Varför? (valfritt)", footnote "Det du skriver står bredvid raden och i listan över intag.", Avbryt/Spara.

## 3. Form (`-show:medForm` new, `-show:medEdit` change)
Title "Nytt läkemedel" / "Ändra läkemedel"; Avbryt/Spara (Esc = Avbryt; Spara needs a name and valid days). Fields: Person (only when new and two people), Namn, Sort ("Receptbelagt läkemedel", "Receptfritt läkemedel", "Växtbaserat läkemedel", "Naturläkemedel", "Kosttillskott", "Annat", "Inte angivet"), Styrka, Substans, Form, "Dos, som det står", Varför, "Vem skrev ut eller rekommenderade". Section "När": switch "Vid behov"; else the moments (each with "Ta bort"), buttons "Klockslag" (time picker + "Lägg till" → "08:00") and "Rutin" (text, "Till exempel Efter frukost"); switch "Påminn vid klockslaget" (only when a clock time exists) with footnote "Låsskärmen visar bara ”Dags för din påminnelse” — aldrig namnet.". Section "Period": Startdag, Slutdag (day fields with "Idag"). Section "Recept": Uttag kvar, "Giltig till: 2027-03-14" (exact day). Section: ATC-kod, Varunummer, footnote "Skriv bara av det som står på förpackningen eller receptet.". "Hör till ärende: välj" (multi-pick of this person's cases; only when the person has cases). Anteckning. "Ta bort läkemedlet" (red text, with undo toast "Läkemedlet borttaget"). New medicine starts with Startdag = today, in use.

## 4. Reminders
`LakemedelNotifier` (`App/Sources/LakemedelNotifier.swift`): per medicine in use with "Påminn vid klockslaget" and clock moments, one daily repeating notification per time, id `med-<id>-<HHmm>`, title "Dags för din påminnelse", no body, never the name. Not in a test run; removes/re-adds off the main thread; only when permission is granted; gated by the same per-device switch as the evening summary ("Visa på den här enheten"). Permission: asked (system dialog) the first time "Påminn vid klockslaget" is switched on and the status is undetermined.

## 5. Today strip (module "lakemedel")
- `.medicine` (one line per person): "2 läkemedel kvar att ta idag".
- `.prescription`: "Recept på Exempeltablett giltigt till <day>" from 30 days before; after the day: "Recept på X gick ut <day>"; "Inga uttag kvar på X".
- `.listCheck`: "Jämför läkemedelslistan inför besöket" — a planned/booked visit (läkarbesök, hälsokontroll, webbmöte, tandläkare) today…today+2, medicines in use, list not compared for over 30 days or never. (The sample has no such visit by itself.)
The evening summary ("Du har N saker i morgon") ignores `.medicine` AND `.prescription` items (`Reminders.plan` in Export.swift filters them) so it does not fire every day.

## 6. Profil, Visa på mottagningen, the printed summary
Section "Läkemedel just nu" now lists the medicines IN USE: line text "Exempeltablett 10 mg"; detail "Dos: 1 tablett morgon och kväll · När: 08:00, 20:00 · Varför: mot högt blodtryck · Start: 2024-02-01 · Skrivet av: Läkare A. Exempel, Vårdcentralen Exempelgården · skrivet av mig". The person's typed line follows as its own line with detail "Egen rad från förr · Uppgift från … ". Profil: the same list in "Frågas vid varje besök", the typed text under it as "Egen rad från förr: …"; the edit field stays ("Egen rad från förr (läkemedel)" in the edit sheet); footnote now "Överkänslighet skrivs för hand tills delen Allergier finns. Läkemedel kommer från delen Läkemedel; din gamla rad står kvar under."

## 7. New marks (Modules.swift)
| Mark | Symbol | Word | Meaning |
|---|---|---|---|
| `.later` | clock | Senare | Du sköt upp tillfället och har inte tagit läkemedlet än. |
| `.skipped` | minus.circle | Hoppade över | Du hoppade över tillfället. Varför kan stå bredvid. |
`.done` ("Klar") is the tick for "Tagit" (button word "Tagit", mark word "Klar 08:12"). Colours: the part's violet only; no amber, no red anywhere on these pages. "Signs in this app" gets the two new marks automatically (Guide.signs reads `Mark.allCases`).

## 8. Identifiers
Page `lakemedel-screen`; tiles `lakemedel-tile-inuse|left|rx`; `lakemedel-add`; `lakemedel-empty`; cards `lakemedel-today|inuse|recept|stopped|sources`; per line (key = `<medicineID>-<slot>`): `lakemedel-due-<key>`, `lakemedel-taken-<key>`, `lakemedel-later-<key>`, `lakemedel-skip-<key>`, `lakemedel-undo-<key>`; as needed `lakemedel-now-<medicineID>`, `lakemedel-due-<medicineID>-vb`, `lakemedel-undo-<medicineID>-vb`; rows `lakemedel-row-<medicineID>`, `lakemedel-stopped-<medicineID>`; recept `lakemedel-1177-link`, `lakemedel-checked-<personID>`, `lakemedel-checked-text-<personID>`; sources `lakemedel-fact-<key>`; marks come from `MarkLabel` (`mark-done`, `mark-later`, `mark-skipped`). Detail `lakemedel-detail`, `lakemedel-detail-name`, `lakemedel-intakes`, `lakemedel-edit`, `lakemedel-stop`, `lakemedel-resume`, `lakemedel-fass`. Sheets `lakemedel-skip-sheet|-why|-cancel|-save`, `lakemedel-stop-sheet|-day|-why|-cancel|-save`, form `lakemedel-form`, `lakemedel-form-name|kind|strength|person|asneeded|add-time|add-routine|time-add|routine|remind|start|end|withdrawals|valid|cases|cancel|save|remove`.

## 9. Picture keys (also in Docs/PICTURE-ARGS.md)
`-open:lakemedel` (page; add `-person:both` for Vi två, `-scroll:bottom`), `-show:medDetail` (screen), `-show:medForm`, `-show:medEdit`, `-show:medSkip`, `-show:medStop` (sheets).

## 10. Facts used / NOT VERIFIED
Used (all checked 2026-11-30, from `facts-lakemedel.md`): 1177 "Se dina läkemedel och recept" page; 1177 "När du får ett recept" (validity paraphrased); 1177 "Tips om läkemedel inför läkarbesök"; Janusmed användarvillkor (staff tool, own responsibility); 1177 "Förgiftning" (112; 010-456 67 00 as printed); 1177 "När du ringer 1177"; FASS (the page https://fass.se/ on the card). NOT VERIFIED and therefore only as a link, not as a promise: FASS' search result list (JS-rendered) — the detail page's "Sök på FASS" uses the search address pattern fass.se lists; lookup by varunummer is NOT used. Naturläkemedel/kosttillskott in Janusmed: not claimed.

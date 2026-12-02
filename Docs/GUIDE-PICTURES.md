# Pictures for "Så fungerar det"

One picture of the REAL screen per part, in day and night, with INVENTED values only (the sample people Erik and Maria Testsson, launch arguments `-uiTesting -sample`; `-look light` / `-look dark` forces day or night; `-open <part>` opens a part). No real data, ever.

## Asset names
Add two image sets to `App/Resources/Assets.xcassets` per part: `guide-<part>-light` and `guide-<part>-dark` (not one set with a dark variant: the app picks the name from the current look). Until an asset exists the guide shows a quiet frame with "Bilden kommer".

Size: a normal iPhone screenshot (logical 393 x 852 pt, taken at 3x) is fine; the guide shows it at most 340 pt wide, and bigger in the viewer.

## What each picture must show
| Name (without -light / -dark) | Screen | Must show |
|---|---|---|
| guide-forsta | First screen, person switch = Erik | The switch (Erik, Maria, Vi två), the Idag strip with two items, the bands with their figures (Vaccin "9 doser", Livslängd, Dokument, Tidslinje, Kontakter), pale bands marked "kommer", Profil and Visa på mottagningen, the Importera button |
| guide-personer | First screen with "Vi två" chosen | The switch with "Vi två" selected and names beside the rows of the Idag strip |
| guide-importera | Importera (the tray) with three files | "Vems papper?", "Välj filer", "Skanna med kameran", "Klistra in", and rows in states Läses, Väntar and Klar |
| guide-bekrafta | "Bekräfta värden" for one lab paper | "Vems är det här?", values each beside a cut-out of the original, one "Ej bekräftad" line with its reason, the "Bekräfta alla" button |
| guide-dokument | Dokument | "Att göra klart" with one waiting paper, "Läs väntande", "Löst"/"Stryk", the list with marks and the paperclip "Original" |
| guide-arenden | Hälsoärenden, person Erik (`-open:arenden`) | In this order, circles 1–6: the three tiles ("1 pågående", "2 frågor till nästa besök", "2 nästa steg"); the button "Nytt ärende"; "Att göra nu" with "Inför besöket", "Vad sa läkaren?" and a step with the ring "Klart"; "Pågående · 1" with "Värk i höger knä"; "Avslutade · 1" with "Stel ländrygg"; "Egenvård utan ärende · 1" (scroll or a tall frame so all three cards show) |
| guide-lakemedel | Läkemedel, person Erik (`-open:lakemedel`) | In this order, circles 1–6: the three tiles ("3 används nu", "2 kvar att ta idag", "1 recept går ut snart"); the button "Lägg till läkemedel"; "Idag" with a ticked line (Klar), the buttons "Tagit", "Senare", "Hoppa över" and "Tagit nu"; "Används nu · 3"; "Recept" with "Jämfört idag"; the start of "Används inte nu" and "Källor och hjälp" (tall frame) |
| guide-vaccin | Vaccin, launched with `-vaccinTodo`, person Erik | The three tiles, "Lägg till dos", "Kommande", "Att göra klart" with "Fyll i flera" and amber chips, the start of "Vaccinationskort" |
| guide-blod | Blodvärden (Senaste provet) | The sentence, the switch Senaste provet / Alla värden, groups, one row outside the lab's range with the diamond and "över referens", "Lägg till värde" |
| guide-kondition | Kondition och kropp | The five cards each with its sentence and small dot chart, "Lägg till mätning" |
| guide-livslangd | Livslängd, person Erik | The three tiles, "Fyll i kvartalsformuläret", the "Översikt" card with its four rows (Biologisk ålder without a number), "Kvartalsformulär", the start of "Kallelser" |
| guide-tidslinje | Tidslinje | "Kommande", a year heading with count and cost, the kind chips, rows with a planned mark and a paperclip count |
| guide-visa | Profil, person Erik | The three tiles, "Ändra profil", the card with the name (Född, Personnummer, Listad på), "Frågas vid varje besök", "Visa på mottagningen" |
| guide-tandvard | Tandvård, person Erik, launched with `-open:tandvard -tooth:36` | Circles 1–6 in order: 1 the three tiles, 2 the two equal buttons "Lägg till åtgärd" and "Lägg till besök", 3 the chart with the three looks and its legend, 4 the block under it for tooth 36 with "Lägg till åtgärd på tand 36" and "Ändra tanden", 5 the "Besök" card (each row with "Lägg till åtgärd") with "Besöken är samma som i Tidslinje.", 6 the card "Tandvårdsstöd — ungefär" |
| guide-kroppsvard | Kroppsvård, person Erik, launched with `-open:kroppsvard -zone:landrygg` | Circles 1–6 in order: 1 the three tiles (and the "Dagen efter" card above them when one waits), 2 the two equal buttons "Lägg till behandling" and "Skriv in smärta", 3 the card "Kroppskarta" with front and back, the four looks and "Valt ställe" in its legend, 4 the block under the map for Ländrygg with the chart and the twin buttons "Skriv in smärta här" and "Lägg till behandling här", 5 "Hemövningar" with one ticked row ("Gjord idag"), one with "Bocka av", "4 av 7 dagar senaste veckan" and "Påminnelse", 6 "Behandlingar" with "Behandlingarna är samma som i Tidslinje." (tall frame) |
| guide-allergier | Allergier, person Erik, launched with `-open:allergier -person:erik -size:1312x820`; content column only, stitched from `-scroll:0` and `-scroll:1000` (page end), 927 x 1384 pt | Circles 1–9 in order: 1 the three tiles, 2 the two equal buttons, 3 the card "Nödkort · Erik", 4 the first type card (Allergier · 3), 5 "Adrenalinpenna", 6 "Läkarens plan", 7 "Tidigare, gäller inte längre", 8 "Pollen i Norrköping", 9 "Källor och hjälp" |
| guide-nodkort | The emergency card sheet (`-open:allergier -person:erik -show:nodkort`), cropped to the sheet, 621 x 675 pt | Circles 1–7 in order: 1 the coloured head, 2 "Överkänslighet", 3 the small cards (on Adrenalinpenna), 4 on the Implantat card (Erik's card has no "Ej ifyllt"), 5 "Nödkontakter", 6 the buttons at the foot, 7 beside "Klar" (the lock-page variant is not pictured) |
| guide-hud | Hud, person Erik, `-open:hud -person:erik -size:1312x820`; content column only, stitched from `-scroll:0` and `-scroll:650`, 931 x 1261 pt | Circles 1–4 in order: 1 the three tiles, 2 the two buttons "Nytt märke" and "Nytt besvär" (UV card under them), 3 the card "Hudkarta", 4 "Märken" |
| guide-kost | Kost, person Erik, `-open:kost -person:erik -size:1312x820`; content column only, stitched from the top and the page end | Circles 1–6 in order: 1 the three tiles, 2 the buttons "Ny måltid" and "Min matplan", 3 the card "Big 12S", 4 "Dagbok" with "Det jag skrivit efter maten", 5 a meal with a photo (and its reading card when shown), 6 the cards from "Kost på ordination" to "För dietisten" |
| guide-somn | Sömn, person Erik, `-open:somn -person:erik -size:1100x820`; content column only, stitched from `-scroll:0/560/1120/1680`, 696 x 1759 pt | Circles 1–6 in order: tiles + buttons, "Senaste natten", "Senaste 7 nätterna", "Sömnproblem", "Snarkning och andning", "Läkemedel för sömn" (the rest below) |
| guide-horsel | Hörsel, person Erik, `-open:horsel -person:erik -size:1312x820`; content column only, stitched from `-scroll:0/600/…`, 922 pt wide | Circles 1–6 in order: tiles + buttons, the audiogram, the figures under it, "Alla hörseltest" with "Hörapparater", "Tinnitus och öronbesvär", "Egen tonkoll" |
| guide-ogon | Ögon, person Erik, same arguments with `-open:ogon` | Circles 1–6 in order: tiles + buttons, "Senaste synprov", "Ändring sedan första provet", "Alla synprov", "Glasögon och linser", "Egen synkoll" |
| guide-kostnader | Kostnader, person Erik, `-open:kostnader -person:erik -size:1312x820`; content column only, 955 x 820 pt | Circles 1–6 in order: 1 the three tiles, 2 the two equal buttons "Nytt apoteksköp" and "Läs kvitto", with the small buttons "Ny kostnad" and "Kvitton för ersättning" under them, 3 the card "Högkostnadsskydd, vård — ungefär" (läkemedel under it), 4 "År för år", 5 "Alla kostnader" with its chips, 6 "Så fungerar skydden" |
| guide-trygg | Settings, scrolled to Lås / iCloud / Säkerhetskopior | The lock row with its footnote, iCloud state, one safety copy with "Återställ", "Gör en kopia nu", "Bevisa att kopian går att läsa" |
| guide-paminnelser | Settings, scrolled to Påminnelser | The toggle "Lugn sammanfattning kvällen före", the time, "Visa på den här enheten", the stepper "Säg till 30 dagar innan en påfyllnadsdos" |

"Tecken i appen" (key `tecken`) and "Vad appen inte gör" (key `inte`) have NO picture; the signs list is drawn by the app.

## Numbered circles: `App/Sources/GuideMarks.json`
Ships as `{}`. Fill it for a busy picture; the key is the part key (without `guide-`):

```json
{
  "forsta": { "size": [393, 852], "marks": [[1, 60, 130], [2, 300, 240], [3, 60, 700]] }
}
```
- `size`: the picture's width and height in points; circle positions are in that frame, origin top-left.
- `marks`: `[number, x, y]`. Number n is the circle that belongs to LINE n of the part in `Core/Sources/HealthCore/Guide.swift` (the first line is 1). A line with no circle gets a dot.
- Put a circle only where it helps; if a part has no entry, its picture simply has no circles.

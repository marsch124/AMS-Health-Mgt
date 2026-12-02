# Picture arguments (test-only)

Active only with `-uiTesting`. Code: `App/Sources/PictureArgs.swift` (plus a few lines in `MainView.swift` and `HealthApp.swift`).
On the Mac use ONLY dashed arguments with the colon form: a bare word after a flag reaches the app as a file to open.

    open -n -g AMSHealthMgt.app --args -ApplePersistenceIgnoreState YES -uiTesting -sample -open:vaccin -show:doseForm -look:dark

| Argument | Meaning |
|---|---|
| `-sample` | invented people (Erik and Maria Testsson) and values; without it: the first-start page |
| `-look:light` / `-look:dark` | day / night |
| `-open:<part>` | vaccin, livslangd, dokument, tidslinje, kontakter, profil, visa, notion (`-notionSample` fills it) |
| `-person:erik|maria|both` | who is shown ("both" = Vi två) |
| `-size:1100x700` | window content size (Mac) |
| `-show:<key>` (sheet) | doseForm, doseEdit, doseBulk ("Fyll i flera doser"; combine with `-vaccinTodo`), card, quarterly, blodAdd, blodEdit, blodResearch, trendAdd, contactForm, profileEdit, visitDetail, visitEdit, visitNew, import, confirm, settings, recovery, exportOpen, notionSheet, erase. Opens over the app; combine with `-open:` to choose what is behind it |
| `-show:<key>` (screen) | blod, blodDetail, hjarta, bio, checklist, trends, trendDetail, trendDetailPulse, guide, whatsnew, changelog, personEditor, personNew, lock, `settings:people|device|papers|backups|log|reading|about`. Shown in the detail column in place of a part |

More test-only arguments (added by the iPhone walk):

| Argument | Meaning |
|---|---|
| `-scroll:bottom` / `-scroll:<points>` | scrolls the page once it has appeared (ScrollView pages: the first screen, Vaccin, Blodvärden, Dokument, Tidslinje, Visa, Kondition, the guide, Nyheter). Does not move a Form/List (Settings, the import tray): swipe those with the simulator |
| `-show:importDemo` | the import tray with three files: Läses, Väntar, Klar (invented papers) |
| `-show:waiting` | the "Väntar på iCloud" page (`-waitingForCloud` alone is overridden by the first file read) |
| `-show:settings:trygg` / `settings:paminnelser` | the Lås + iCloud + Säkerhetskopior sections, and the Påminnelser section, as the guide pictures show them |

A sheet is a second window on the Mac: `screencapture -l` of the largest window (file without `-2`) shows the sheet over the dimmed app.
Pictures are taken from the window of the process (`CGWindowListCopyWindowInfo`), never by bringing it to the front.
| `-vaccinTodo` | blanks the product of the four newest sample doses, so the Vaccin page shows "Att göra klart" with amber chips |

## Läkemedel (0.5)

| Argument | Meaning |
|---|---|
| `-open:lakemedel` | the Läkemedel page (tiles, Idag, Används nu, Recept, Används inte nu, Källor och hjälp) |
| `-show:medDetail` | (screen) the detail page of the sample prescription medicine "Exempeltablett 10 mg" |
| `-show:medForm` | (sheet) "Nytt läkemedel" |
| `-show:medEdit` | (sheet) "Ändra läkemedel" for the sample prescription medicine (two moments, reminder on, uttag kvar, giltig till) |
| `-show:medSkip` | (sheet) "Varför?" for skipping the 20:00 moment |
| `-show:medStop` | (sheet) "Sluta använda" |

## Hälsoärenden (0.5, arenden lane)

Open the page with `-open:arenden`. The sample (Erik) has the case "Värk i höger knä" (`cond_knae`) and a visit booked in two days.

| Key | What it shows |
|---|---|
| `-show:arendeCase` (screen) | the case folder of "Värk i höger knä" (`-scroll:bottom` / `-scroll:<points>` for the lower cards) |
| `-show:arendePrep` (screen) | "Inför besöket" for the booked visit |
| `-show:arendeForm` (sheet) | change the case (Ändra ärendet) |
| `-show:arendeStep` (sheet) | new next step, with the PARAGON switch |
| `-show:arendeQuestion` (sheet) | new question for the next visit |
| `-show:arendeAnswer` (sheet) | "Vad svarade läkaren?" for the first open question |
| `-show:arendeDiary` (sheet) | "Skriv i dagboken" with the 0-10 picker |
| `-show:arendeAfter` (sheet) | "Efter besöket" for yesterday's visit |
| `-show:arendeLink` (sheet) | "Koppla ett besök" |
| `-show:arendeVisitNew` (sheet) | the visit form opened from the case ("Hör till ärende" ticked) |

## Tandvård (0.6, tandform lane)

Open the page with `-open:tandvard`; `-tooth:36` starts with tooth 36 picked on the chart (Erik, sample).

| Key | What it shows |
|---|---|
| `-show:tandWork` (sheet) | "Ny åtgärd" |
| `-show:tandWorkEdit` (sheet) | "Ändra åtgärd" for Erik's crown on tooth 36 (`dw_crown36`) |
| `-show:tandTooth` (sheet) | "Tand 36" (Erik) |
| `-show:tandSupport` (sheet) | "Mitt tandvårdsstöd" (Erik) |

## Kroppsvård (0.7, kroppform lane)

Open the page with `-open:kroppsvard`; `-zone:landrygg` starts with the zone Ländrygg picked on the body map (Erik, sample).

| Key | What it shows |
|---|---|
| `-show:kroppTreatment` (sheet) | "Ny behandling" |
| `-show:kroppTreatmentEdit` (sheet) | "Ändra behandling" for Erik's chiropractor visit (`v_kropp4`) |
| `-show:kroppPain` (sheet) | "Smärta" for Erik, place Ländrygg preset |
| `-show:kroppExercise` (sheet) | "Ändra övning" for Erik's "Katten och kon" (`ex_cat`) |
| `-show:kroppReminder` (sheet) | "Påminnelse för övningar" (Erik) |
| `-show:kroppTherapist` (sheet) | "Visa för behandlaren" for Erik: pain line + last five treatments |

## Sinne (0.8, sinneforms lane)

Open the page with `-open:sinne`.

| Key | What it shows |
|---|---|
| `-show:sinneNote` (sheet) | "Ny rad i dagboken" for Erik |
| `-show:sinneScore` (sheet) | "Ändra formulärsvar" for Erik's PHQ-9 (`form2`) |
| `-show:sinneTalk` (sheet) | "Nytt samtal" for Erik |
| `-show:sinnePrep` (sheet) | "Inför samtalet" for Erik |
| `-show:sinneForCare` (sheet) | "För vården" for Erik |

## Allergier (0.9, form lane)

Open the page with `-open:allergier`.

| Key | What it shows |
|---|---|
| `-show:allergiForm` (sheet) | "Ny överkänslighet" for Erik |
| `-show:allergiFormEdit` (sheet) | "Ändra överkänslighet" for Erik's bee sting, anaphylaxis (`al_geting`) |
| `-show:allergiPen` (sheet) | "Ändra adrenalinpenna" for Erik's pen (`pen_e1`) |
| `-show:reimbursement` (sheet) | "Kvitton för ersättning" for Erik, this year, all types |
| `-show:vardExport` (sheet) | "Exportera för vården" for Erik |
| `-show:arligtBevis` (sheet) | "Årligt bevis" before running: three lines, last-proof line, "Kör beviset" |
| `-show:arligtBevisKlar` (sheet) | "Årligt bevis" with a ready-made invented report (412 poster, 141 papper, 2 not fetched) |
| `-show:allergiPlan` (sheet) | "Läkarens plan" for Erik |
| `-show:allergiCardEdit` (sheet) | "Nödkortet för Erik" |
| `-show:nodkort` (sheet) | the emergency card of Erik |
| `-show:nodkortLocked` (sheet) | the same card as opened from the lock page (only "Klar") |
| `-show:medicalID` (sheet) | "Medicinskt ID på iPhone" for Erik |

## Kvitto (0.11)

| Argument | Meaning |
|---|---|
| `-show:kvittoReview` | (sheet) "Läs kvitton": an invented receipt drawn in code (Exempelapoteket, 468 kr, two rows, pharmacy total 1 120 kr), "Kvitto 1 av 2", the amount's mark tapped so the box shows on the photo. Combine with `-open:kostnader` |

## Hud (1.1)

All are sheets for Erik with the sample data; combine with `-open:hud`. `-zone:skuldra-v` on the page starts with that zone picked.

| Argument | Meaning |
|---|---|
| `-show:hudMark` | the mark "Den mörka på skulderbladet": photos oldest → newest, the first and the latest side by side, "Jämför med Claude" |
| `-show:hudCompare` | the same, scrolled to the comparison and Claude's stored notes (changes, ABCDE, the fixed footer) |
| `-show:hudMarkForm` | "Ändra märke" for that mark (name, day, body map, place words, note) |
| `-show:hudFlare` | "Ändra besvär": Erik's going eczema (kind chips, days, 0–10, map, medicines, helped, triggers, photos) |
| `-show:hudSunburn` | "Ändra solbränna" (Exempelstranden) |
| `-show:hudSunscreen` | "Ändra solskydd" (Exempelsol Sport, SPF 50) |
| `-show:hudSkinType` | "Hudtyp": six rows with SSM's lines and the source |
| `-show:hudDoctor` | "Visa för hudläkaren" for Erik; with `-hudPDF:/path/file.pdf` the PDF is also written there |
| `-show:kostMeal` | "Ändra måltid" (Erik's two cakes outside the plan, with symptoms) |
| `-show:kostPhoto` | "Ändra måltid" with the Foto section (Erik's lunch) |
| `-show:kostPlan` | "Ny version av planen", starting from Erik's plan in force |
| `-show:kostDiet` | "Ändra ordination" (Lågfodmap, dietist) |
| `-show:kostDoctor` | "Visa för dietisten" for Erik; with `-kostPDF:/path/file.pdf` the PDF is also written there |
| `-show:somnProblem` | "Ändra problem" (Erik: Vaknar på natten, since 150 days) |
| `-show:somnSnore` | "Ändra anteckning" (Erik's loud snoring, noticed by Maria) |
| `-show:somnAid` | "Ändra hjälpmedel" (Erik's mouthguard, helped a little) |
| `-show:somnDoctor` | "Visa för läkaren" for Erik with the eight invented nights; with `-somnPDF:/path/file.pdf` the PDF is also written there |
| `-show:somnGoal` | "Mitt mål" (7 tim, 15-minute steps) |

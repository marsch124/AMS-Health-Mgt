# AMS Health Mgt — expert panel 2

Date: 30 Nov 2026. Input: the build brief (53 answers + picks from the first review by a GP, a health-informatics professor and a behaviour scientist). This panel does not repeat that review.

Panel (each speaking from daily practice in Sweden): dentist · pharmacist at an apotek · physiotherapist + chiropractor · clinical psychologist · district nurse · medical secretary · allergist · cardiologist / preventive medicine (critical of "longevity" claims) · a patient with a long-term illness who dropped many health apps · accessibility specialist · privacy / security engineer · Apple Design Awards judge.

Three owner decisions are respected and not reopened: no forced red-flag help path; no special retention / separate consent / "Mind never sent" rule for the document reader; each spouse sees everything of the other, Mind included.

**"CHECK"** = a Swedish or Apple fact the panel believes is right but that must be verified on the official page before it ships. All such facts are collected again at the end. Facts looked up on 30 Nov 2026 are marked "(looked up)".

---

## A. Corrections

Format: **who** — what is wrong or risky — *fix*.

### Dental

- **A1. Dentist** — "Dental support … paid through Försäkringskassan on TLV's reference prices, *not on the invoice*" is wrong. The dentist's receipt lists, per treatment, the clinic's price, the reference price and the "ersättning från Försäkringskassan"; the patient's running status is on Försäkringskassan "Mina sidor". What is true: the high-cost protection is counted on the *reference price*, not on what the clinic charged. *Fix: read the three numbers per line from the receipt; never calculate the subsidy yourself; link to Mina sidor for the true balance.*
- **A2. Dentist** — the support has more parts than the brief names, and they changed in 2026. Missing: **tiotandvård / särskild tandvårdsersättning** (from 1 Jan 2026, for those who turn 67 or more in the year: the patient pays 10 % of the reference price for the covered treatments; examinations and preventive care are outside it — looked up, amounts CHECK); **särskilt tandvårdsbidrag (STB)** for certain illnesses and dry-mouth medicines; **Frisktandvård / abonnemangstandvård** (fixed monthly fee, 3-year contract — costs then look completely different); the allmänt tandvårdsbidrag can be **saved up to two years** (looked up) and its age bands and amounts changed in 2026 (CHECK); the 12-month **ersättningsperiod** is started by the dentist, not by the calendar. *Fix: keep each as a data row with source + date; ask the owner which apply (question bank).*
- **A3. Dentist** — tooth chart conventions that embarrass an app when wrong: the chart is drawn **as the dentist sees the patient** (patient's right = left of the screen; quadrant 1 top-left, 2 top-right, 3 bottom-right, 4 bottom-left); 11–48 permanent teeth; a tooth has **states** ("saknas", "extraherad", "ej frambruten", "implantat") and **surfaces** (mesial, distal, ocklusal/incisal, buckal, lingual/palatinal); a **bridge ("bro") spans several teeth**, so one treatment must be able to belong to more than one tooth. *Fix: build the chart with "Höger / Vänster" written on it and a data model with state, surfaces and multi-tooth work.*
- **A4. Dentist** — "gum measurements" in the clinic = pocket depth ("fickdjup", mm) at six points per tooth plus bleeding on probing: up to 192 numbers a visit. No patient will type that. *Fix: store the hygienist's printout as a document plus two summary facts (number of pockets ≥ 4 mm, bleeding %) only when the paper states them.*
- **A5. Dentist** — do not build in "every 6 months". The Swedish recall interval ("revisionsintervall") is set per patient by risk, commonly 12–24 months. *Fix: the next visit comes from what the clinic wrote, never from a rule in the app.*
- **A6. Dentist** — every Swedish dental receipt carries TLV's **åtgärdskod** (e.g. 101 examination, 3xx preventive, 7xx fillings, 8xx crowns — CHECK code ranges) and a tillståndskod. They are the dental equivalent of the codes the brief asks for elsewhere. *Fix: keep the åtgärdskod exactly as printed beside the plain word, on the tooth's history.*

### Medicines

- **A7. Pharmacist** — "each medicine with … the Swedish product number" will break the list: by the generic-substitution rule ("utbyte", "periodens vara") the pharmacy hands out a **different product, with a different name and number, at almost every uttag**. *Fix: a medicine's identity is substance + strength + form (with ATC); the product name and number are "last dispensed" details underneath. Otherwise the same tablet shows up as three medicines.*
- **A8. Pharmacist** — name the source correctly: the patient's list is **Läkemedelskollen** (eHälsomyndigheten), reached from 1177 or any pharmacy app. It shows prescriptions, **uttag kvar**, validity, the **högkostnadsskydd** status and **fullmakter** (looked up; exact field labels CHECK — "giltigt t.o.m." rather than "giltig till"). The pre-visit nudge should say "jämför med Läkemedelskollen".
- **A9. Pharmacist** — the medicine high-cost protection must be **read, not calculated**: the ceiling is 3 800 kr per 12 months since 1 July 2025, with a different ceiling (2 950 kr from 1 Jan 2026) for periods begun before that date (looked up; CHECK); it counts only prescription medicines inside the benefit ("inom förmånen") — not receptfria, not supplements, not vaccines, not prescriptions outside the benefit. Läkemedelskollen and the receipt already show the sum paid and the period end. *Fix: store "paid so far, according to the pharmacy, on [date]" from the receipt or screenshot. Same for care visits: 1 450 kr per 12 months, a region may set lower (looked up; Region Östergötland CHECK); the region's e-frikort does the counting.*
- **A10. Pharmacist** — a prescription inside the benefit can normally be collected again only when about two thirds of the previous supply's time has passed (CHECK). Patients are surprised by this at the counter. *Fix: show "kan hämtas tidigast [date]" as approximate with its source — this is what makes "uttag kvar" useful.*
- **A11. Pharmacist** — "taken / later / skip" fits only fixed daily doses. Real lists also hold **vid behov** medicines (log when taken, show the daily maximum from the label), **kurer** with an end date (antibiotics), **weekly / monthly / injection** schedules, and **step-up / step-down** plans. Swedish dose shorthand ("1+0+1", "1 × 2", "1 tablett vid behov, högst 3 per dygn") must be kept as written. *Fix: four schedule types from the start of the Medicines release, with the label text always kept verbatim.*
- **A12. Pharmacist** — the clash-check sentence "no known clash found in [source]" claims the app looked something up. Without a licence it cannot query Janusmed or FASS, and neither covers most supplements. The pharmacy already runs an electronic check at every dispensing (EES, eHälsomyndigheten — CHECK). *Fix: until a licensed source is really queried, ship no result line at all — only "Öppna i Janusmed" with the substances, plus "apoteket kontrollerar dina recept vid varje uttag; fråga om receptfritt och kosttillskott".*
- **A13. Pharmacist / professor's rule extended** — "Claude never invents a code" must also cover **ATC, product numbers, NPU and åtgärdskoder**. Codes are stored only when printed on the paper or matched against an official table and labelled "matched by the app". The ATC index is WHO copyright — do not commit it to a public repository; Läkemedelsverket's open product data (NPL / Läkemedelsfakta) carries substance, strength, form and ATC per product (licence CHECK) and is downloaded at run time.
- **A14. Pharmacist** — use the Swedish legal categories, because they decide what a pharmacist can check: receptbelagt läkemedel · receptfritt läkemedel · växtbaserat / traditionellt växtbaserat läkemedel · **kosttillskott** (legally food, not medicine). Apple Health's medicine list in Sweden is free text without codes (CHECK) — treat it as "typed by me", never as a coded source.

### Body care

- **A15. Physiotherapist** — "pain 0–10" is the **NRS** (numerisk skattningsskala); VAS is a 100 mm line. Write NRS, and always say which pain: "som värst / i genomsnitt, senaste dygnet". Mixing them makes the trend meaningless.
- **A16. Physiotherapist** — body map: the back view is mirrored, and left/right mistakes are the classic error. *Fix: "Höger" and "Vänster" printed on both views; a tap also stores the pain's character (molande, stickande, domning, utstrålande); every region also reachable from a plain list (see A49).*
- **A17. Chiropractor** — the brief lists "chiropractic, massage and physiotherapy" and leaves out the **naprapat**, a licensed profession most Swedes with a bad back know. Fysioterapeut, kiropraktor and naprapat are "legitimerade"; a massage therapist is not, and is not health care. Only care from a provider with a region agreement counts toward the high-cost protection. *Fix: each provider in the directory has profession, "legitimerad yes/no" and "counts toward högkostnadsskydd yes/no/unknown".*
- **A18. Physiotherapist** — exercise sheets from clinic software are copyrighted pictures. *Fix: keep them as the owner's own documents; never in the repository, tests or guide pictures.*

### Mind

- **A19. Psychologist** — in Swedish, **"journal" means the medical record** (Journalen on 1177). A tile part called "Journal" in Mind will be misread by both users. *Fix: "Dagbok". Same trap: "recept" means both prescription and food recipe — call the second "Kostråd" or "Matrecept"; never a bare "Recept" for both.*
- **A20. Psychologist** — PHQ-9 and GAD-7 are used, but the form Swedish primary care hands out most for depression is **MADRS-S** (CHECK), with AUDIT, ISI and KEDS around it. All have validated Swedish wordings that must be reproduced word for word (never translated by the model; reuse terms CHECK). They ask about "the last two weeks" (MADRS-S: three days) — so no more often than that, and never as a daily chart.
- **A21. Psychologist** — keep the two faces of Mind apart, as the brief intends: the daily side has words and no numbers; a questionnaire total appears only in the "för vården" view, as number + date + which form, with no colour bands and no verdict words written by the app.
- **A22. Psychologist** — help-line list: numbers, opening hours and who runs each are data with source and date (112, 1177, Självmordslinjen 90101, Jourhavande medmänniska, the regional psychiatric emergency unit — all CHECK). Abroad, 112 still works in the EU but the Swedish lines may not be reachable — say so on the card.

### Vaccines

- **A23. District nurse** — "boosters due by Folkhälsomyndigheten's rules" holds only for the national programmes and recommendations. **TBE and travel vaccines follow the product's schedule (FASS) and regional guidance**, which differ by brand (FSME-Immun / Encepur), by age at the first dose (stricter from 50 or 60 — regions differ; looked up, CHECK) and by immune status. *Fix: each dose stores the product name; "next dose" is shown only when brand, dates and age band match a named, dated schedule — otherwise "fråga vaccinationsmottagningen". One wrong TBE date and a nurse stops trusting the app.*
- **A24. District nurse** — know where the records really are: Region Östergötland records vaccinations in **MittVaccin** (looked up); whether the patient sees them in Journalen on 1177 is CHECK; private vaccinators keep their own; the national register holds only programme vaccines and covid-19 (CHECK). For adults the truth is often a **handwritten yellow card with stickers**. *Fix: the "first win in 5 minutes" must be tested on a photographed handwritten card, not only on a clean print (see D).*
- **A25. District nurse** — "travel vaccines for a destination" is advice that depends on route, season, length, health and pregnancy; it belongs at a vaccination clinic. *Fix: the app shows the person's current protection and the trip, links to 1177's travel-vaccination page, and records what the clinic advised.*
- **A26. District nurse** — use the words on the card: grundvaccination, dos 1/2/3, påfyllnadsdos, batchnummer, vaccinatör. Yellow fever is valid for life since 2016 (WHO — CHECK): no booster reminder. Adults' diphtheria–tetanus(–pertussis) booster is recommended every 20 years (CHECK).

### Papers, terms and the summary

- **A27. Medical secretary** — "1177 PDFs": Journalen generally has no PDF download. What exists is a **browser print**, a **screenshot**, or an official **journalkopia** ordered from the region (CHECK how in Region Östergötland). Browser prints carry headers, footers, page breaks through tables and web addresses. *Fix: the invented test set must contain these three shapes, not tidy lab-style PDFs.*
- **A28. Medical secretary** — lab names in Swedish records carry a **system prefix that is part of the name**: P- (plasma), S- (serum), B- (blood), U- (urine), fP- (fasting plasma), Erc-, Pt- (e.g. "fP-Glukos", "B-HbA1c", "Pt-eGFR"). Dropping it merges different tests. The NPU code is usually **not printed** on what the patient sees, and Apple Health gives no LOINC for Swedish lab results. *Fix: keep the full printed name; NPU only when printed or matched from the official list (A13); drop the LOINC line from the brief.*
- **A29. Medical secretary** — the one-page summary will be scanned as an "inkommen handling" or laid aside. To be scannable and fileable it needs: full name and **personnummer** in a header on every page, date printed, "sida 1 (1)", A4, black on white, readable in greyscale, at least 11 pt, and the line **"Patientens egen sammanställning — inte en journalhandling"**. A one-line warning strip at the very top (medicine allergy, blood thinner) mirrors where Swedish records put "Uppmärksamhetsinformation".
- **A30. Medical secretary** — the FHIR / International Patient Summary export cannot be received from a patient by any Swedish clinic today. *Fix: keep the data mappable; build the export late; never promise it early. The PDF is the real export.*
- **A31. Medical secretary** — the case folder needs the Swedish steps with their dates: **remiss** (sent / "remissbekräftelse" received), **egenremiss / egen vårdbegäran**, **kallelse**, visit, "åter vid behov". With those dates the app can show the **vårdgaranti** day count (0–3–90–90 — CHECK) as "day 62 of 90, according to 1177's rule", which is what gets a patient to call. Also useful per person: where each is **listad** (vårdcentral) and any **fast läkarkontakt**.
- **A32. Medical secretary** — Swedish formats everywhere: date as 2026-11-30 (as 1177 prints it), decimal comma, a space as thousands separator, years never grouped, personnummer as ÅÅÅÅMMDD-XXXX.

### Allergies

- **A33. Allergist** — the brief's wording *side effect ("överkänslighet")* is wrong. **Överkänslighet** is the umbrella word; under it are **allergi** (immune) and **icke-allergisk överkänslighet / intolerans**; a **biverkning** is a side effect and a different thing. Swedish records grade the warning by seriousness (livshotande / skadlig / besvärande) and certainty (bekräftad / misstänkt) (Socialstyrelsen's "uppmärksamhetsinformation" — CHECK). *Fix: use exactly those words instead of "documented / I think".*
- **A34. Allergist** — a positive prick test or IgE value is **sensitisation, not allergy**. *Fix: test results live with lab values; an allergy entry exists only when a reaction happened or a doctor stated it. Each entry: what, when, how fast, symptoms, treatment given, "utredd: ja/nej". Most recorded penicillin allergies turn out wrong on testing — the "utredd" field is what matters.*
- **A35. Allergist** — pollen: the Swedish source is Pollenrapporten (Naturhistoriska riksmuseet); forecasts run roughly February–September; whether the home town has its own counting station and whether the data may be reused are both CHECK. *Fix: outside the season the pollen line disappears instead of showing "no data".*
- **A36. Allergist** — blood type on an emergency card is never relied on in Sweden (blood is always typed again). *Fix: keep it, small, labelled "egen uppgift". Adrenaline pens: usually two, each with its own expiry.*
- **A37. Allergist + district nurse + pharmacist** — Allergies is the last module in the release order, yet "any allergies? which medicines?" is asked at every vaccination, dental visit and pharmacy counter. *Fix (owner's call, question 23): two plain lines in each person's profile from 0.1 — "Överkänslighet" and "Läkemedel just nu" — typed by hand, replaced by the real modules later.*

### Longevity

- **A38. Cardiologist** — SCORE2 is valid only for ages 40–69, without earlier heart or vessel disease, diabetes, kidney disease or inherited high cholesterol; 70+ uses SCORE2-OP; diabetes uses SCORE2-Diabetes. Sweden belongs to the **moderate-risk** region (looked up). It uses non-HDL cholesterol, and the "high risk" line moves with age (CHECK thresholds). *Fix: outside those limits the app shows "gäller inte för dig" with the reason — never a number.*
- **A39. Cardiologist** — Life's Essential 8 needs diet (a questionnaire), activity minutes, nicotine and sleep — none of which exist in 0.1 — and is defined in US units. *Fix: show only the parts that have data, each on its own; no total until all eight exist; convert units once, tested.*
- **A40. Cardiologist** — PhenoAge will almost never be computable from Swedish routine results: ordinary **CRP is reported as "<5" or "<1"** (the formula needs a real number from a high-sensitivity CRP); **RDW** and **lymphocyte %** are often not in a standard "blodstatus" (CHECK); glucose must be fasting (fP-Glukos); **ALP comes in µkat/L** (× 60 = U/L — CHECK) and CRP in mg/L (÷ 10 = mg/dL). *Fix: a checklist "what one blood draw must contain" for the owner to hand to a lab; a "<" value never enters the formula; and do not promise the number in 0.1.*
- **A41. Cardiologist** — the owner is an endurance athlete, and that bends "normal": a hard session or race in the 2–3 days before a blood draw raises CK, ASAT/ALAT, CRP, creatinine and troponin and shifts white cells; creatinine-based eGFR reads low with muscle mass (store the lab's own "Pt-eGFR" as printed, never recompute); a resting pulse near 40 is expected. *Fix: see B — training shown beside each blood draw. Without it the Longevity charts will show false alarms after every training block.*
- **A42. Cardiologist** — things that must never share one chart line: Garmin's overnight HRV and Apple's HRV (different measures); a watch's VO2max estimate and a lab test; scale body-fat and DXA; home and clinic blood pressure; calculated and directly measured LDL. And one source per measure — Garmin can also write into Apple Health, which doubles the data.
- **A43. Cardiologist** — "optimal" ranges: accept only a named guideline body with its class and level of evidence (ESC, Socialstyrelsen, Läkemedelsverket) — not a single study, book or clinic website. LDL / ApoB targets depend on a risk class a doctor sets, so show "målvärde enligt din läkare" when given, otherwise the lab range only. Lp(a) is measured once in life, stays in the unit printed (nmol/L and mg/dL do not convert), and is not a trend.
- **A44. Cardiologist** — a biological age moves by several years from one blood draw to the next from noise alone. *Fix: whole years only, with its range, and no trend line before at least three draws taken under similar conditions.*
- **A45. Cardiologist** — "No family history" is the owner's decision. But on the summary, an empty field reads as "none". *Fix: one fixed line, "Ärftlighet: registreras inte i appen".*

### Use, look and access

- **A46. Long-term patient** — in 0.1 the first screen risks being nine tiles of which two work, under a "Today" strip that is empty almost every day (vaccines and blood values rarely have something due today). Empty screens in week one are why apps get deleted. *Fix: questions 12 and 13.*
- **A47. Long-term patient** — "Bring in the last 10 years" + "I confirm every document" = hundreds of confirmations. By the thirtieth the user taps "confirm" without looking, which is worse than not confirming. *Fix: bulk import files every paper at once as "not yet confirmed" (the label already exists); values are confirmed when first used in a chart or summary, or in short batches of ten.*
- **A48. Accessibility specialist** — "compact: minimal padding, rows as tall as their words" collides with Apple's 44-point touch target and with large text. *Fix: rows may look tight but every tappable thing keeps a 44 × 44 pt hit area; every screen is checked at the largest accessibility text size, where side-by-side layouts (value beside its cut-out) stack vertically.*
- **A49. Accessibility specialist** — tooth chart, body map, charts and the page cut-out are pictures. *Fix: each tooth and body region is a VoiceOver element with a full spoken label ("Tand 16, höger överkäke, krona 2019"); each map also exists as a plain list; each chart has a one-sentence text summary and Apple's audio graph; the cut-out can be zoomed; values are spoken in Swedish ("noll komma fem milligram").*
- **A50. Accessibility specialist** — "each module its own colour for headings, buttons and marks": coloured headings on white often fail contrast (yellow, orange, light green), and about 1 man in 12 confuses red and green. *Fix: every module colour is checked at 4.5 : 1 in day and night, with a darker text variant where needed; "outside the range" is always a shape plus words ("över referens"), never colour alone; honour Increase Contrast, Bold Text, Reduce Motion and Differentiate Without Colour.*
- **A51. Design Awards judge** — Longevity as "the finest part" is in danger of becoming a wall of scores, and the Mac of becoming a wide iPhone. *Fix: one calm chart style used everywhere (lab band, dots for real measurements, a true time axis — three values in ten years are three dots, not a smooth curve); the Mac gets menus, keyboard shortcuts, drag and drop, Quick Look, printing and several windows. Long Swedish words ("Högkostnadsskydd", "Läkemedelslista") must wrap or hyphenate in tiles at large text, never truncate.*

### Privacy and safety of the data

- **A52. Security engineer** — "Emergency card: opens from the lock screen … WITHOUT unlocking" is not something an app can do on iPhone. Only Apple's **Medical ID** is shown from the emergency screen; an app cannot write to it. A lock-screen widget is possible but is then readable by anyone holding the phone. *Fix: Medical ID is the emergency card — the app produces the text and walks the user through copying it; add a printable wallet card; a lock-screen widget only if the owner chooses to show those lines publicly.*
- **A53. Security engineer** — the Face ID lock protects the app, **not the folder of originals** in iCloud Drive: anyone at the unlocked Mac or iPhone can open those PDFs in Files, and the Mac's search indexes their text. *Fix: say this plainly in Settings; keep the app's own records out of system search.*
- **A54. Security engineer** — iCloud data of this kind is end-to-end encrypted only when **Advanced Data Protection** is switched on for the Apple Account — for sharing, on both accounts (CHECK). Otherwise Apple holds the keys. That is an account setting, so it is the owner's choice — the app should show which state each account is in, and explain it in one sentence.
- **A55. Security engineer** — "sync through my iCloud (my devices + my wife's)" reads as if her records live in his account. Then his account being locked, closed or cleaned removes her health record too, and "delete one person" is not hers to do. *Fix: each person's records live in that person's own iCloud and are shared to the other; the "together" space is the only shared-owner part.*
- **A56. Security engineer** — the reader key typed in Settings stays in his Keychain; her devices use a different Apple Account and will not have it. *Fix: decide by use (question 1): either only he imports, or she types the key once on her device. Never put the key in the shared data.*
- **A57. Security engineer** — a 1177 page or a kallelse carries personnummer, full name and address on every sheet, and all of it goes to the reader. *Fix (question 21): mask personnummer and address on the device before sending (on-device text recognition finds the pattern), and keep a plain list "what left this device": document, pages, time. Reading results must fit a fixed form; text in a document can never trigger an action.*
- **A58. Security engineer** — two Apple rules that can stop the app cold: (1) **TestFlight builds stop opening 90 days after upload** — for a health record, "the app will not open at the clinic" is the worst failure; (2) App Review guideline 5.1.3(ii) says apps "may not store personal health information in iCloud" (looked up) — so this app must never go to external testing or the App Store; it stays with internal testers only (CHECK that internal builds are not reviewed). *Fix: a fresh build at least every 60 days whether or not anything changed, with a warning inside the app from day 75; and the plain files plus the PDF summary must stay readable with no app at all.*
- **A59. Security engineer** — invented test people need invented personnummer that cannot belong to a living person: use Skatteverket's published test numbers (CHECK). No 1177, region or pharmacy logos or page layouts in the public repository or guide pictures.
- **A60. Security engineer** — "one tap to delete one person's data everywhere" must name what "everywhere" covers: records, every saved version, the change log, originals in iCloud Drive (which then sit 30 days in "Recently Deleted"), safety copies — and what it cannot reach: exports already saved elsewhere, printed pages, and what was sent for reading earlier. The confirmation screen lists both.
- **A61. Security engineer** — the encrypted export is worthless if the passphrase is forgotten, and equally lost if it is kept only on the same account. *Fix: a printed recovery sheet (where the data lives, how to open the export with standard tools, the passphrase written by hand), offered at first export and checked at the yearly restore proof.*
- **A62. Security engineer** — keep health words out of the side channels: system logs and crash reports, the app-switcher preview (blur it), the clipboard, Apple Watch and CarPlay notification mirrors, Mac screen sharing, and file names in the originals folder (a file called "…-depression.pdf" shows in every file dialog).
- **A63. Security engineer / professor's test extended** — "how often Claude gets the 30 invented documents right" measures invented documents. *Fix: also count, privately on the device, how often the user corrects a suggested value on real papers; show that number in Settings. It is the real accuracy.*

---

## B. "I wish all my patients had this"

Ranked inside each profession by value for effort (first = best). **S** = small (a screen or less), **M** = medium.

| Who | Detail | Size |
|---|---|---|
| **Dentist** | 1. **Hälsodeklaration ready**: every Swedish dental visit starts with this form. One screen that answers it from the record — blood thinners, bone medicines (bisphosphonates, denosumab), dry-mouth medicines, heart valve or joint implant, allergies (penicillin, latex, local anaesthetic), pregnancy, smoking. | S |
| | 2. Tooth history with the receipt's åtgärdskod, the date and who did it — and for crowns and bridges the date the clinic's guarantee ends (from the receipt). | S |
| **Pharmacist** | 1. **"Räcker till"**: from the uttag date, pack size and dose, the day the medicine runs out and the earliest day the next uttag is possible — plus "enough for the trip?" when a journey is in the calendar. | M |
| | 2. One list to show at the counter with receptfritt and kosttillskott included, by substance name, and a line "fullmakt för maka/make: ja, sedan [date]". For controlled medicines abroad, a note that a Schengen certificate from the pharmacy is needed (CHECK). | S |
| **Physio + chiropractor** | 1. **Patient-specific function** (PSFS): three activities the person picks ("run 10 km", "lift the bike onto the roof"), each 0–10, at every visit. Clinicians treat function, not pain numbers. | S |
| | 2. Home exercises logged in the clinic's own dose ("3 × 10, 2 ggr/dag") with one tap "gjort" and an optional "smärta under 0–10" — shown to the therapist as a simple week grid. For the athlete: training volume from Garmin beside the pain line, as two lines on one time axis and no claim of cause. | M |
| **Psychologist** | 1. **"Inför samtalet"**: since the last session — the mood taps, sleep, homework done, and "what I want to talk about", on one screen. | S |
| | 2. Validated forms scored exactly, plotted by date with "treatment started" and "medicine changed" marked on the axis. | M |
| **District nurse** | 1. **A vaccination card that mirrors the paper card**: vaccine, dose number, date, batch, vaccinator — and "next dose" with the named schedule. Shown full screen at the clinic. | S |
| | 2. **Home blood pressure the way 1177 teaches it**: seated, after 5 minutes' rest, two readings morning and evening for a week (CHECK) — the app shows the week's average, not single readings, and marks each value "hemma" or "på mottagning". | M |
| **Medical secretary** | 1. The scannable one-page summary (A29). | S |
| | 2. **"When I phone the clinic" card**: personnummer, where I am listed, my current medicines, my question — and the remiss with its dates and vårdgaranti day count. | S |
| **Allergist** | 1. A reaction record that answers the allergist's first five questions (what, when, how fast, which symptoms, what helped), with a photo of the rash and "utredd: ja/nej". | S |
| | 2. Symptom days laid over the pollen season per pollen type — it shows which pollen is the culprit, which is what decides allergy vaccination. | M |
| **Cardiologist** | 1. **Training beside every blood draw**: the 72 hours before the sample, from Garmin ("4 h ride the day before"), printed under the value and on the summary. For an endurance athlete this single line prevents most false alarms. | S |
| | 2. Honest states instead of numbers: "gäller inte för dig" (SCORE2 outside its limits), "för få mätningar för en trend", "mätt en gång — behöver inte upprepas" (Lp(a)). ECG recordings from the watch kept as documents with the symptom noted. | S |
| | 3. For a competing athlete: beside each medicine and supplement, a link to check it in Antidoping Sverige's medicine list (name CHECK: "Röd-gröna listan"), and the note that supplements can be contaminated. | S |
| **Long-term patient** | 1. **Inkorg**: one "Lägg till" button everywhere — photo, file or a typed line — saved in two seconds and sorted later. Nothing has to be classified before it is safe. | M |
| | 2. **Quiet weeks**: a switch that silences everything but time-critical medicines for a chosen time, and on return shows no backlog. | S |
| **Accessibility** | 1. A one-sentence plain summary above every chart ("LDL 3,1 → 2,6 mmol/L på två år, inom labbets referens") — it serves VoiceOver, older eyes and a hurried doctor alike. | S |
| | 2. A list twin for the tooth chart and the body map. | S |
| **Security engineer** | 1. **"Vad har lämnat enheten?"**: every document sent for reading, with time, page count and what was masked. | S |
| | 2. The printed recovery sheet (A61). | S |
| **Design Awards judge** | 1. **One gesture everywhere**: press and hold any value, in any list, chart or summary, to peek at the cut-out of the paper it came from. It turns the brief's main promise into something you can feel. | M |
| | 2. A second lens beside the tiles: one lifelong timeline per person (the tiles are the filing cabinet; the timeline is the life). | M |
| | 3. The import moment: the values lift off the scanned page into the record (with a plain cross-fade when Reduce Motion is on). | M |

**Top ten across the panel, by value for effort:** training beside every blood draw · press-and-hold to see the source · the scannable one-page summary with personnummer header · the vaccination card that mirrors the paper card · the one-sentence summary above every chart · Inkorg (capture now, sort later) · hälsodeklaration ready · "räcker till" · "what left this device" list · quiet weeks.

---

## C. Why people drop health apps after three weeks — and this app's answers

Told by the patient, with the behaviour of the other eleven's patients in mind.

| What kills it | What it looks like in week three | Design answer for this app |
|---|---|---|
| **Entry effort** | Every fact must be typed and filed before it counts. Typing what already stands in 1177 feels like punishment. | Paper in, record out: the import is the only main road. Inkorg takes anything in two seconds. Typing is the exception and is never asked for a value that is on a paper. Manual add of one vaccine dose or one blood value takes under 15 seconds. |
| **Confirm fatigue** | Twenty "is this right?" screens per document; then blind tapping. | One confirmation per document, only unsure values marked (already in the brief); bulk imports file first and confirm later in small batches (A47). |
| **Nagging** | Notices that fire when the thing was already done, or on a day with nothing to say. | No notice on a day with nothing due. Never a number on the app icon unless something is time-critical. One calm daily summary only when it has content. Quiet weeks. Each spouse sets their own level (in the brief). |
| **Guilt** | Red badges, broken streaks, "you missed 4 days", a backlog waiting after a holiday. | No streaks anywhere, not only in Mind. A missed thing disappears; it never piles up. After a break the app opens exactly as calm as before — no "catch up" screen. Words like "missed", "late", "failed" are not used; "inte registrerat" is. |
| **Empty screens** | Nine tiles, seven empty; charts with one dot; a Today strip with nothing. | Show only the parts that work. A tile appears when its first record exists (or when the owner opens it from "Fler delar"). An empty chart says what one more paper would add. The Today strip shows the next thing coming, or folds away. |
| **Data that never comes back** | The app takes and takes; nothing it knows is ever useful at the moment that matters. | Three give-backs, all automatic: (1) before a visit — "what changed since last time" and my questions; (2) at the clinic — the summary in two taps, offline; (3) once a year — the health evening's "your year" page. Each chart gives one plain sentence, not only dots. |
| **It fails at the appointment** | No reception in the waiting room, Face ID fails with a mask, the page takes five taps. | Everything works offline. "Visa för vården" is one tap from the first screen. The screen stays awake and bright while shown. Passcode fallback always. |
| **The sick-day problem** | The day you are ill is the day you cannot manage an app. | On a bad day only two things are asked for at most: "Lägg till" (a photo) and one tap. Everything else waits without comment. |
| **One spouse becomes the secretary, the other the watched** | He files; she never opens it; or she feels checked on. | The app must be fully useful to her even if she never files anything: her vaccination card, her next appointment, her summary — ready when she opens it. Who changed what is visible to both, in both directions (question 11). |
| **Lost trust after one wrong value** | One misread decimal and the whole record is doubted. | The cut-out beside every value (in the brief), the press-and-hold peek, the provenance label, and the private "how often I corrected it" number (A63). |
| **Lost data or a dead app** | New phone, the app is empty; or the build expired. | Version log and proven restore from 0.1; originals as plain files; a fresh build every 60 days (A58). |
| **It keeps changing** | A redesign moves everything every month. | The first screen and the main gestures are fixed in 0.1 and then left alone; new parts arrive as new tiles, not as a new layout. |

---

## D. Release 0.1 scope check

The brief's 0.1 = foundation (two people, sharing, lock, Today strip + tiles, import with Claude, documents, directory) + Vaccines + Longevity.

**Verdict:** the foundation and Vaccines fit one excellent release. Longevity as written is three releases' worth (blood values, three scores, biological age, fitness from two device sources, body composition, check-ups, "optimal" ranges). Shipping all of it in 0.1 is where the embarrassing mistakes would come from — a wrong unit in a risk score, a biological age from a "<5" CRP.

### The smallest version that is still excellent

1. **Two people, each with their own records, both seeing both** — with the sharing proven on two real Apple Accounts.
2. **Lock** (Face ID / Touch ID / passcode).
3. **Import**: share sheet + camera on iPhone, drag and drop on the Mac; one confirmation per document; the cut-out beside every value; provenance labels; Inkorg for anything not yet sorted.
4. **Documents**: the original one tap away and as a plain file in the chosen folder.
5. **Safety from day one**: every change a new version, the who-changed-what log, a restore that has been proved once before the first real paper goes in.
6. **Vaccines, complete**: card view, doses with product name and batch, "next dose" only where a named schedule applies, personal-copy certificate offline.
7. **Longevity, part one = "Blodvärden"**: every lab value over the years with the lab's own range, the unit as printed, the source cut-out, the one-sentence summary — plus the training-beside-the-draw line. And three or four device trends (question 18).
8. **Directory, self-filling**: clinics and people picked up from the papers, corrected by hand.
9. First screen: the Today strip that shows the next thing coming, and only the tiles that work.
10. What's new, How it works with pictures, Signs in this app, the version number — in Swedish.

**Move to 0.2 ("Longevity, part two"):** SCORE2, Life's Essential 8, PhenoAge, "optimal" ranges, body composition, check-up letters. They build on confirmed blood values and on facts 0.1 does not yet hold (smoking, blood pressure method, diet).

### Must not be cut from 0.1

- The version log and the proved restore — they cannot be added afterwards to data already entered.
- Both people in the data from the start, each in their own iCloud (A55).
- The original + cut-out + provenance label on every value — this is the app's character.
- Units and names exactly as printed (decimal comma, prefix, mmol/mol) — also impossible to repair later.
- Offline use, large text, VoiceOver labels on the vaccine card and the blood-value list, colour never alone.
- The disclaimer line, and the 60-day rebuild promise (A58).
- The test set's vaccine and lab part (at least a dozen invented papers, including a handwritten card and a browser print).

### Risky to promise in 0.1

| Promise | Why risky | Safer promise |
|---|---|---|
| "First win in 5 minutes: one 1177 paper fills my vaccine list" | Vaccines may not be in his 1177 view at all (MittVaccin; A24); the real paper may be a handwritten card, the hardest thing to read. | "One paper or photo in, and its doses appear — and adding a dose by hand takes 15 seconds." Test on a handwritten card first. |
| "Bring in the last 10 years" | Hundreds of papers, cost, confirm fatigue (A47); how far back 1177 shows is unknown (CHECK). | 0.1 files everything; confirms the last two years; older values confirm in batches. |
| "Boosters due" for every vaccine | TBE depends on brand and age band; regions differ (A23). | Next dose shown for schedules verified and dated; otherwise "fråga mottagningen". |
| "Travel vaccines for a destination" | Clinical advice (A25). | Protection list + trip + link + what the clinic advised. |
| Biological age, SCORE2, Life's Essential 8 | A38–A40, A44. | 0.2, after the blood values are confirmed. |
| "Tell me how often Claude gets them right" | The number from invented papers flatters (A63). | Report it, and add the real-paper correction count. |
| Sharing "like PARAGON, or better" | Accepting a share on a second Apple Account is the most fragile step in any two-person app and cannot be tried in a simulator. | Prove it by hand with two real accounts before the first real paper; keep a "sharing is working / last synced" line in Settings. |
| Garmin and Apple Health for both people, on three devices | She may wear nothing or something else (question 17); the Mac has no Health data of its own. | 0.1: his devices; hers when the answer is known. |
| iPhone, iPad and Mac all first-class on day one | Three layouts × day/night × large text is a great deal of picture-checking for one round. | iPhone and Mac first-class; iPad correct and tidy, polished in 0.2. |
| Cost per month before switch-on | Depends on the 10-year pile. | Give two numbers: the one-off pile and the normal month. |

Still to be asked by the builder, outside this list because the brief already demands it: where the folder of originals goes.

---

## E. Questions for the owner

24 multiple-choice questions, ordered by how much the answer changes the build of 0.1. The first option is the panel's recommendation.

**1. Who brings in your wife's papers?**
- a) I do it for both of us; she can add things when she likes *(recommended)*
- b) Each of us brings in our own
- c) Only I ever add anything; she just looks

*Why it matters:* it decides whether her iPhone needs the full import with its own key, or only a simple "add a photo".

**2. What do you see first when you open the app?**
- a) My own things, with a switch at the top: Me · Wife · Together *(recommended)*
- b) Both of us side by side
- c) "Together" first, then each person

*Why it matters:* it is the shape of the first screen and of every list under it.

**3. Where are your old health papers today?**
- a) Mostly inside 1177 — I would have to print or save them from there *(recommended to assume)*
- b) On paper in a binder
- c) Already as PDF files on the Mac
- d) A mix of all three

*Why it matters:* scanning a binder with the camera, saving pages from 1177 and dropping files on the Mac are three different roads; the first release polishes the one you will really use.

**4. What proof of your vaccinations do you two have?**
- a) Yellow paper cards, handwritten with stickers
- b) A list I can see on 1177 or get printed at the clinic
- c) Both
- d) Not sure — some may be missing

*(No recommendation — this is a fact.)* *Why it matters:* a handwritten card is the hardest paper for the reader; if that is what you have, the "first five minutes" is designed and tested around it.

**5. Where do your blood tests come from?**
- a) Only the vårdcentral and hospital, seen in 1177
- b) Also private labs I order myself (the kind that send a PDF report)
- c) Also sports or company health checks

*(Fact question; several may apply.)* *Why it matters:* each source prints results differently, and only a wide private panel contains what the biological-age formula needs.

**6. Longevity is large. What comes in the first release?**
- a) Blood values over the years and the fitness trends now; risk scores and biological age in the next release *(recommended)*
- b) Everything together, even if the first release comes later
- c) Scores first, the history of blood values later

*Why it matters:* the scores stand on confirmed blood values; building them in one go is where a wrong number would slip in.

**7. Does your wife get the Longevity part too?**
- a) Yes — the same part, for each of us *(recommended)*
- b) No, only me
- c) She gets her blood values, but no scores or biological age

*Why it matters:* the brief says "just for me"; it decides whether Longevity is built for one person or two from the start.

**8. Ten years of papers: how do you want to check them?**
- a) File them all at once; I check values a few at a time, when a chart or summary first needs them *(recommended)*
- b) I check every paper as it comes in
- c) Check the last two years properly; older papers are just kept, unchecked

*Why it matters:* hundreds of "is this right?" screens in the first week is the surest way to stop using the app.

**9. When a paper has something unreadable (handwriting, a stamp over a date)?**
- a) Keep the paper, mark it "to finish", and ask me about all of those together later *(recommended)*
- b) Ask me straight away, each time

*Why it matters:* it decides whether importing a pile is one sitting or twenty interruptions.

**10. May each of you change the other's records?**
- a) Yes, both may add and correct everything; the log shows who did what *(recommended)*
- b) Each may add to the other's, but only the owner can change or delete
- c) Only look

*Why it matters:* you both see everything — this is about who may *edit*, which changes every edit screen.

**11. When your wife adds or changes something in your records, do you want to hear about it?**
- a) A quiet line in my daily summary *(recommended)*
- b) No — I will see it in the log if I look
- c) A notice straight away

*Why it matters:* it sets how the two of you notice each other's activity, in both directions.

**12. The parts that are not built yet (Dental, Medicines, Mind …): show them on the first screen?**
- a) No — show only what works; new tiles appear with each release *(recommended)*
- b) Yes, all nine, the unbuilt ones marked "coming"

*Why it matters:* empty tiles in the first weeks make an app feel unfinished.

**13. The "Today" strip on a day with nothing due — which will be most days at first?**
- a) Show the next thing coming ("TBE dose 3 — in March") *(recommended)*
- b) Fold the strip away
- c) Say "Nothing today"

*Why it matters:* it is the top of the first screen, every day.

**14. A blood value outside the lab's normal range: how should it look?**
- a) A small mark and the words "över referens" / "under referens", in a calm colour *(recommended)*
- b) Amber or red
- c) No mark in the list — only when I open the value

*Why it matters:* it sets the tone of the whole Longevity part: a record, or an alarm board.

**15. And when a newly imported value is outside the range — where does it go?**
- a) Onto my "questions for the next visit" list, ready to ask *(recommended)*
- b) Onto the Today strip
- c) Nowhere special — just marked in the list

*Why it matters:* the app never judges a value; this decides what it does instead.

**16. The "optimal" range from research, next to the lab's normal range?**
- a) Hidden until I tap "research" on a value *(recommended)*
- b) Always shown beside the lab's range
- c) Leave it out for now

*Why it matters:* shown everywhere, it turns normal results into things to worry about.

**17. What does your wife wear or use for measuring?**
- a) An Apple Watch
- b) A Garmin watch
- c) Nothing on the wrist — perhaps a scale or a blood-pressure cuff
- d) Nothing

*(Fact question.)* *Why it matters:* it decides where her pulse, sleep and weight would come from — or that her screens are built around papers only.

**18. Which measurements do you want as trends in the first release?**
- a) Heart and fitness: resting pulse, VO2max, HRV *(recommended)*
- b) Those plus weight and blood pressure
- c) Everything the watch has, sleep and stress too

*Why it matters:* each one needs its own source rule and its own picture; fewer, done well, come sooner.

**19. A booster is coming up. When do you want to hear?**
- a) About a month before, in the daily summary — and for TBE, in good time before the tick season *(recommended)*
- b) Three months before
- c) Only in the monthly "what is due" summary

*Why it matters:* vaccines are the only reminders 0.1 has.

**20. Before a trip, what should the Vaccines part do?**
- a) Show what each of us is protected against and until when, and link to 1177's travel-vaccine advice *(recommended)*
- b) Try to list what the destination needs

*Why it matters:* the second is advice that depends on route and health and belongs to a vaccination clinic; it is also far more to build and keep current.

**21. Your personal number (personnummer) on papers that are sent away for reading?**
- a) Black it out on my device before sending; show it only on the printed doctor's summary *(recommended)*
- b) Send the papers as they are

*Why it matters:* nearly every Swedish health paper carries it on every page.

**22. At the clinic, how do you show your things?**
- a) I hold up my iPhone — a clean, large "show" screen *(recommended)*
- b) I print a page at home and bring it
- c) I send it beforehand as a message in 1177
- d) All of these at times

*Why it matters:* it decides which form gets the care first — the vaccine card and blood values in 0.1, the full summary later.

**23. Allergies and current medicines come late in the plan — but nurses and dentists ask about them at every visit. Until those parts are built?**
- a) Two plain lines in each person's profile from the start: "Överkänslighet" and "Läkemedel just nu" *(recommended)*
- b) Wait for the real parts

*Why it matters:* it makes the vaccine card and the show-screen complete from the first day, for very little work.

**24. How quickly should the app lock again?**
- a) After five minutes away *(recommended)*
- b) Every time I leave it
- c) Once a day is enough

*Why it matters:* at the clinic you switch between the app, the calendar and the camera; locking too eagerly is the daily irritation that makes people turn a lock off.

### Kept for later rounds (they change later releases, not 0.1)

- Emergency card and doctor's summary also in English, for trips abroad?
- Do you pay the dentist per visit, or a fixed monthly fee (Frisktandvård)? Which of you is 67 or older in 2026?
- Do you race under anti-doping rules, and want a check link beside each medicine and supplement?
- Do sick-leave papers (läkarintyg, Försäkringskassan) need a place?
- Private health insurance or an employer's wellness allowance (friskvårdsbidrag) to keep receipts for?
- A "quiet weeks" switch for holidays?
- An EU health card (EU-kort) with its expiry date in the "together" space?
- Should Advanced Data Protection be switched on for both Apple Accounts (A54)?

---

## Facts to verify before they ship (all "CHECK" items)

1. Dental: tiotandvård rules and amounts 2026; the allowance's age bands and amounts; saving for two years; STB conditions; åtgärdskod ranges; Frisktandvård in Region Östergötland.
2. Medicines: the 3 800 kr / 2 950 kr ceilings and steps; the two-thirds refill rule; Läkemedelskollen's exact field labels; the EES check at dispensing; reuse terms for Läkemedelsverket's product data; Apple Health medicines in Sweden; Schengen certificate.
3. Care visits: 1 450 kr and Region Östergötland's own ceiling; vårdgaranti 0–3–90–90; how to order a journalkopia; how far back Journalen shows.
4. Vaccines: TBE schedules per brand and age band as applied in Region Östergötland; whether the patient sees MittVaccin doses in 1177; what the national register holds; the 20-year adult booster; yellow fever valid for life.
5. Mind: MADRS-S as the common form; Swedish wordings and reuse terms; every help-line number and its hours.
6. Allergies: Socialstyrelsen's seriousness and certainty terms; Pollenrapporten's station list, season and reuse terms.
7. Longevity: SCORE2 limits and age-dependent lines; the PhenoAge units and the µkat/L conversion against the published worked example; which Swedish panels include RDW, lymphocyte % and high-sensitivity CRP; home blood-pressure method on 1177.
8. Apple: TestFlight's 90-day expiry; guideline 5.1.3(ii) and internal testing; Advanced Data Protection with shared data; that apps cannot write Medical ID.
9. Skatteverket's test personnummer; Antidoping Sverige's medicine list name; EU-kort validity.

## Sources looked up on 30 Nov 2026

- Försäkringskassan — tandvårdsbidrag and the 2026 reform letter: https://www.forsakringskassan.se/tandvardsbidrag
- 1177 — läkemedel på recept, kostnader; högkostnadsskydd för öppenvård; se dina läkemedel och förnya recept: https://www.1177.se
- Apotea — högkostnadsskydd (2026 changes): https://www.apotea.se/hogkostnadsskydd
- Region Östergötland, vårdgivare — MittVaccin checklists: https://vardgivare.regionostergotland.se
- Region Kalmar — TBE vaccination schedule cheat sheet; 1177 — vaccination mot TBE: https://www.1177.se/undersokning-behandling/vaccinationer/vaccination-mot-tbe/
- SCORE2 working group, European Heart Journal 2021: https://pmc.ncbi.nlm.nih.gov/articles/PMC8248998 ; Swedish primary-care study confirming the moderate-risk chart: https://bmcprimcare.biomedcentral.com/counter/pdf/10.1186/s12875-024-02446-w.pdf
- Apple developer forums quoting guideline 5.1.3(ii): https://developer.apple.com/forums/thread/844150 ; App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- University of Gothenburg pollen laboratory (Pollenrapporten stations): https://www.gu.se/biologi-miljovetenskap/goteborgs-universitets-pollenlaboratorium

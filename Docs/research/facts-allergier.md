# Facts for "Allergier" — read 2026-12-01

Every fact: what, the exact URL read, "read 2026-12-01". NOT VERIFIED = not read on a page today.
Note: pages marked (search snippet only) were not opened by me and are therefore NOT VERIFIED.

## 1. Pollen forecast (Norrköping)

**1.1 Free public API, no key — VERIFIED.** `curl https://api.pollenrapporten.se/v1/regions` answered HTTP 200 with no key or login; CORS header `Access-Control-Allow-Origin: *`. Read 2026-12-01 at https://api.pollenrapporten.se/v1/regions . API title "PLUPP Open Pollen API", version 2.1.0, docs https://api.pollenrapporten.se/docs (Swagger), spec https://api.pollenrapporten.se/openapi.json (read 2026-12-01). Endpoints in the spec: /v1/pollen-types, /v1/pollen-level-definitions, /v1/regions, /v1/forecasts, /v1/pollen-count.

**1.2 Norrköping region id — VERIFIED.** `2a2a2a2a-2a2a-4a2a-aa2a-2a2a303a3135` (name "Norrköping"). Source https://api.pollenrapporten.se/v1/regions , read 2026-12-01. Ready URL: `https://api.pollenrapporten.se/v1/forecasts?region_id=2a2a2a2a-2a2a-4a2a-aa2a-2a2a303a3135&current=true`. (24 regions in total incl. "Sverige". Region ids are listed as the "stable" data set in the API description, but resolve by name from /v1/regions rather than hard-coding if possible.)

**1.3 Level numbers and Swedish names — VERIFIED.** https://api.pollenrapporten.se/v1/pollen-level-definitions , read 2026-12-01:
0 Inga halter · 1 Låga · 2 Låga till måttliga · 3 Måttliga · 4 Måttliga till höga · 5 Höga · 6 Höga till mycket höga · 7 Mycket höga.

**1.4 Pollen types — VERIFIED.** https://api.pollenrapporten.se/v1/pollen-types , read 2026-12-01. 15 types: Hassel, Al, Tall, Sälg och viden, Alm, Björk, Bok, Ek, Gran, Gräs, Gråbo, Malörtsambrosia (all have forecasts) + Alternaria, Cladosporium, Epicoccum (mould, counts only, no forecasts). Each has thresholds (Hassel, Al etc.: low 10, medium 100, high 1000, very high 15000 grains/m3).

**1.5 Forecast JSON shape — VERIFIED (real sample, trimmed; from an in-season forecast for Norrköping, ids/pollenIds are API uuids).** Read 2026-12-01 at https://api.pollenrapporten.se/v1/forecasts?region_id=2a2a2a2a-2a2a-4a2a-aa2a-2a2a303a3135&limit=1 :
```json
{ "_meta": {"totalRecords": 319, "offset": 0, "limit": 1, "count": 1},
  "items": [{
    "id": "2a2a2a2a-2a2a-4a2a-aa2a-323a37383733",
    "regionId": "2a2a2a2a-2a2a-4a2a-aa2a-2a2a303a3135",
    "startDate": "2026-08-17",
    "endDate": "2026-08-19",
    "text": "Under prognosperioden väntar vi låga till måttliga halter av gräs- och gråbopollen. Eventuell nederbörd sänker halterna tillfälligt.",
    "isEndOfSeason": false,
    "images": [],
    "levelSeries": [
      {"pollenId": "2a2a2a2a-2a2a-4a2a-aa2a-2a313a323233", "level": 0, "time": "2026-08-17T00:00:00"},
      {"pollenId": "2a2a2a2a-2a2a-4a2a-aa2a-2a313a323236", "level": 0, "time": "2026-08-17T00:00:00"}
      /* ... 40 entries: one per pollen type per day */ ] }] }
```
Meaning (from the API description, https://api.pollenrapporten.se/openapi.json): a day with no data = "no forecast covering that day" — treat as "no data", not as 0. Overlapping forecasts: the newest wins; `current=true` gives the current one. Forecast `levelSeries` may include days outside startDate–endDate.

**1.6 Out of season (today, 1 Dec) — VERIFIED.** `.../v1/forecasts?region_id=<Norrköping>&current=true` returned 1 item (read 2026-12-01): startDate/endDate 2026-11-23, `isEndOfSeason: true`, `levelSeries: []` (EMPTY), and `text` = "I slutet av september avslutades säsongens rapportering av pollenprognoser. De flesta mätstationer avslutade då också sina mätningar men vid stationerna i Stockholm, Göteborg och Malmö fortsätter mätningarna i möjligaste mån året runt. ..." So the app must handle: isEndOfSeason true + empty levelSeries = show "Pollensäsongen är slut" (and the API text). Last in-season forecast seen for Norrköping ended early Sept (2026-09-04..07). Pollen-count for Norrköping exists (/v1/pollen-count?region_id=…; sample rows had `dailyCount: null, technicalError: true` = no data, not 0). Norrköping is not one of the stations that measure year-round.

**1.7 Terms of use / attribution — VERIFIED.** https://www.nrm.se/natur--och-miljoovervakning/pollenovervakning/pollenrapporten/lokal-pollenprognos/anvanda-vara-oppna-data (same text on https://pollenrapporten.se/… same path), read 2026-12-01:
- Free of charge; "Data får användas, distribueras och bearbetas med korrekt källhänvisning."
- Attribution to show: **"Palynologiska laboratoriet, Naturhistoriska riksmuseet"** (English: Palynological Laboratory, Swedish museum of Natural History).
- Open data: licence CC-BY-SA 4.0 (credit source, mark changes, share-alike).
- BUT "pollenprognoser i form av text och värden" fall under **CC-BY-ND 4.0: material may NOT be changed**, source must be named, time stamps must be respected. => The app must show the forecast text and level names UNCHANGED (don't reword the API `text`; mapping level number -> official name is fine). Check this reading with Martin's product choice; the page text itself labels CC-BY-ND as "Erkännande - Dela lika" (page typo).
- Usage rules: use only documented APIs; avoid mass download for many places at once; don't fetch the same data repeatedly (cache — forecasts change about daily); always use the latest update; you share bandwidth with others. (List was cut off after "Tänk på att du delar bandbredd" — remainder NOT READ.)
- Contacts named in the API description: elin.ohlsson@nrm.se (technical), bjorn.gedda@nrm.se (other) — not used.
- API rate limits / key: none stated (NOT VERIFIED beyond the guidelines above).

**1.8 Public page a person can open — PARTLY.** Page read: https://pollenrapporten.se/natur--och-miljoovervakning/pollenovervakning/pollenrapporten/lokal-pollenprognos (title "Pollenrapporten | Naturhistoriska riksmuseet"; read 2026-12-01). The fetched text did not mention Norrköping (the place picker is probably script-driven). **A Norrköping-specific URL: NOT VERIFIED** (https://pollenrapporten.se/pollenprognoser/norrkoping gave "Sidan kan inte hittas"). Safe link: the lokal-pollenprognos page above.

## 2. Swedish wording: allergi / överkänslighet / intolerans / biverkning; UMS

**2.1 1177 — VERIFIED (partly).** https://www.1177.se/sjukdomar--besvar/allergier-och-overkanslighet/allergi-och-overkanslighet/ (read 2026-12-01):
- "Allergi innebär att du inte tål ett visst ämne." (immune system reacts)
- "Du kan få besvär av vissa ämnen utan att kroppen bildar antikroppar. Det kallas för överkänslighet."
- "Så kallad laktosintolerans är en annan överkänslighet." — 1177 puts intolerans UNDER överkänslighet; no general definition of "intolerans".
- The page does NOT mention biverkning or läkemedel. => 1177's wording for **biverkning: NOT VERIFIED on that page**.

**2.2 Socialstyrelsen — VERIFIED.** "Informationsspecifikation för uppmärksamhetsinformation", version 6.1.2 – 2025, art. no. 2025-12-9984, published Dec 2025: https://www.ehalsomyndigheten.se/siteassets/ehm/2_verksamhet/ndi/interoperabilitet/ngs-om-ngs-status/uppmarksamhetsinformation/2025-12-9984.pdf (read 2026-12-01; the socialstyrelsen.se PDF links returned 404 today). Landing page https://www.ehalsomyndigheten.se/verksamhet/ndi/interoperabilitet/uppmarksamhetsinformation/ says release 6.1.2 published 15 Dec 2025 and a new release is planned for Dec 2026 (so wording may change after 15 Dec).
- Definition: "Uppmärksamhetsinformation är information i en patientjournal som behöver uppmärksammas särskilt."
- **Uppmärksamhetssignal** = "Signal som överför uppmärksamhetsinformation"; most providers show it as a symbol in the patient record (source: Socialstyrelsens termbank).
- **Varningsmarkering** (HSLF-FS 2016:40, 5 kap. 5 § 2 st.): provider must ensure records contain a marking that warns that a patient "har visat intolerans eller har en överkänslighet som innebär en allvarlig risk för hans eller hennes liv eller hälsa", easy to notice. (Note: the regulation itself says "intolerans eller överkänslighet".)
- Symbol categories (Tabell 1): **Överkänslighet** (with Allvarlighetsgrad **livshotande / skadlig / besvärande**), **Medicinskt tillstånd och behandling**, **Vårdrutinavvikelse** (info som kan leda till särskild vårdrutin), **Smitta**, **Ej strukturanpassad (historiskt angiven) uppmärksamhetsinformation**, and "Ingen eller inaktuell uppmärksamhetsinformation".
- Grades (definitions): Livshotande = "Som kan medföra fara för livet" (e.g. anafylaktisk chock); Skadlig = "Som kan medföra bestående skada, men som inte är livshotande"; Besvärande = "Som kan orsaka besvär, men som inte är livshotande eller skadlig". Allvarlighetsgrad = judged severity of a hypersensitivity reaction at a new exposure.
- Term "observandum": NOT found in v6.1.2 text (a search snippet claimed it for an older version; NOT VERIFIED). "UMS" as an abbreviation: NOT VERIFIED — the document uses "uppmärksamhetsinformation"/"UMI".

## 3. Adrenaline auto-injectors and anaphylaxis

**3.1 Products on fass.se — PARTLY VERIFIED (read 2026-12-01; availability per package changes, link to Fass Lagerstatus instead of stating it).**
- **Jext** 150/300 µg, ALK Nordic: https://fass.se/health/product/20091103000022/fass-text — page shows no "not supplied" notice; product resumé dated 2026-10-01; prescription, in högkostnadsskyddet. Live stock NOT VERIFIED (stock tab loads dynamically).
- **EpiPen** 300 µg, Viatris: https://fass.se/health/product/19961025000025/fass-text — no "not supplied" notice; resumé dated 2026-07-09. Live stock NOT VERIFIED. (A search snippet said some packages are restanmälda — not confirmed on the page.)
- **Emerade** 300 µg, Medeca Pharma AB: https://fass.se/health/product/20111209000075 — both packages show **"Tillhandahålls ej"** today. => do not list Emerade as available.
- **EURneffy** (adrenaline NASAL SPRAY, not a pen) 2 mg, ALK Nordic: https://fass.se/product/20221010000109 (2 pcs, varunummer 433718; one other package "Tillhandahålls ej"); 1 mg: https://fass.se/product/20250205000051 "Tillhandahålls ej". Prescription, not in högkostnadsskyddet, not interchangeable. Whether EURneffy 2 mg is currently supplied: NOT VERIFIED (the page did not state it explicitly).
- Anapen: not found on Fass today — NOT VERIFIED.
- All adrenaline pens are "Ej utbytbar" (not interchangeable at the pharmacy; new prescription needed when brand changes) — on the Fass pages above.

**3.2 1177 first-aid page — VERIFIED.** https://www.1177.se/olyckor--skador/akuta-rad---forsta-hjalpen/allergisk-chock--anafylaxi/ (read 2026-12-01). Headline steps (short, paraphrased): 1) Ring 112 direkt vid misstanke om allergisk chock. 2) Använd adrenalinpennan om du har en — före antihistamin och kortison. 3) Sätt den i lårets yttersida (går genom tunna kläder). 4) Ny dos efter 10–15 minuter om det inte blir bättre. 5) Hjärt-lungräddning om personen slutar andas. (The fetch tool summarised the page; wording is not verbatim — re-read the page before quoting exact sentences.)

## 4. Apple Medical ID ("Medicinskt ID") in Swedish

**4.1 Official page — VERIFIED.** "Ställ in och visa ditt medicinska ID", iPhone Användarhandbok, https://support.apple.com/sv-se/guide/iphone/iph08022b192/ios (iOS 27 default; same steps on the iOS 26 and iOS 18 versions, /26/ios/26 and /18/ios/18), read 2026-12-01.
- Intro: ett medicinskt ID innehåller info som kan vara viktig i en nödsituation, t.ex. "allergier, hälsotillstånd och dina nödkontakter"; "iPhone och Apple Watch kan automatiskt dela ditt medicinska ID under ett nödsamtal (**endast USA och Kanada**) och fysiskt till utryckningspersonal." => in Sweden it is NOT sent automatically in a 112 call.
- Create: 1) Öppna appen **Hälsa**. 2) Tryck på din bild (iOS 26/18: "din bild högst upp till höger"; iOS 27 text: "bilden") och sedan **Medicinskt ID**. 3) Tryck **Kom igång** eller **Ändra** och ange uppgifterna. 4) Under **Nödkontakter** tryck **Lägg till nödkontakt**. 5) Tryck **Klar**. Tip: håll på Hälsa-symbolen på hemskärmen och välj Medicinskt ID.
- Make it visible when locked: Hälsa > bilden > Medicinskt ID > **Ändra** > rulla till nederkanten > slå på **"Visa på låsskärm och Nödsamtal"** (real current wording). The wording "Visa när låst" and "Dela vid nödsamtal" are NOT on the page — do not use them.
- Others open it from a locked iPhone: "svepa uppåt (iPhone med Face ID eller iPhone Duo) eller trycka på hemknappen (iPhone SE), trycka på **Nödsituation** på skärmen för lösenkoden och sedan trycka på **Medicinskt ID**."
- Mentioned items: https://support.apple.com/sv-se/guide/iphone/iph08022b194/ios ("Ange din hälsoinformation i Hälsa på iPhone") says a medical ID can include "hälsotillstånd, läkemedel, allergier, blodgrupp och nödkontakter".
- Exact field/section names ("Allergier och reaktioner", "Läkemedel", "Blodgrupp"): **NOT VERIFIED** — the guide pages do not list the field labels in the text I could read; only the lower-case words above. Check on a real iPhone (screen) before writing them.

**4.2 Public API to write Medical ID — no (VERIFIED as far as available).** I found no HealthKit type for Medical ID. HealthKit does expose blood type as READ-only (`HKCharacteristicTypeIdentifier.bloodType`, "A characteristic type identifier for the user's blood type", https://developer.apple.com/documentation/healthkit/hkcharacteristictypeidentifier/bloodtype and `HKHealthStore.bloodType()` "Reads the user's blood type", read 2026-12-01 via developer.apple.com's documentation JSON). Only evidence on Medical ID itself: a developer-forum reply (Jan 2018, by a user, not Apple staff) https://developer.apple.com/forums/thread/70548 quoting the Health app: "This information is not included in your Health Data or shared with other apps." That is a forum post, not Apple documentation => "no public API" is consistent with what I read but NOT officially stated by Apple on a page I read. Treat as: no known API; the app can only guide the user.

## 5. Giftinformationscentralen / 112

- VERIFIED https://giftinformation.se/servicemeny/in-english/ (read 2026-12-01): emergency -> call **112** and ask for Poison info (day and night); less urgent acute questions: **010-456 6700**, day and night, every day; general/preventive questions on the same number, Mon–Fri 09–17. (Number format on the site: 010-456 6700; other pages write 010-456 67 00.)
- 1177's own poisoning page / wording for "acute allergic reaction" with 112: the allergic-reaction wording is in 3.2 above (ring 112). A 1177 page on poisoning was only seen as a search link, NOT READ. Allergic reaction is not a Giftinformation topic as such; for anaphylaxis use 112 (3.2).

## 6. Blood type in Swedish care

VERIFIED https://www.1177.se/liv--halsa/sa-fungerar-kroppen/blodgrupper/ (read 2026-12-01): "Information om din blodgrupp finns annars inte i din journal på 1177"; care checks blood type only at certain occasions (e.g. pregnancy, certain illness, transfusion, major surgery) and "Därför testas alltid bådas blod innan transfusionen." The page does not say anything directly about a patient-stated blood type, so "Swedish care does not rely on a self-stated blood type" is an inference: safe wording for the app: "Blodgrupp: bara om du vet den — vården testar alltid blodet själv före en transfusion." Official statement on self-stated blood type: NOT VERIFIED.

## NOT VERIFIED list
1. Norrköping-specific public pollen page URL.
2. API rate limits / remainder of the NRM usage guidelines after "delar bandbredd".
3. 1177 wording for "biverkning" (not on the allergy page); "UMS" abbreviation; "observandum" in the current spec.
4. Live availability (lagerstatus) of Jext, EpiPen, EURneffy 2 mg; Anapen; EpiPen "restanmäld" claim.
5. Apple's exact field labels ("Allergier och reaktioner", "Läkemedel", "Blodgrupp", "Nödkontakter" as screen labels) and the label of the lock-screen switch beyond "Visa på låsskärm och Nödsamtal"; no official Apple developer statement that no Medical ID API exists.
6. A 1177 poisoning page (not opened); official statement on self-stated blood type.

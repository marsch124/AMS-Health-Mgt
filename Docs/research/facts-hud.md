# Facts for the "Hud" part — checked 2026-12-02

Method: pages opened with WebFetch / WebSearch on 2026-12-02. Quotes are as returned by the fetch tool (a small model reads each page, so every quote is worth a final glance on the live page). "SEARCH-ONLY" = seen only in a search-result summary, page itself not opened.

## 1. SMHI: UV forecast for a lat/lon?
- Result: NOT found. SMHI's STRÅNG open API is for historical model data (previous day), not a forecast. SEARCH-ONLY (https://opendata.smhi.se/apidocs/strang was returned by search; direct fetch gave 404). Opened: https://www.smhi.se/data/solstralning/uv-stralning — no UV forecast or API mentioned; lists only old measurement files (Kiruna, Umeå, Borlänge, Norrköping, Lund) under "Öppna data", no licence stated. Opened: https://www.smhi.se/data/solstralning/solstralning — STRÅNG listed as open data, "Modellsystemet gör beräkningar av en rad strålningsparametrar vid markytan"; no API/licence text.
- https://www.smhi.se/kunskapsbanken/meteorologi/uv-stralning/bakgrund-till-uv-index: "Prognosvärdena av UV-index tas fram med hjälp av en modell" (meteorological data + current ozone measurements). SMHI's own UV-index page only links out to Finnish (FMI) and Danish (DMI) forecasts.
- Plain answer: no verified open, key-free SMHI endpoint for a UV-index forecast. The SMHI forecast API pages (opendata.smhi.se/apidocs/metfcst, /metfcst/pmp/parameters) returned 404, so whether any UV parameter exists there is NOT VERIFIED.

## 2. Open-Meteo
- Docs https://open-meteo.com/en/docs: forecast endpoint `/v1/forecast`; `uv_index_max` = "Daily maximum in UV Index starting from 0." "If daily weather variables are specified, parameter timezone is required." Base example on page: `https://api.open-meteo.com/v1/forecast?latitude=52.52&longitude=13.41&hourly=temperature_2m`.
- URL for Norrköping-area (built by me from the documented pattern; the page does not show this exact URL, I did not call it):
  `https://api.open-meteo.com/v1/forecast?latitude=58.59&longitude=16.18&daily=uv_index_max&timezone=Europe%2FStockholm`
- Terms https://open-meteo.com/en/terms: "You may only use the free API services for non-commercial purposes." Non-commercial includes private/non-profit apps "with no subscriptions or advertising". "The data obtained through the API is provided under the terms of the CC-BY 4.0 licence". Limits: "Less than 10'000 API calls per day, 5'000 per hour and 600 per minute."
- Licence https://open-meteo.com/en/licence: "API data are offered under Attribution 4.0 International (CC BY 4.0)". "You must give appropriate credit, provide a link to the licence, and indicate if changes were made." "You must include a link next to any location Open-Meteo data are displayed", example text: `<a href="https://open-meteo.com/">Weather data by Open-Meteo.com</a>`.

## 3. UV-index scale (SSM)
- https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/om-uv-stralning/fakta-om-uv-index/ :
  "Grön: 1-2" = "Låg"; "Gul: 3-5" = "Måttlig"; "Orange: 6-7" = "Hög"; "Röd: 8-10" = "Mycket hög"; "Lila: 11+" = "Extrem". Also: "ett dubbelt så stort UV-index betyder dubbelt så stor risk att bränna sig i solen." (The page starts at 1; 0 is not named there.)
- Protect from UV 3: https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/rad-och-rekommendationer/ : "Det finns goda skäl för de flesta att skydda sig i solen när UV-index är 3 eller högre." (Also on the older /uv-index/ page: "Det är viktigt för de flesta att skydda sig i solen när UV-index är 3 eller högre.")
- SMHI: Swedish midday UV "mellan 0 och 8"; summer usually 4–7, Nov–Feb below 2 (https://www.smhi.se/kunskapsbanken/meteorologi/uv-stralning/uv-index). SMHI page has no level words.

## 4. ABCDE (Swedish)
- NOT opened on a primary page. 1177 (https://www.1177.se/Uppsala-lan/Fakta-och-rad/Sjukdomar/Fodelsemarken-leverflackar/ and the national version) does NOT contain "ABCDE"; it lists warning signs instead ("De är oftast större än fem millimeter.", "Det växer eller ändrar form.", "Det ändrar färg eller blir flammigt.", "Det börjar klia eller blöda."). 1177 skin self-check page also has no ABCDE. cancerfonden.se page URL I guessed gave 404.
- SEARCH-ONLY (Cancercentrum PDF "Kontrollera födelsemärken enligt ABCDE", https://cancercentrum.se/download/18.4b2c14a019545e36ca7a82f/1740757608804/kontrollera-fodelsemarken-enligt-abcde.pdf; fetch gave 404): A Asymmetri, B Kant ("ojämn och oskarp kant mot omgivande hud"), C Färg ("flera färger, spräckligt, bruna och svarta nyanser"), D Diameter (<5 mm oftast friska, >5 mm ökad risk), E Evolution/förändring (ändrar storlek, färg, tjocklek eller börjar klia). The exact letter words are the search tool's wording — treat as unconfirmed until the PDF is read.

## 5. 1177 self-check and when to contact care
- https://www.1177.se/undersokning-behandling/undersokningar-och-provtagning/undersokningar-du-kan-gora-sjalv/sa-undersoker-du-huden-sjalv/ (last updated 2022-04-25): "Det är bra om du undersöker huden på det här sättet några gånger varje år." Higher risk: "Undersök huden oftare än några gånger om året." Look for: "Du har ett födelsemärke med ojämn färg eller form." / "Du har en fläck, knuta, knöl eller utväxt i huden som är ny eller som har börjat växa." / "Du har ett sår som inte läker inom tre veckor, eller som kommer tillbaka flera gånger på samma ställe." Contact vårdcentral if any applies; "så fort som möjligt" if it "blöder, som växer snabbt eller som växer på höjden". Risk rises from about age 40 (per https://www.1177.se/hudcancer fetch).
- https://www.1177.se/sjukdomar--besvar/hud-har-och-naglar/fodelsemarken-och-hudforandringar/fodelsemarken-leverflackar/ (updated 2022-06-16): contact vårdcentral if mole: "Det övergår till att bli ett sår." / "Det växer eller ändrar form." / "Det ändrar färg eller blir flammigt." / "Det börjar klia eller blöda."

## 6. Skin types (SSM)
https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/rad-och-rekommendationer/ :
1 "Personer med mycket ljus och ibland fräknig hud. Ofta rödhåriga eller blonda personer med blå eller gröna ögon."
2 "Personer med ljus hy som bränner sig lätt men som ibland kan bli bruna."
3 "Personer med ljus till ljusbrun hy som bränner sig ibland men lätt blir bruna."
4 "Personer med brunare hy som bränner sig sällan och lätt blir bruna."
5 "Personer med mycket mörk hud. Tål solen väl, bränner sig mycket sällan och blir väldigt bruna i solen."
6 "Personer med mycket mörk eller svart hud. Tål solen väl och bränner sig aldrig."
(Fitzpatrick not named on the page. Roman numerals not used; SSM writes "hudtyp 1–6".)

## 7. Sunscreen and period after opening
- SSM https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/rad-och-rekommendationer/skydda-dig-i-solen/ : "Använd solskyddsmedel med medelhög solskyddsfaktor (SPF 15–25) eller hög solskyddsfaktor (minst SPF 30)" (where clothing doesn't cover); "det flesta människor endast använder 20-50 procent av den rekommenderade mängden solskyddsmedel."; "man måste smörja in sig med mer solskyddsmedel efter några timmar beroende på till exempel bad och svettning."
- 1177 https://www.1177.se/Gavleborg/liv--halsa/sunda-vanor/sa-skyddar-du-dig-mot-solen/ (updated 2025-04-25): "Det är bäst att använda vattenfast solskyddsmedel med solskyddsfaktor 30 eller högre." "Använd mycket solskyddsmedel och massera in jämnt i huden." "Smörj varannan timme om du badar mycket." "Var inte i solen när den är som starkast, mellan klockan 11 och 15."
- Period after opening: NO official Swedish page opened. The Läkemedelsverket 2019 report PDF gave 404. SEARCH-ONLY: Läkemedelsverket reports say sunscreens fall under EU cosmetics regulation 1223/2009 (https://www.lakemedelsverket.se/4aeb26/globalassets/dokument/publikationer/kosmetika/solskyddsprodukter-tillsynsrapport-2019.pdf); Irish HPRA (https://www.hpra.ie/safety-information/how-we-monitor-safety/cosmetics/how-we-monitor-the-safety-of-cosmetic-products/using-sunscreen-safely): open-jar symbol with e.g. "12M" = safe 12 months after opening (not opened by me, search summary). Apotea says most sunscreens 12 months (retailer, not official). So a default of 12 is NOT verified from an official page; the app should read the number printed on the pack.

## 8. Sunburn / blisters
- https://www.1177.se/olyckor--skador/brannskador-och-koldskador/solskador-pa-huden/ (updated 2024-05-27): adults, contact vårdcentral: "Du har bränt dig i solen och fått blåsor i huden, och det skadade hudområdet är större än din hand." Child under "Om det är bråttom": "om ett barn har bränt sig i solen och fått blåsor i huden" and the area is "större än barnets hand" — contact vårdcentral or jouröppen mottagning at once (search wording: "Kontakta genast…"). Also contact if on prescription medicine that raises skin sensitivity and skin trouble.
- https://www.1177.se/solrad-barn : "Barn blir därför lättare brända av solen."; "att bränna sig flera gånger som barn ökar risken att få hudcancer senare i livet."; children under 1 year ideally not in direct sun.

## Surprises
- SSM warns against using UV index to plan sunbathing (https://www.stralsakerhetsmyndigheten.se/aktuellt/nyheter/2024/myndigheten-uppmanar-anvand-inte-uv-index-for-att-sola/ — title seen in search only).
- 1177 has no ABCDE page; SSM's 1–2/3–5/6–7/8–10/11+ bands start at 1, and the "protect from 3" sentence lives on a different SSM page than the scale.

## NOT VERIFIED
- Any SMHI UV-index forecast endpoint (SMHI metfcst/STRÅNG API pages returned 404).
- ABCDE exact words from a primary page (Cancercentrum PDF / Cancerfonden 404; search summary only).
- Official source for period-after-opening (default 12M) — only HPRA/retail via search.
- UV level word for index 0 ("Låg" assumed for 0–2 by SSM's own "1–2" band is NOT stated).
- Open-Meteo example URL not executed.
- Fitzpatrick naming and Roman numerals on SSM/1177.

## hud-facts.json proposal
```json
{
  "uvLevels": [
    {"from": 1, "to": 2, "word": "Låg", "advice": null},
    {"from": 3, "to": 5, "word": "Måttlig", "advice": "Det finns goda skäl för de flesta att skydda sig i solen när UV-index är 3 eller högre."},
    {"from": 6, "to": 7, "word": "Hög", "advice": null},
    {"from": 8, "to": 10, "word": "Mycket hög", "advice": null},
    {"from": 11, "to": null, "word": "Extrem", "advice": null}
  ],
  "protectFrom": 3,
  "strongFrom": 6,
  "abcde": [],
  "selfCheck": {
    "text": "Det är bra om du undersöker huden på det här sättet några gånger varje år. Kontakta en vårdcentral om du har ett födelsemärke med ojämn färg eller form, en ny eller växande fläck eller ett sår som inte läker inom tre veckor.",
    "source": "https://www.1177.se/undersokning-behandling/undersokningar-och-provtagning/undersokningar-du-kan-gora-sjalv/sa-undersoker-du-huden-sjalv/",
    "checked": "2026-12-02"
  },
  "skinTypes": [
    {"type": "1", "word": "Personer med mycket ljus och ibland fräknig hud. Ofta rödhåriga eller blonda personer med blå eller gröna ögon."},
    {"type": "2", "word": "Personer med ljus hy som bränner sig lätt men som ibland kan bli bruna."},
    {"type": "3", "word": "Personer med ljus till ljusbrun hy som bränner sig ibland men lätt blir bruna."},
    {"type": "4", "word": "Personer med brunare hy som bränner sig sällan och lätt blir bruna."},
    {"type": "5", "word": "Personer med mycket mörk hud. Tål solen väl, bränner sig mycket sällan och blir väldigt bruna i solen."},
    {"type": "6", "word": "Personer med mycket mörk eller svart hud. Tål solen väl och bränner sig aldrig."}
  ],
  "sunscreen": {
    "spfAdvice": "Använd solskyddsmedel med medelhög solskyddsfaktor (SPF 15–25) eller hög solskyddsfaktor (minst SPF 30)",
    "monthsAfterOpeningDefault": null
  },
  "uvSource": {
    "name": "Open-Meteo",
    "url": "https://api.open-meteo.com/v1/forecast?latitude=58.59&longitude=16.18&daily=uv_index_max&timezone=Europe%2FStockholm",
    "licence": "CC BY 4.0; free API only for non-commercial use",
    "attribution": "<a href=\"https://open-meteo.com/\">Weather data by Open-Meteo.com</a>"
  },
  "sources": [
    {"name": "SSM Fakta om UV-index", "url": "https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/om-uv-stralning/fakta-om-uv-index/", "checked": "2026-12-02"},
    {"name": "SSM Råd och rekommendationer", "url": "https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/rad-och-rekommendationer/", "checked": "2026-12-02"},
    {"name": "SSM Skydda dig i solen", "url": "https://www.stralsakerhetsmyndigheten.se/omraden/sol-och-solarier/rad-och-rekommendationer/skydda-dig-i-solen/", "checked": "2026-12-02"},
    {"name": "1177 Så undersöker du huden själv", "url": "https://www.1177.se/undersokning-behandling/undersokningar-och-provtagning/undersokningar-du-kan-gora-sjalv/sa-undersoker-du-huden-sjalv/", "checked": "2026-12-02"},
    {"name": "1177 Födelsemärken och hudförändringar", "url": "https://www.1177.se/sjukdomar--besvar/hud-har-och-naglar/fodelsemarken-och-hudforandringar/fodelsemarken-leverflackar/", "checked": "2026-12-02"},
    {"name": "1177 Solskador på huden", "url": "https://www.1177.se/olyckor--skador/brannskador-och-koldskador/solskador-pa-huden/", "checked": "2026-12-02"},
    {"name": "1177 Sol och värme", "url": "https://www.1177.se/Gavleborg/liv--halsa/sunda-vanor/sa-skyddar-du-dig-mot-solen/", "checked": "2026-12-02"},
    {"name": "Open-Meteo docs", "url": "https://open-meteo.com/en/docs", "checked": "2026-12-02"},
    {"name": "Open-Meteo terms", "url": "https://open-meteo.com/en/terms", "checked": "2026-12-02"},
    {"name": "Open-Meteo licence", "url": "https://open-meteo.com/en/licence", "checked": "2026-12-02"},
    {"name": "SMHI UV-index", "url": "https://www.smhi.se/kunskapsbanken/meteorologi/uv-stralning/uv-index", "checked": "2026-12-02"}
  ]
}
```
(abcde left empty and monthsAfterOpeningDefault null on purpose: not verified from a primary page.)

## Lead's additions (2026-12-02)
- ABCDE words and meanings taken from Regionala cancercentrum's PDF "Kontrollera födelsemärken enligt ABCDE" (updated 2023-06-09), read through a web search summary — the PDF itself did not open for the helper. D = larger than 5 mm (the Swedish source; others say 6 mm). NOT VERIFIED word for word.
- Open-jar months: no Swedish primary page. The app uses 12 as a default the person changes to what the tube's open-jar symbol says.
- No SMHI UV forecast API exists → Open-Meteo for every place, with its attribution on the card.

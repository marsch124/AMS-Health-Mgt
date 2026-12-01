# Facts for Tandvård (0.6) — every one read on the official page on 2026-11-30

The app's copy is `Core/Sources/HealthCore/Resources/tandvard-facts.json`. Nothing here came from memory; what a page did not print is listed under NOT VERIFIED and is not in the app.

| Fact | What the page prints (short) | Page | Page's own date |
|---|---|---|---|
| Allmänt tandvårdsbidrag, age bands | 600 kr/year from the year you turn 20 through 23; 300 kr/year from 24 through 65; 600 kr/year from the year you turn 67; turning 66 during 2026: 600 kr ("en tillfällig regel som gäller 2026") | forsakringskassan.se/privatperson/tandvard/tandvardsstod | 9 november 2026 |
| Renewal and saving | New allowance 1 July each year; may be saved to the next year and two used then (1177 says "upp till två år") | same; 1177 "Tandvård när du är över 19 år" | 2026-11-09; 2026-11-30 |
| Högkostnadsskydd | You pay the first 3 000 kr by reference prices; 50 % of costs above 3 000 kr and 85 % of costs above 15 000 kr are paid; counted on the lower of reference price and clinic price; twelve months in a row; the allowance is deducted first | forsakringskassan.se (same page) | 2026-11-09 |
| The period | Twelve months, then a new one; you may start a new one early; the start day cannot be changed afterwards | 1177 "Tandvård när du är över 19 år" (Östergötland) | 2026-11-30 |
| From the year you turn 67 | For certain treatments you pay 10 % of the reference price (or of the clinic's price when lower); examinations, X-rays and preventive care are not included | forsakringskassan.se; 1177 "Högkostnadsskydd för tandvård när du är 67 år eller äldre" | 2026-11-09; 2025-12-30 |
| Free dental care | Through the year you turn 19 | 1177 "Tandvård när du är över 19 år" | 2026-11-30 |
| Abonnemangstandvård (Frisktandvård) | A three-year fixed-price contract; the högkostnadsskydd does not cover what the contract includes; the allowance may be used as part payment | forsakringskassan.se; 1177 "Tandvård till fast pris" | 2026-11-09; 2024-05-20 |
| Reference prices | TLV sets them; current list from 1 January 2026; next list (HSLF-FS 2026:22) from 15 January 2027 | tlv.se/tandvard/referenspriser.html | 7 juli 2026 |
| Tandpriskollen | TLV's price comparison, linked from tlv.se/tandvard.html | tandpriskollen.se | none printed |
| Särskilt tandvårdsbidrag | 1 000 kr per half-year, 1 January and 1 July, cannot be saved — read, NOT shown in 0.6 (needs a listed illness) | forsakringskassan.se | 2026-11-09 |

## NOT VERIFIED — kept out of the app
- TLV's åtgärdskod ranges by group (no TLV page read printed them). The form only says "Skriv bara av det som står på kvittot."
- That Försäkringskassan shows a person's own balance and period when logged in (the page has only a "Logga in" link).
- Who starts the first period (neither page says it), and what a dental receipt must list.
- The allowance for someone turning 66 in 2027 or later (the 2026 rule is temporary): `TandvardRules.allowance` returns nothing and the page says "Appen har inget belopp för din ålder i år".
- Any 2027 amount. From 1 January 2027 the support card says the amounts were checked on 2026-11-30 and may have changed.

## Pages that did not exist (404 on 2026-11-30)
tlv.se/tandvard/tandvardsstodet.html and its sub-pages hogkostnadsskydd, referenspriser, allmant-tandvardsbidrag.

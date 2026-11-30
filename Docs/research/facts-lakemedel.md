# Facts for Hälsoärenden + Läkemedel (0.5) — checked 2026-11-30

Each line: fact — URL opened — checked 2026-11-30. Anything not opened on an official page is under NOT VERIFIED.

## A. Swedish medicine facts

1. Validity: "Ett recept är oftast giltigt i ett år men det kan även vara kortare tid." Check the period on the prescription. — https://www.1177.se/undersokning-behandling/behandling-med-lakemedel/att-fa-recept-och-att-kopa-lakemedel/nar-du-far-ett-recept/ — checked 2026-11-30
1b. Repeat withdrawals: new withdrawal on the same recept "först när det har gått två tredjedelar av den tid som läkemedlet beräknas räcka"; the pharmacy can print "listan på dina recept där det finns uttag kvar". Same page — checked 2026-11-30
1c. Läkemedelskollen shows "Hur länge ett recept på läkemedel är giltigt" and "Hur många uttag på läkemedel du har kvar" (descriptive text; exact column headings in the service itself NOT seen, it needs login). — https://www.1177.se/om-1177/nar-du-loggar-in-pa-1177.se/det-har-kan-du-gora-nar-du-loggat-in/fornya-recept-och-hall-koll-pa-dina-lakemedel/se-dina-lakemedel-och-recept/ — checked 2026-11-30
2. Own prescription list = "Läkemedelskollen", run by E-hälsomyndigheten; reached from 1177.se after login ("Se information om recept" under "Läkemedelstjänster"); login with e-legitimation (BankID or Freja+). Entry page = the 1177 URL in 1c. Also shows hämtade läkemedel, högkostnadsskydd, fullmakter. — checked 2026-11-30
3. FASS product page opens by NPL-id in the URL: https://fass.se/product/19581115000027 (Alvedon filmdragerad tablett 500 mg; opened, page shows name + package list with Vnr 488347, 097610, 097644, 097621, 120621). Also works (from search result list): https://www.fass.se/LIF/product?userType=2&nplId=19581115000027 (userType=2 = patient/allmänhet leaflet, userType=0 = Fass vy). Public view: https://fass.se/health/product/<nplId>. — checked 2026-11-30
3b. FASS search URL pattern: https://fass.se/search?query=alvedon (also /health/search?query=…). The page loads but its results are filled by JavaScript, so I could NOT see results via fetch; the pattern is listed by fass.se itself, working result list UNVERIFIED. Lookup by varunummer in URL: NOT VERIFIED (not seen as a URL pattern).
4. Janusmed interaktioner: https://janusmed.se/interaktioner. Produced "i samarbete mellan Klinisk farmakologi, Karolinska Universitetssjukhuset" and Region Stockholm's Hälso- och sjukvårdsförvaltning. Terms: https://janusmed.se/about/anvandarvillkor — interaktioner is "avsedd att användas av hälso- och sjukvårdspersonal i deras yrkesutövning"; laypeople may read it but "på eget ansvar", not medical advice; links to/from other sites do not mean endorsement; citations must name the source (section 7, 8, 15). So: linking is not forbidden, but it is a professional tool; show a disclaimer. — checked 2026-11-30
4b. Naturläkemedel/kosttillskott in Janusmed: janusmed.se/interaktioner page itself says nothing about it. A search result (not opened) says Janusmed interactions include some natural remedies/foods (johannesört, vitlök, ginkgo...). NOT VERIFIED on the official page.
5. NPL-id: unique ID of one medicinal product (name + form + strength) in Läkemedelsverket's NPL register; NPL-packid = one per package (search summary of eHälsomyndigheten/TLV PDFs, https://www.ehalsomyndigheten.se/globalassets/ehm/2_yrkesverksam/apotek/liiv/handbok-liiv-version-3.0.pdf — snippet only, PDF not read in full; FASS URL above confirms the NPL-id form is 14 digits). Varunummer (Vnr): Nordic 6-digit article number per package, "not a unique identifier on its own"; GTIN replaces it. Exact official one-liner NOT VERIFIED; FASS page confirms 6-digit Vnr per package. ATC: https://atcddd.fhi.no/atc/structure_and_principles/ — "five levels", maintained by the WHO Collaborating Centre for Drug Statistics Methodology, Oslo (site is atcddd.fhi.no; whocc.no redirects there per the centre) — checked 2026-11-30
6. Categories (plain Swedish words; Läkemedelsverket pages: https://www.lakemedelsverket.se/sv/handel-med-lakemedel/receptfri-handel-utanfor-apotek/receptfria-lakemedel-som-far-saljas/vaxtbaserade-lakemedel-traditionella-vaxtbaserade-lakemedel-naturlakemedel-och-vissa-utvartes-medel and https://www.lakemedelsverket.se/sv/tillstand-godkannande-och-kontroll/forsaljningstillstand/receptfrihet-for-lakemedel — bodies were not fully readable; wording below is from the search summaries of those pages):
   - receptbelagt läkemedel / receptfritt läkemedel: classified per package at approval.
   - växtbaserat läkemedel (VBL): follows the receptfria rules.
   - traditionellt växtbaserat läkemedel (TVBL): based on traditional use (30 years, 15 in EU).
   - naturläkemedel: not plant-based (animal, bacteria, minerals, salts); package says "Naturläkemedel".
   - kosttillskott: a food, Livsmedelsverket's area; page exists: https://www.livsmedelsverket.se/livsmedel-och-innehall/kosttillskott (title seen; the definition text was not read) — checked 2026-11-30
   - NEW from 1 Jan 2027: receptfria läkemedel "med krav på särskild rådgivning" (only at apotek) — https://www.lakemedelsverket.se/sv/tillstand-godkannande-och-kontroll/forsaljningstillstand/receptfrihet-for-lakemedel/receptfria-lakemedel-med-krav-pa-sarskild-radgivning (from search summary; page not opened).
7. Medicine list advice: page "Tips om läkemedel inför läkarbesök" — "Ta alltid med dig din läkemedelslista till läkarbesöket." Offers a fillable list; mentions several lists if several vårdgivare. — https://www.1177.se/Gavleborg/undersokning-behandling/behandling-med-lakemedel/rad-om-lakemedel/tips-om-lakemedel-infor-lakarbesok/ — checked 2026-11-30. (Search summary of another 1177 page: list should also hold receptfria läkemedel, naturläkemedel, vitaminer, dose, why, allergies — page not opened.)
8. Giftinformationscentralen: urgent = "Ring genast 112 och begär Giftinformationscentralen"; less urgent, round the clock = 010-456 67 00 (printed so on the 1177 page); general/preventive questions daytime only. — https://www.1177.se/olyckor--skador/akuta-rad---forsta-hjalpen/forgiftning/ — checked 2026-11-30. 1177 phone advice = "1177", "Du kan ringa dygnet runt" — https://www.1177.se/om-1177/nar-du-ringer-1177/ — checked 2026-11-30. (Other 1177 pages print 010-456 6700 — same number.)

3c. VERIFIED by the lead in a real browser 2026-11-30: https://fass.se/search?query=alvedon opens "Resultat → FASS Patient" with the heading "Sökresultat för ‘alvedon’" and the products listed (Alvedon, Alvedon forte, Alvedon Novum, Alvedon Comp). The search link by NAME may be used in the app.

## NOT VERIFIED
- Exact column headings in Läkemedelskollen ("Giltigt till", "Uttag kvar") — behind login.
- Working FASS search result list by query (JS-rendered); FASS lookup by varunummer.
- Janusmed naturläkemedel/kosttillskott public page.
- Official one-line definitions of NPL-id and varunummer on Läkemedelsverket/FASS (only secondary snippets).
- Läkemedelsverket category definitions word for word (page bodies not returned by the fetch tool).
- Livsmedelsverket kosttillskott definition text.
- whocc.no itself (atcddd.fhi.no was opened instead).

## B. Hand-off of a next step to the owner's task app
A next step can be sent as plain text with the address `amspara://capture?text=<percent-encoded words>&target=inbox` (the task app registers that address; nothing else is needed). Never open that address in a test: it opens the real task app.

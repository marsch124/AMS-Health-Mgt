# Lane rules for 0.10 — Kostnader + läkarsammanfattningen (read after LANE-RULES.md, -05, -06, -07, -081, -09, which still hold in full)

**Mac first** (the owner's pick): the Mac page and Mac sheets are what he looks at; the iPhone must work but gets no extras.
Colour: `Modules.module("kostnader")` (5E4FB5 day / B9AEFA night, "blåviolett" since 1.6.1; before 6B5B4B / D9CDBF, "gråbrun"). No teal. Red = overdue only. Amber (`Look.missing`,
`MissingChip`) = "something is missing" only. The main button is always full colour. Every edit sheet has Avbryt + Spara, Escape = Avbryt.

## What 0.10 is
1. **Kostnader** becomes a real part (band no longer pale). It collects every cost the app already knows — visits (`TimelineEntry.cost`),
   vaccine doses (`VaccineDose.cost`, only when no vaccination visit the same day already carries a cost), and the NEW list `payments`
   (`Payment`: pharmacy purchases and other costs without a visit) — and shows the two Swedish high-cost protections, **ungefär**, with source:
   - **Högkostnadsskydd för öppenvård**: 1 450 kr per 12 months (Region Östergötland 2026), period starts at the first counting payment.
   - **Högkostnadsskydd för läkemedel**: 3 800 kr per 12 months from the first counting purchase.
   - Which visits count: by default **Läkarbesök** and **Fysioterapi** (`kostnader-facts.json` → `countingKinds`); a visit can say
     otherwise with its new field `ceiling` ("" = by kind, "ja", "nej") — e.g. a private doctor without region agreement = "nej".
     Vaccinations, health checks, missed visits never count by default (facts file says why, with the source).
   - Pharmacy purchases (`Payment.kind == "apotek"`) count toward the medicine ceiling unless `counts == "nej"`.
2. **The doctor's one-page summary** ("Visa på mottagningen" + "Skriv ut") now follows the order a GP reads:
   Aktuella besvär (ongoing cases with ICD-10 and "angivet av läkare" / "egen anteckning") → Läkemedel just nu (+ "Tagit X av Y gånger
   de senaste 14 dagarna" where intakes exist) → Överkänslighet → Blodprov (last three per test, trend) → Sedan förra läkarbesöket →
   Mina frågor (open questions of ongoing cases) → Vaccinationer. Date and source on every line. Sections have a `key`.
3. **Skriv ut ärendet**: a case folder in Hälsoärenden prints as A4 / shares as PDF (case, visits, questions, steps, medicines, diary).

## Data format 7 (fixed — never add another stored field)
- `Payment` (list `data.payments`, id prefix "pay"): `day`, `kind` ("apotek" | "annat"), `amount: Double?`, `what` (as written, e.g.
  "Omeprazol 20 mg, 56 st"), `medicineIDs`, `counts` ("" = by kind, "ja", "nej"), `place` (pharmacy, as written), `note`, `paperIDs`.
- `TimelineEntry.ceiling` ("" | "ja" | "nej").

## Core API (Core/Sources/HealthCore/Kostnader.swift) — use it, never re-invent it
- `CostCategory.all` (key, word, symbol): vard, tandvard, kroppsvard, sinne, vaccin, lakemedel, annat.
- `CostItem` (id, personID, day, category, title, who, amount, counter: `CeilingKind?` (.vard / .lakemedel), source: .visit/.dose/.payment, recordID, paperCount).
- `KostnaderRules`: `items(_:person:today:)` (done costs only, newest first), `total(_:)`, `last12Months(_:today:)`,
  `years(_:)` → `[CostYear]` (year, total, per category `[(CostCategory, Double)]`, count, `heading`),
  `periods(_:kind:)` → `[CeilingPeriod]`, `current(_:kind:today:)` → `CeilingPeriod?`, `ceilingLine(_:kind:today:)` (one sentence),
  `counts(visit:)`, `counts(payment:)`, `canSave(_ payment:)`, `figure(_:person:today:)` (band figure).
- `CeilingPeriod`: start, end, paid, ceiling, left, reachedDay, isFree(on:), `progress` 0…1.
- `KostnaderFacts.shared` (`outpatient`, `medicines`, `countingKinds`, `facts` with url/sourceName/pageDate/checked, `checked`).
- `Summary.build` sections carry `key`: "besvar", "lakemedel", "overkanslighet", "blodprov", "andrat", "fragor", "vaccin".

## Words (fixed)
"Kostnader", "kr senaste 12 månaderna", "kvar till frikort", "Högkostnadsskydd, vård", "Högkostnadsskydd, läkemedel", "ungefär",
"Nytt apoteksköp", "Ny kostnad", "Räknas mot högkostnadsskyddet" (switch: Enligt typ / Ja / Nej), "Frikort till …", "Ingen period pågår",
"Skriv ut ärendet", "Sedan förra läkarbesöket", "Mina frågor", "Aktuella besvär". A line leaving a list is "Ta bort".
The app shows records and published sources; it never says a cost "will be refunded", never promises a frikort — "ungefär" and
"Regionen räknar det som gäller" stand next to every ceiling figure.

## Lanes
**"sida" (Sonnet, own worktree)** — `App/Sources/KostnaderScreen.swift` (+ `KostnaderForms.swift`), the same look as Tandvård/Sinne:
1. Tiles: "kr senaste 12 månaderna" (`kostnader-tile-12m`), "kvar till frikort, vård" (`kostnader-tile-vard`),
   "kvar till frikort, läkemedel" (`kostnader-tile-lakemedel`). "Vi två": one block per person ("… · Erik").
2. Main button "Nytt apoteksköp" (⌘N, `kostnader-new-payment`) + SmallButton "Ny kostnad".
3. Card "Högkostnadsskydd, vård — ungefär": one line `ceilingLine`, a slim bar in the part colour (paid / ceiling), period days,
   "Regionen räknar det som gäller" + source link. Same card for läkemedel. Side column on the Mac from 880 pt (`MacColumns`).
4. Card "År för år": one row per `CostYear` ("2026 · 14 kostnader · 6 420 kr") with per-category amounts in columns on the Mac.
5. Card "Alla kostnader": columns Datum · Vad (who in grey under) · Typ (category word + symbol) · Räknas (mark "Räknas" or —) · Belopp · gem.
   Filter chips per category. A tap on a visit row opens the visit (existing Tidslinje detail); a payment row opens "Ändra apoteksköp".
6. Card "Så fungerar skydden" (facts with sources, small grey "Kontrollerat 2026-12-01").
Sheets: `PaymentForm(existing:personID:)` (Dag = calendar picker, Typ, Belopp kr with decimal comma, Vad, Apotek, Läkemedel (pick from the
list, optional), Räknas mot högkostnadsskyddet, Anteckning, papers), red "Ta bort köpet" with undo for an existing one.
In the visit edit sheet (TidslinjeEditView) add the row "Räknas mot högkostnadsskyddet" (Enligt typ / Ja / Nej) — only when cost > 0.
Picture keys: `-show:kostnadPayment|kostnadPaymentEdit`. One screen test `KostnaderUITests` (opens page, opens + cancels the sheet).

**"texter" (Sonnet)** — Guide.swift: What's new 0.10 (extensive, every new/changed thing), How it works for Kostnader + the new summary
order + Skriv ut ärendet, Signs in this app (the new "Räknas" mark), SPEC.md sections, `Docs/what-to-test/0.10.txt` + `0.10.mac.txt`
(Mac note never mentions the iPhone and the other way round). Swedish, invented values only (Erik / Maria).

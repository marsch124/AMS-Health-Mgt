# Lane rules for 0.11 — Kvitto (read after LANE-RULES.md, -05, -06, -07, -081, -09, -10, which still hold in full)

**Mac first** (the owner's pick): the Mac sheets are what he looks at; the iPhone must work but gets no extras beyond the camera.
Colour: `Modules.module("kostnader")`. No teal. Amber (`Look.missing`) = "something is missing" ONLY. Main button always full colour.
Every edit sheet: Avbryt + Spara, Escape = Avbryt. Swedish words. Invented values only (Erik / Maria). SF Symbols, symbol + word on every button.

## What 0.11 is (his 14 picks, 1 Dec 2026)
A receipt photo fills in a purchase. Reading: on the device first (Vision → `ReceiptParser.parse`), Claude only when the device is unsure
(`!reading.sure`) AND a key is on the device AND reading is on — cost ~0,50 kr. Only a masked picture is sent (`ImportPages.recognize`
+ `blackOut`). Nothing read is saved before Spara. The photo is filed untouched in Dokument (Paper kind "kvitto").
1 Apple's paper scanner (iPhone, `VNDocumentCameraViewController`, already used in ImportTray) · 2 Kvitto on the Mac: drop a photo/PDF,
"Välj fil", "Ta bild med iPhone" (Continuity Camera: `ImportFromDevicesCommands()` in the app's commands + `.importsItemProviders`) ·
3 Digital receipts from Mail: the app opens PDFs and pictures ("Öppna i …" / share sheet → document types in project.yml) and asks
"Kvitto eller dokument?" · 4 Several receipts in one go (scan of N pages / N files = N receipts, a queue "Kvitto 1 av 4") ·
5 Read on the device first · 6 Fill day, pharmacy, rows, each row matched to Läkemedel (`KvittoRules.draft`) · 7 Rows split
Recept / Receptfritt — only recept rows count (`KvittoRules.countedAmount`, already in `KostnaderRules.items`) · 8 Compare with the
pharmacy's printed running total (`KvittoRules.appTotal` + `pharmacyCheck`) · 9 Every read value carries the mark `Mark.fromReceipt`
"Från kvittot"; a tap on it shows a highlight box on the photo at its spot (`Payment.spots`, origin top-left) · 10 Photo named
`KvittoRules.fileTitle` · 11 "uttag kvar" minus one per prescription row (`KvittoRules.withdrawals`, then set `withdrawalsTaken`) ·
12 "Det här kvittot finns redan" (`KvittoRules.duplicate`) with "Hoppa över" / "Spara ändå" · 13 Kvitto on visits (fee) and dental
work (Pris / Referenspris / Ersättning) · 14 "Kvitton för ersättning": one PDF (list + every receipt) for an insurer or friskvårdsbidrag.

## Data format 8 (fixed — never add another stored field)
`Payment` + `lines: [PaymentLine]` (id, text, amount, type "recept"|"handkop"|"", medicineID), `pharmacyTotal: Double?`,
`readBy` (""|"enheten"|"claude"), `spots: [String: ReadSpot]` ("day","place","total"→ saved as "amount","pharmacyTotal","line:<id>"),
`withdrawalsTaken: [String]`. `CostItem.counted` / `countingAmount`. Visits keep receipts in `TimelineEntry.receiptIDs`; dental work in `paperIDs`.

## Core API (Core/Sources/HealthCore/Kvitto.swift) — use it, never re-invent it
`ReceiptReading` (day, place, total, pharmacyTotal, lines, kind, price, referencePrice, support, spots, readBy, sure, prescriptionSum),
`ReceiptParser.parse([TextBox])` (Vision boxes, origin bottom-left in, spots top-left out), `ReceiptParser.amount(in:)`, `.day(in:)`,
`KvittoRules`: fromReceipt, prescriptionSum, countedAmount, matchMedicine, matchLines, duplicate(of:in:), duplicateLine, fileTitle,
appTotal(on:items:), pharmacyCheck(printed:app:), withdrawals(for:medicines:), draft(from:person:medicines:paperIDs:).
`ReimbursementRules`: items(_:person:from:to:categories:), paperIDs(of:in:), heading, missingReceipts. `ReceiptPrompt` (system, ask,
schema) + `ReceiptReply.parse(text)` for Claude (same `output_config.format` json_schema call as `ReadingClient.makeRequest`).

## Shared App pieces (App/Sources/KvittoReader.swift) — signatures FIXED, lane "kvitto" fills the bodies
`KvittoReader.read(_ bytes:, allowClaude:) async -> Outcome(reading, note, image)` · `KvittoReader.file(_:ext:reading:person:store:) -> paperID?`
· `KvittoPickButton(module:word:id:onPicked: ([(bytes, ext)]) -> Void)`.

## Lanes (Sonnet, each in its own worktree; report once, at most 15 lines)
**"kvitto"** — KvittoReader bodies + `ReadingClient.readReceipt(jpeg:)` (log the cost the way ImportEngine logs a paper), the pick button
(iPhone: Skanna kvitto / Välj bild / Välj fil; Mac: Välj fil / Ta bild med iPhone), `KvittoReview` sheet (queue, photo with highlight,
fields with the mark, rows with Recept/Receptfritt + Läkemedel picker, pharmacy check line, duplicate line, Avbryt / Spara (all)),
Kostnader page: main button pair "Nytt apoteksköp" + "Läs kvitto" (`kostnader-read-receipt`), drop of files on the page = Läs kvitto,
PaymentForm: a "Läs kvitto" row at the top that fills the form + shows read rows/marks for a read purchase; open-in (project.yml document
types, `.onOpenURL` → "Kvitto eller dokument?"). Picture keys `-show:kvittoReview` (with an invented sample receipt picture drawn in code).
One screen test `KvittoUITests` (open page → Läs kvitto button exists; open + cancel the review with the picture key).
**"ersattning"** — "Läs kvitto" (`KvittoPickButton`) in the visit edit sheet (TidslinjeEditView: fills Kostnad, files into receiptIDs)
and in Ny/Ändra åtgärd (TandvardForms: fills Pris / Referenspris / Ersättning, files into paperIDs), each filled field with the mark;
sheet `ReimbursementView` "Kvitton för ersättning" (person, Från/Till calendar days, category chips, list with the missing-receipt rows
marked amber "Kvitto saknas", "Skapa PDF" → `ReimbursementPDF.make` A4: heading + table + each receipt on its own page, then share /
print like SummaryPDF), opened from a SmallButton "Kvitton för ersättning" (`kostnader-reimbursement`) on the Kostnader page placed
BELOW the two main buttons (the other lane owns the main buttons). Picture key `-show:reimbursement`. Screen test: open + cancel.

**"texter"** (after the two) — What's new 0.11 (extensive), How it works Kostnader (Läs kvitto, Kvitton för ersättning), Signs
("Från kvittot"), SPEC.md, `Docs/what-to-test/0.11.txt` + `0.11.mac.txt`.

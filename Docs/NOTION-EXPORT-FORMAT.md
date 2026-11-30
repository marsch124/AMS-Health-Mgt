# The Notion export file

The owner's old health notes live in Notion. A helper reads them once and writes ONE file, `notion-export.json`, plus the attached files, into a folder in the owner's own iCloud papers folder (never into this repository). The app then reads that file (Settings › Importera från Notion). This is the format both sides keep to. Every key may be missing; text is UTF-8; days are "YYYY-MM-DD".

```json
{
  "format": 1,
  "exportedAt": "2026-11-30T10:00:00Z",
  "people": { "P1": "the first person's name", "P2": "the second person's name" },
  "aliases": { "P1B": "P1" },
  "visits": [ {
      "notionID": "page id", "url": "https://…", "title": "Rubrik", "user": "P1",
      "date": "2022-06-30", "endDate": "", "types": ["Vaccine"], "status": "Done",
      "description": "Description: Performed Treatment", "contact": "Contact", "sek": 650,
      "body": "the page's own text, as plain text or Markdown",
      "conditionIDs": ["notionID of an Injury Disease Condition"], "medicineIDs": ["notionID of a Prescribed Treatment"],
      "files": [ { "name": "kvitto.pdf", "path": "files/<notionID>/kvitto.pdf", "kind": "file" } ]
  } ],
  "conditions": [ { "notionID": "", "url": "", "name": "", "user": "P1", "types": ["Ryggskott"], "start": "", "end": "", "status": "Mild - Treatment successful",
      "description": "", "consequences": "", "body": "", "files": [] } ],
  "medicines": [ { "notionID": "", "url": "", "name": "", "user": "P1", "substance": "", "tradeName": "", "format": "Pill", "package": "", "dosage": "", "instructions": "",
      "area": "Allergy", "inUse": true, "start": "", "end": "", "efficiency": "", "body": "", "conditionIDs": [], "visitIDs": [], "files": [] } ],
  "ownCare": [ { "notionID": "", "title": "", "user": "", "date": "", "types": ["Vila"], "dosage": ["M = Morning"], "conditionIDs": [] } ],
  "pages": [ { "notionID": "", "url": "", "title": "Tänder", "path": "Friskvård / Tänder", "user": "", "body": "", "files": [] } ]
}
```

- `types` on a visit are the Notion options: Ansiktsbehandling, Kina-terapi, Kiropraktor - std, Massage, Samtal Coaching Terapi, Hälsokontroll, Blodprov, Vaccine, Dentist, Läkarbesök - Doctors appointment, Fystest, Web meeting.
- `files[].kind` is "file" (Files/ Pictures, Documentation, Image) or "receipt" (Kvitton). `path` is relative to the folder the JSON file is in.
- `user`: one of the short names in `people`, or one of the `aliases` (another short name for the same person). Empty = both.
- A visit with a date after the day of import is a PLANNED one ("planerad av mig").

## How the app maps it
- Every visit becomes a timeline entry (id `notion_<notionID>`), so a second import changes nothing that was not changed in Notion.
- A visit of type Vaccine ALSO becomes a vaccine dose: product, dose number ("1 (3)" = dose 1 of 3, "#03" = dose 3) and what it protects against are read from the title and body by plain rules; what cannot be read is left empty and the dose is listed under "att göra klart". Future date = planned.
- Conditions, medicines and own care become their records. Free pages become papers of kind "anteckning" with the page text as a text file.
- Everything gets the label "Skrivet av mig" with the origin word "Notion". Attached files become papers linked to their record; receipts are linked as receipts and `sek` becomes the cost.

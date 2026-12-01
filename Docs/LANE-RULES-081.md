# Lane rules for 0.8.1 — rich notes + "Enter never saves" (read after LANE-RULES.md, -05, -06, -07, which still hold)

Owner's words (1 Dec 2026): "Rich text in Notes, such as Sinne. Enter shall not save." His picks: ALL note fields in every part;
bold + italic, underline + strike-through, bullet lists, headings, and **action lines that can be sent to PARAGON**; on the Mac
⌘Return saves, Enter makes a new line (in a one-line box Enter does nothing), Escape = Avbryt.

## Storage — no new stored field, data format stays 5
A note stays ONE `String` in the field it already lives in. Rich notes are written in a small line-based marking, parsed and
written ONLY by `RichNote` in `Core/Sources/HealthCore/RichNote.swift`:
- a line `# Rubrik` = heading; `- text` = bullet; `- [ ] text` = action (not sent); `- [x] text` = action already put in PARAGON; anything else = plain line.
- inside a line: `**bold**`, `*italic*`, `++underline++`, `~~strike~~`; they may nest; a literal `*`, `+`, `~`, `\` or a line-start `#`/`-` typed by the person is written with a backslash before it.
- An old plain note (no marks) must read back exactly as it was typed, and writing an untouched note back must give the same string.
API (keep these names):
`RichNote.parse(_ text: String) -> [RichNote.Line]` (`Line(kind: .plain/.heading/.bullet/.action/.actionSent, runs: [Run(text, bold, italic, underline, strike)])`),
`RichNote.text(_ lines: [Line]) -> String`, `RichNote.plain(_ text: String) -> String` (no marks; bullets as "• ", actions as "☐ "/"☑ "; for PDFs, search, exports, one-line previews, notifications),
`RichNote.actions(_ text: String) -> [(index: Int, text: String, sent: Bool)]`, `RichNote.markSent(_ text: String, line: Int) -> String`,
`RichNote.paragonURL(_ actionText: String, context: String) -> URL?` (same form as `ArendenRules`' existing `amspara://capture?text=…&target=inbox`; never edit PARAGON).

## Shared screen pieces (App/Sources/RichNotes.swift) — built by the editor lane, USED by every other lane
- `RichNoteEditor(text: Binding<String>, module: Module, minLines: Int = 3, id: String)` — the box you type in. WYSIWYG (no marks visible). Above the box one compact row of buttons, each SF Symbol + word or a symbol everyone knows with an accessibility label and help text: Fet (bold) ⌘B, Kursiv (italic) ⌘I, Understruken ⌘U, Genomstruken, Rubrik, Punktlista, Åtgärd. Enter = new line; after a bullet or action line Enter starts the next one, Enter on an empty bullet ends the list.
- Under EVERY note box a grey footnote says the keys (owner, 1 Dec: "Include a note in each Note field that cmd Enter is Save, enter is new line, Esc is cancel etc. Gray font") — built INTO `RichNoteEditor` so no lane can forget it. Mac: "⌘Retur sparar · Retur ger ny rad · Esc avbryter · ⌘B fet · ⌘I kursiv · ⌘U understruken". iPhone (no keys there): "Retur ger ny rad. Spara med knappen Spara." Font `.footnote`, `.secondary`.
- `RichNoteView(text: String, module: Module, context: String = "", onChange: ((String) -> Void)? = nil)` — shows a stored note: heading lines larger and bold, bullets, action lines with a ring and a small button "Lägg i PARAGON" (only when `onChange` is given; it opens `RichNote.paragonURL` and then calls `onChange(RichNote.markSent(…))`); a sent action shows the mark "Lagd i PARAGON" (a new sign: say so in your report).
- `RichNoteRow(_ label: String, text:, module:, id:)` — the form row: label + editor, Mac and iPhone (replaces `TypingRow` + many-line `TextField` and `SinneTextRow`).
- `.saveKey(_ action:, disabled:)` / the pattern the editor lane documents at the top of RichNotes.swift for "⌘Return = Spara, Enter never saves".

## Rules for every lane
- Every many-line text box (`TextField(…, axis: .vertical)`, `TextEditor`) for a NOTE-like field becomes `RichNoteRow`/`RichNoteEditor`; every place that SHOWS such a field becomes `RichNoteView` (full note) or `RichNote.plain(…)` (one line, table cell, PDF, export, search text, notification, change log).
- Not rich: names, titles, doses "as written", amounts, codes, places, one-line boxes. If unsure, keep it plain and list it in your report.
- Enter never saves anywhere: no `.keyboardShortcut(.defaultAction)` on Spara, no `.onSubmit { save() }`; Spara gets ⌘Return. Escape = Avbryt stays.
- Keep every accessibility identifier and init signature. Swedish UI words. No advice, no verdict. Sign rule: one mark = one meaning.
- Do not touch: Guide/What's new texts, SPEC.md, versions, project.yml, other lanes' files, the main folder, his installed app, existing simulators, Mac appearance settings. No UI test runs unless your brief says so.
- Build and test in your own worktree as LANE-RULES-07 says; commit on your branch; message ends with `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`; do not push.
- Report ≤ 20 lines: files, each field changed (part › sheet › field), each display site changed, what you left plain and why, exact new Swedish words, build/test results, commit hash.

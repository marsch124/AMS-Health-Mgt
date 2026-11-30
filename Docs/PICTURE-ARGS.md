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

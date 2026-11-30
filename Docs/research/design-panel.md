# AMS Health Mgt — design panel

Research and look proposal for the first build. Written 30 Nov 2026.
All people, names and values in this file are invented ("Erik", "Maria").

How to read the status words:
- **looked up** = read on the web today, link beside it.
- **checked here** = tested on the build Mac today (macOS 26.6.2, Xcode 27.2, iOS 27.0 simulator runtime).
- **not checked** = from memory or from a single unconfirmed forum post; verify before relying on it.

---

## 1. What is current

### 1.1 Versions (looked up on Apple's release page, 30 Nov 2026)

| Thing | Current public version | Date | In beta |
|---|---|---|---|
| iOS | 27.2.1 (24B156) | 9 Nov 2026 | 27.3 beta 2 (19 Nov) |
| iPadOS | 27.2.1 (24B156) | 9 Nov 2026 | 27.3 beta 2 (19 Nov) |
| macOS | 27.2.1 "Golden Gate" (26B131) | 9 Nov 2026 | 27.3 beta 2 (16 Nov) |
| Xcode | 27.2 (27B52) | 29 Oct 2026 | 27.3 beta 2 (16 Nov) |

Source: https://developer.apple.com/news/releases/ — iOS 27 and Xcode 27 first shipped in mid-September 2026.
Xcode 27 needs macOS 26.6 or later and an Apple-silicon Mac (looked up, secondary source: https://dev.classmethod.jp/en/articles/xcode-27-ios-27-beta-release-notes/).

**Checked here:** the build Mac runs **macOS 26.6.2**, Xcode 27.2 (27B52), with iOS 26.5 and iOS 27.0 simulators.
Consequence: set the lowest supported system to **iOS 26 / iPadOS 26 / macOS 26**, built with the 27 SDK. A macOS 27-only app would not open on the build Mac.

### 1.2 Design language (looked up)

- **Liquid Glass** arrived with the 26 systems (2025) and is still the language in 27. Glass is for bars, controls and sheets; content sits on a plain layer below.
- **New in 27:** a system-wide slider from "clear" to "tinted"; glass blurs busy content better; darker edges; a uniform toolbar appears when content scrolls under floating bars. Existing apps get most of this without a rebuild. https://www.macrumors.com/2026/06/10/how-liquid-glass-is-changing-in-ios-27/
- **macOS 27:** sidebars run to the window edge, **sidebar icons have colour again**, one uniform toolbar, new window corner radius. https://www.cultofmac.com/news/liquid-glass-changes-ios-27-macos-27
- **Apple's colour rule for glass:** glass has no colour of its own; "use color sparingly in Liquid Glass"; brand colour belongs in the content layer; custom colours need light, dark and increased-contrast variants. https://developer.apple.com/design/human-interface-guidelines/color
- **What it means for us:** module colours go on tiles, headings, marks and the one main button (content layer). Toolbars and tab bars stay plain glass. The main button is filled with the module colour (Apple's tinted prominent glass style, or the standard filled style if that proves more reliable to tap), so it is full colour and still Apple-like.
- **App icons:** Icon Composer builds icons from layers of glass; a flat background plus one white symbol layer is the simplest valid form (same source as above).
- **SwiftUI 27:** "reorder content across lists and grids" is built in — drag-to-arrange tiles needs no custom code. https://developer.apple.com/wwdc26/guides/ios/

### 1.3 Apple technologies, one line each

| Technology | What it is | Lowest system | Suits this app? |
|---|---|---|---|
| **HealthKit Medications API** | Read the medicines and dose events a person keeps in Apple Health (`HKUserAnnotatedMedication`, `HKMedicationDoseEvent`); permission is per medicine. | iOS 26 | **Yes, read only** — for "medicines I typed into Health myself". An Apple engineer wrote there are **no updates for it in iOS 27**. Writing medicines into Health: not confirmed anywhere (not checked) — keep our own list. https://developer.apple.com/forums/thread/833045 · https://developer.apple.com/videos/play/wwdc2025/321/ |
| **HealthKit, new in 27** | Workout zones, swim water temperature (Apple's update page, per search). | iOS 27 | No use here. https://developer.apple.com/documentation/updates/healthkit |
| **Health permission sheet in 27** | Developers report a new second step: "Past 30 days and future data" or "All recorded data". Not confirmed by Apple. | iOS 27 | **Matters.** Our 10-year import needs "All recorded data"; say so in words before the sheet, and show a plain line if history looks short. https://developer.apple.com/forums/thread/842499 |
| **Clinical records (Health Records)** | Hospital records inside Apple Health (`HKClinicalRecord`). | iOS 12 | **No.** Apple's institution list covers the United States, Canada and the United Kingdom only; no source lists Sweden. Documents from 1177 stay our way in. https://institutions.healthrecords.apple.com |
| **HealthKit on iPad** | iPad has its own Health store. | iPadOS 17 (per WWDC24 transcript, not re-checked) | Yes. |
| **HealthKit on Mac** | The framework exists, but the Mac has no health store; `isHealthDataAvailable()` is false. | — | **No direct reading.** The Mac gets measurements through our own iCloud sync from the iPhone, as the brief says. https://developer.apple.com/forums/thread/798780 |
| **Apple's own new Health app** | iOS 27.3 (expected December) adds "Insights" and "Longevity" tabs, a "Health Age", uploaded lab results, a US lab panel. Needs an Apple-Intelligence iPhone. Languages listed do not include Swedish. It was pulled from 27.2 after a backlash. | iOS 27.3 | **Competitor to learn from, not to copy.** Our Longevity must win on Swedish labs, units and sources. https://www.macrumors.com/2026/11/03/ios-27-3-health-app/ |
| **Lock Screen widgets** | Small widgets beside the clock (WidgetKit accessory sizes). In 27, widgets can be customised through App Intents; extra-large widgets on iPhone. | iOS 16 | **Yes** — the emergency card and a neutral "Idag" widget. A widget shows its text on a locked phone unless the person turned off "Allow access when locked" or the widget asks for data protection. Tapping a widget still asks for Face ID before the app opens (not re-checked), so **the card's content must be in the widget itself**. https://www.macstories.net/stories/ios-and-ipados-27-review/3/ · https://developer.apple.com/forums/thread/741465 |
| **App Intents / Shortcuts / Siri** | Actions an app offers to Siri, Shortcuts, widgets, Spotlight. New in 27: App Schemas (Siri understands app content without fixed phrases), View Annotations, a testing framework. | iOS 16; schemas iOS 27 | **Yes, narrowly:** "Markera som tagen", "Visa nödkort", "Lägg till dokument". Do **not** hand health records to the Spotlight index. Swedish support of the new schemas: not checked. https://developer.apple.com/wwdc26/guides/ios/ |
| **Live Activities** | A live strip on the Lock Screen and Dynamic Island. In 27: also in landscape; can be scheduled to start at a time. | iOS 16.1 | **Not for 0.1.** The Lock Screen must never name a medicine or illness; a neutral "Besök 14:30" countdown is the only fit, later. https://developer.apple.com/videos/play/wwdc2026/223/ |
| **AlarmKit** | Real alarms from an app that ring through silent mode and every Focus. | iOS 26, iPadOS 26 (Mac only through Catalyst) | **Yes, for time-critical medicines only**, with the neutral text "Dags för din tablett". Forum reports of late alarms on locked phones — test on a real iPhone. https://developer.apple.com/documentation/alarmkit · https://developer.apple.com/forums/thread/825427 |
| **Journaling Suggestions** | A system picker that offers moments (walks, photos, State of Mind) to write about. Works on iPhone, syncs to iPad; ignored on Mac. | iOS 17.2 (not re-checked) | **Later, optional** for the Mind journal. https://developer.apple.com/documentation/journalingsuggestions |
| **State of Mind** | Mood entries in Apple Health (`HKStateOfMind`). | iOS 18 | **Yes, read only** — show moods already logged in Health beside our own one-tap mood. https://developer.apple.com/documentation/updates/healthkit |
| **CloudKit sharing (CKShare, zone sharing)** | Share a whole private zone of records with another iCloud user; both read and write. | iOS 15 | **Yes — this is the sharing engine.** One zone per person plus one "together" zone. A 2026 forum post reports a zone deleted when the second person accepted; unresolved — test with two real accounts first. https://developer.apple.com/documentation/cloudkit/shared-records · https://developer.apple.com/forums/thread/822913 |
| **SwiftData with sharing** | Apple's newer data layer. | — | **No.** Apple engineer, May 2026: SwiftData still cannot share between iCloud users; nothing announced at WWDC26; mixing it with a second sharing stack "can run into trouble". Use Core Data with CloudKit sharing (or CloudKit directly). https://developer.apple.com/forums/thread/825496 · https://developer.apple.com/forums/thread/765776 |
| **Document camera** | Apple's built-in page scanner (edges, perspective, several pages). | iOS 13 | Yes — "camera scan" in the import. (not re-checked) |
| **On-device text recognition, Swedish** | Vision reads printed text without internet. | iOS 13 for the reader itself (not re-checked); Swedish seen on macOS 26.6 | **Checked here: Swedish (`sv-SE`) is in the accurate list on macOS 26.6.2** (30 languages); the fast mode has 6 languages, no Swedish. An Apple engineer said in Oct 2024 it was not supported — that is out of date. **But:** a developer measured the accurate mode falling from 99.7 % to 65 % correct on real devices with iOS 27, no Apple answer. Use it for search text and page cut-outs only; values come from Claude reading the picture and from the person's confirmation. https://developer.apple.com/forums/thread/765905 · https://developer.apple.com/forums/thread/851862 |
| **Foundation Models** | Apple's on-device language model; in 27 it takes pictures too and can call Vision's text reader. | iOS 26; pictures iOS 27 | **Maybe later** as an offline first guess of "which module is this paper". Not in the brief. https://developer.apple.com/wwdc26/guides/ios/ |
| **Face ID / Touch ID lock (LocalAuthentication)** | The app asks for Face ID, Touch ID or the device code itself. | iOS 8, macOS 10.12 (not re-checked) | **Yes — our own lock.** |
| **System "Require Face ID" per app** | A lock the person switches on from the Home Screen. No API tells the app it is on. Apple: "still reasonable to secure your app with your own". | iOS 18 | **Do not rely on it, and say so in How it works:** with both on, Face ID asks twice, and the system lock hides the app's widgets and notification text — the emergency widget would go blank. https://developer.apple.com/forums/thread/762971 |
| **Medical ID** | Apple's emergency sheet on the Lock Screen. Filled in by hand; not part of the Health database. No writing API found. | — | **Guide step by step** (as the brief already allows). https://support.apple.com/guide/security/sec88be9900f/web |
| **SF Symbols 8** | Apple's icon set for the 27 systems. | iOS 27 for the newest | **Checked here: 9 524 names in the iOS 27.0 runtime; none is a tooth.** See 3.5. |

---

## 2. The best in class

"Best" is what to match. "Complaint" is what reviewers punish and we must avoid. All looked up today unless marked.

| # | App | The one thing to match | The one complaint to avoid |
|---|---|---|---|
| 1 | **Apple Health** | One trusted hub; every value has a short "about" text from a credible source. | "Records a lot of data, but presents it in the wrong way"; no simple export; the 27 redesign was pulled after a backlash and needs the newest iPhones. https://www.macworld.com/article/225137/opinion-apples-health-app-really-needs-a-redesign.html · https://www.macrumors.com/2026/11/03/ios-27-3-health-app/ |
| 2 | **Guava Health** | Whole history in one place within minutes; takes PDFs and photos and sorts them. | "Stores information but does not turn it into accurate, usable data" — one reviewer still had to type every vaccine after uploading the list. https://se.trustpilot.com/review/guavahealth.com |
| 3 | **CareClinic** | One diary for symptoms, medicines and measurements, with a report for the doctor (from its own store text). | Asks for money at every start; double charges; "froze up and lost all my info". https://apps.apple.com/app/id1455648231 · https://www.pissedconsumer.com/careclinic/RT-F.html |
| 4 | **Bearable** | Tracking that is "not overstimulating"; simple links between habits and how one feels. | Only useful with daily logging; too much for people who want it simple. https://www.choosingtherapy.com/bearable-app-review/ |
| 5 | **Medisafe** | Dose reminders with taken / skipped in one tap (from memory, not checked today). | Basic functions went behind a paywall in 2026; users felt pushed. Not our risk — but keep the dose screen that simple. https://uk.trustpilot.com/review/medisafe.com |
| 6 | **MyTherapy** | The monthly health report as a PDF for the doctor. | "Forgets to send notifications, a LOT"; wrong badge counts; a loading screen that never ends. https://apps.apple.com/app/id662170995 |
| 7 | **How We Feel** | A mood check-in done in seconds, with fine haptics and flow. (Apple Design Award finalist 2024.) | "All our notes may disappear"; freezes. https://apps.apple.com/app/how-we-feel/id1562706384 · https://spin.atomicobject.com/ux-review-how-we-feel/ |
| 8 | **Gentler Streak** | A kind voice: rest is fine, progress is against yourself. Apple Design Award **winner 2024, Social Impact** — "encouraging, non-pushy design". | Price, and missing languages. https://developer.apple.com/design/awards/2024/ · https://apps.apple.com/us/app/gentler-streak-fitness-tracker/id1576857102 |
| 9 | **Lab trends: Carrot Care** (also Function Health, InsideTracker) | Lab values in with almost no typing; trends over years. | Matching breaks on "slight differences in spelling or terminology"; Function users get out-of-range marks without context; InsideTracker throws people to a web page. https://apps.apple.com/app/id1518603405 · https://www.trustpilot.com/review/functionhealth.com · https://uk.trustpilot.com/review/insidetracker.com |
| 10 | **Dental and vaccine record apps** (My Teeth: Dental Diary, PocketDent; Vaccy, Pocket Vax) | Tap a tooth to see its history; booster reminders. | Pocket Vax: "can't enter vaccines that aren't on its list". For the dental apps only store listings were found — no independent reviews (not checked further). https://apps.apple.com/app/id6777985791 · https://apps.apple.com/app/id1539910324 · https://apps.apple.com/us/app/pocket-vax/id1512174278 |
| 11 | **1177 (Inera)** | The official source: journal, prescriptions, bookings, high-cost protection. | **1.9 of 5 from 770 ratings** in the Swedish App Store. "Mostly links to the website"; several logins, then a crash; long messages lost when it closes. https://apps.apple.com/se/app/1177/id1441948105 |
| 12 | **Apple Design Award winners 2026** | Guitar Wiz (Inclusivity) — praised for Dynamic Type, Increased Contrast and Differentiate Without Color. Moonlitt (Interaction) and Tide Guide (Visuals) — praised for onboarding, animated full-screen charts and their Liquid Glass use. Health-related finalists: Harvee, Hearing Buddy, The Outsiders (descriptions not checked). 2025: Speechify, Watch Duty. | What does *not* win: apps that ignore the accessibility settings, or paint glass in brand colour. https://www.apple.com/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/ · https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/ |

**Three lessons that repeat across the twelve**
1. Lost data and lost typing are the worst reviews in every health app (1177, How We Feel, CareClinic).
2. An import that still needs typing is called useless (Guava, Carrot Care) — our five-minute first win has to fill the vaccine list by itself.
3. Kind and quiet wins awards (Gentler Streak); scores and pushing get pulled (Apple's own redesign).

---

## 3. Three look options

### 3.0 What all three share

- iPhone 393 pt wide, 16 pt side margins, so 361 pt of content.
- Apple's standard text sizes only: Headline 17 semibold, Body 17, Subheadline 15, Footnote 13.
- Order on the first screen: person switch, then **Idag** (at most 3 things), then the module tiles, then Dokument / Kontakter / Kostnader.
- A figure always stands directly beside its name ("4 aktiva"), never alone at the right edge.
- Tiles are arranged by holding and dragging. No arrow buttons anywhere.
- Colour is never the only cue: every module colour comes with its symbol and its name.
- The main button of a screen is filled with that module's colour, white label. Edit pages: **Avbryt** left, **Spara** right; Escape cancels on the Mac.
- Toolbars stay plain glass (Apple's rule, 1.2).
- Example names: Erik, Maria.

Swedish names used below: Hälsoärenden, Läkemedel, Vaccin, Tandvård, Kroppsvård, Sinne, Allergier, Livslängd; Dokument, Kontakter, Kostnader.

### 3.1 Option 1 — "Färgkakel" (colour tiles)

**The idea:** eight tiles filled with colour, two across — the look of Apple's Shortcuts and Home apps.

First screen, top to bottom (heights in points):
1. Toolbar, 44. Left: the title "Hälsa". Right: the main button "Importera" (document-scan symbol + word, filled) and the gear.
2. Person switch, 32: one segmented control, 361 wide, three parts: **Erik · Maria · Vi två**.
3. **Idag** strip, at most 144: one card, 361 wide, corner 16. A 24-pt head line "Idag · mån 30 nov", then up to three lines of 36. Each line: the module's symbol in its colour, the text ("Tablett kl. 08:00"), and at the end an open ring to tap. Under the head, the first week only: "Tryck på ringen när det är gjort". With nothing due it shrinks to one line: "Inget kvar idag".
4. Module tiles: **2 columns × 4 rows**. Each tile **174.5 × 64**, corner 16, 12 between tiles, filled with the module colour, all content white.
   - Line 1: symbol (20 pt) and the name beside it (Headline 17).
   - Line 2: the live figure with its name (Subheadline 15): "4 aktiva", "TBE dos 3 · mars 2027", "2 pågående".
   - Height of the block: 4 × 64 + 3 × 12 = 292.
5. Dokument, Kontakter, Kostnader: three small tiles in one row, each **112.3 × 48**, lightly tinted (14 % of their colour), symbol and name in the colour, figure below: "128 st", "23 st", "1 250 kr i år".

Total about 600 pt — everything is visible without scrolling on a 852-pt-tall iPhone.

Module screen (example Vaccin):
- Toolbar: back, then the syringe symbol in the module colour and the title "Vaccin".
- One colour band, 361 × 52, repeats the tile's figure larger: "9 doser · 1 förfaller mars 2027".
- Sections with headings in the module colour (Footnote 13 semibold): "Förfaller", "Givna doser", "Resor".
- Rows 40 pt for one line, 56 for two. Each row: the state mark, the name, the figure right after it ("TBE · dos 3"), then the date.
- Bottom: main button, 361 × 44, filled in the module colour: "Lägg till dos".

At night: the tiles keep the day colour with white text; headings, symbols and marks on dark surfaces use the night colour.

On the Mac: **sidebar plus tiles.** The sidebar (220 wide) has the person switch on top, then "Översikt", the eight modules with coloured symbols and their figure beside the name, then Dokument, Kontakter, Kostnader. "Översikt" shows Idag as three columns side by side and the eight colour tiles four across (about 200 × 64 each).

Strong: most colour, biggest touch targets, familiar Apple pattern, room for long Swedish names. Weak: eight filled tiles are loud; the three small tiles look secondary.

### 3.2 Option 2 — "Flikar" (index tabs)

**The idea:** one column of slim, full-width colour bands — like the tabs of a record folder.

First screen, top to bottom:
1. Toolbar, 44. Left: three round initial chips, 28 pt — **E**, **M**, **E+M** — the chosen one filled, with the name beside it ("Erik"). Right: "Importera" and the gear.
2. **Idag**: no card; a 20-pt head "Idag" and up to three plain lines of 32 with hairlines between. At most 116.
3. Module bands: **1 column, 8 bands**, each **361 × 44**, corner 12, 6 apart, filled with the module colour. All on one line, white: symbol (18 pt), name (Headline 17), and directly after it the figure with its name (Subheadline 15): "Läkemedel  4 aktiva · 1 kvar idag". Block height 8 × 44 + 7 × 6 = 394.
4. Dokument, Kontakter, Kostnader: three more bands, 361 × 36, tinted instead of filled. 120.

Total about 700 pt — just fits; scrolls a little with larger text.

Module screen: the band "opens" into a full-width colour header, 64 tall, with title and figure; below it a plain compact list with coloured section headings; main button as in option 1.

On the Mac: **pure sidebar.** The bands are the sidebar rows (macOS 27 shows sidebar symbols in colour again). Three panes like Mail: modules, the list of records, the record. Idag sits on top of the sidebar as three lines.

Strong: the longest live text per module, grows cleanly with larger text, the same picture on iPhone and Mac. Weak: reads as a striped list more than tiles; eight heavy stripes; least playful.

### 3.3 Option 3 — "Mosaik" (calm mosaic)

**The idea:** light cards three across; colour only on the symbol, the name and a thin edge. One single filled tile: Importera.

First screen, top to bottom:
1. Toolbar, 44: title "Hälsa", the gear.
2. Person switch, 36: three text tabs — **Erik   Maria   Vi två** — the chosen one semibold with a 2-pt line under it. A sideways swipe also switches; the first three starts show "Svep för att byta person".
3. **Idag**: three chips in one row, lined up with the three columns, each **112.3 × 52**: symbol in the module colour and two lines (what, when). With one or two things the chips widen to fill the row.
4. Tiles: **3 columns × 4 rows = 12 cells**: the eight modules, Dokument, Kontakter, Kostnader, and as the twelfth cell the filled main button "Importera". Each tile **112.3 × 84**, corner 14, 12 apart, on the card surface (white by day, dark grey by night) with a 3-pt colour edge on the leading side.
   - Symbol, 22 pt, in the module colour.
   - Name, Subheadline 15 semibold, in the module colour.
   - Figure with its name, Footnote 13: "**4** aktiva".
   - Block height 4 × 84 + 3 × 12 = 372.

Total about 525 pt — the shortest of the three.

Module screen: a plain page; the title large and in the module colour; a row of small figure cards; coloured section headings; filled main button.

On the Mac: **tiles, no sidebar by default.** The mosaic becomes six across, two rows, in a 760-pt window; a click opens the module in two panes. The sidebar can be switched on.

Strong: calmest, best fit to Apple's "colour sparingly" rule, gentle at night, everything plus Importera in the least space. Weak: a 112-pt tile holds about 12 letters — "Hälsoärenden" is at the limit and larger text forces two columns; quieter than the owner's "full colour" taste.

### 3.4 Recommendation

**Option 1, "Färgkakel"**, with the Mac as sidebar plus tiles.
- It is the only one that is both full colour and still a known Apple pattern.
- Two columns leave 124 pt for a name, enough for every Swedish module name at larger text sizes.
- Tile position plus colour plus symbol gives three ways to find a module — the strongest for colour-blind eyes.
- Borrow from option 2: symbol and name share one line, so a tile is 64 pt tall, not 84.

### 3.5 Colour table

Day colour = fill for tiles and main buttons, with white text. Night colour = headings, symbols and marks on a near-black surface (`#0E0E10`).
Contrast is the WCAG 2 ratio, computed today for exactly these values. 4.5 is the pass mark for normal text.

| Module | Colour family | Day hex | White text on day | Night hex | Night on near-black |
|---|---|---|---|---|---|
| Hälsoärenden (Health issues) | blue | `#2F5DB7` | 6.2 | `#9CC8FF` | 11.1 |
| Läkemedel (Medicines) | violet | `#8527F5` | 5.8 | `#A77EC5` | 5.9 |
| Vaccin (Vaccines) | leaf green | `#3C8048` | 4.8 | `#72B280` | 7.7 |
| Tandvård (Dental) | raspberry | `#BB2773` | 5.8 | `#DD86A2` | 7.4 |
| Kroppsvård (Body care) | orange | `#C25707` | 4.5 | `#F59A25` | 8.8 |
| Sinne (Mind) | indigo | `#2C3E9F` | 9.1 | `#A39DFF` | 8.1 |
| Allergier (Allergies) | dark gold | `#7B5600` | 6.6 | `#F8DE68` | 14.4 |
| Livslängd (Longevity) | plum | `#74296E` | 9.2 | `#DBA0CC` | 9.1 |
| Dokument (Documents) | slate | `#596D80` | 5.4 | `#D6DFEC` | 14.4 |
| Kontakter (Directory) | brown | `#4C3110` | 12.0 | `#DEC0B1` | 11.3 |
| Kostnader (Costs) | olive | `#556930` | 6.1 | `#C6CD89` | 11.5 |
| *Signal: Försenad (overdue)* | red | `#C5221F` | 5.8 | `#FF6961` | 6.8 |

**No teal.** The green is a leaf green (hue 131°), the olive is a yellow-green (hue 81°), the blues start at hue 209°. Nothing lies between 140° and 205°, where teal, turquoise and cyan-green live.

**Red means one thing: "Försenad" (overdue).** No module is red. A lab value outside its range is never red (it gets the diamond mark). The allergy module and the emergency card are not red either.

**Grey means one thing: "not yet confirmed"** (the dashed mark and its value are drawn in the secondary text colour).

**Red-green colour-blind eyes — the honest figure.** The twelve colours were chosen by a search that keeps them as far apart as possible for normal sight and for both kinds of red-green blindness at full strength (simulation after Machado 2009, difference measured as ΔE 2000; 2 is just visible, 10 is clearly different).
- Normal sight: the two closest module colours are 11 apart (Vaccin and Kostnader).
- Red-green blind, day: the closest are 6 apart. They are all in the warm group — Allergier / Kostnader (6.0), Vaccin / Kostnader (6.1), Kroppsvård / Allergier (6.2) — and red against Allergier (6.0) and Kroppsvård (6.2). Side by side they can be told apart by how dark they are; from memory they cannot.
- Red-green blind, night: the closest are 9 apart (Hälsoärenden / Sinne).
- The search found no set of eleven white-text colours better than about 7, even when beauty was ignored; with only two colour directions left to the eye, eleven dark colours crowd. So the rule stays: **colour is never alone** — the symbol and the name are always there, and "Försenad" always has its exclamation mark and its word.
- Default tile order keeps the close pairs from touching: Hälsoärenden · Vaccin / Kroppsvård · Läkemedel / Sinne · Tandvård / Allergier · Livslängd.

Still to make at build time: the Increase Contrast variant of each colour (Apple asks for it; not computed here).

### 3.6 SF Symbols — modules

All names checked here against the iOS 27.0 symbol list.

| Module | Symbol | Note |
|---|---|---|
| Hälsoärenden (Health issues) | `stethoscope` | |
| Läkemedel (Medicines) | `pills.fill` | |
| Vaccin (Vaccines) | `syringe.fill` | |
| Tandvård (Dental) | `mouth.fill` | **There is no tooth in SF Symbols** (checked: none of 9 524 names). `mouth.fill` is the nearest. The other way is one custom-drawn tooth, which breaks rule 1 — the owner decides. The tooth chart itself is a drawing, not an icon, and is not affected. |
| Kroppsvård (Body care) | `figure.arms.open` | Also reads as the body map. |
| Sinne (Mind) | `brain.head.profile` | |
| Allergier (Allergies) | `allergens.fill` | |
| Livslängd (Longevity) | `tree.fill` | Growth over years. Alternative: `hourglass` (reads as "time running out" — not advised). |
| Dokument | `doc.text.fill` | |
| Kontakter (Directory) | `person.crop.rectangle.stack.fill` | |
| Kostnader (Costs) | `swedishkronasign.circle.fill` | A krona sign exists. |

### 3.7 SF Symbols — marks, one meaning each

Marks are drawn in the normal text colour. Only "Försenad" is red. Shape carries the meaning, so it works without colour.

| # | Meaning (Swedish word shown beside it) | Symbol | Never used for |
|---|---|---|---|
| 1 | From a document, confirmed — "Bekräftad" | `checkmark.seal.fill` | "done" |
| 2 | From a document, not yet confirmed — "Ej bekräftad" | `questionmark.circle.dashed` | help |
| 3 | Typed by me — "Skrivet av mig" | `keyboard` | |
| 4 | From a device — "Från en enhet" | `applewatch` | |
| 5 | Due — "Att göra" | `circle` (open ring) | a lab value |
| 6 | Overdue — "Försenad" | `exclamationmark.circle.fill`, **red** | a lab value, an error |
| 7 | Taken / done — "Tagen", "Klar" | `checkmark.circle.fill` | "confirmed" |
| 8 | Later — "Senare" | `clock` | history |
| 9 | Skipped — "Hoppade över" | `circle.slash` | delete |
| 10 | Document attached — "Original" | `paperclip` | |
| 11 | Shared, in "Vi två" — "Delad" | `person.2.fill` | the directory |
| 12 | Locked — "Låst" | `lock.fill` | |
| 13 | Source — "Källa" | `book.pages` | documents |
| 14 | Trend up — "Uppåt" | `arrow.up.right` | good or bad |
| 15 | Trend down — "Nedåt" | `arrow.down.right` | good or bad |
| 16 | Trend steady — "Oförändrat" | `arrow.right` | "open" (rows use the system chevron) |
| 17 | Within the lab's range — "Inom labbets intervall" | `circle.fill` (small dot) | due |
| 18 | Outside the lab's range — "Utanför labbets intervall", with "över" or "under" | `diamond.fill` | overdue; never red |
| 19 | Research suggestion — "Forskningsförslag, inte råd" | `graduationcap` | advice |
| 20 | Emergency card — "Nödkort" | `staroflife.fill` | |
| 21 | Import — "Importera" | `doc.viewfinder` | |

The five ring marks (5–9) form one family, like Apple's Reminders. The seal (1) is scalloped, the tick-in-ring (7) is round — and each has its word beside it.
The dot (17) and the diamond (18) differ in shape, so a value outside the range is clear without any colour.

---

## 4. The app icon — three ideas

All: a white symbol, one stroke of 1.9 with round ends and round joins, no fill, drawn on a 24-point grid (x to the right, y down). The 24-pt box is scaled to 56 % of the tile width and centred. Flat background, no gradient.

### Idea A — "Två halvor" (two halves of one heart)
Two people, one health. Background midnight blue `#24356B`.
- Left half: start at (11.2, 19.2); curve to (4.2, 9.9) with control points (7.5, 16.4) and (4.2, 13.6); curve to (8.5, 5.4) with controls (4.2, 7.3) and (6.2, 5.4); curve to (11.2, 6.7) with controls (9.7, 5.4) and (10.6, 5.9).
- Right half: the mirror image around x = 12: start (12.8, 19.2); to (19.8, 9.9) via (16.5, 16.4), (19.8, 13.6); to (15.5, 5.4) via (19.8, 7.3), (17.8, 5.4); to (12.8, 6.7) via (14.3, 5.4), (13.4, 5.9).
- The two halves never touch: a 1.6-pt gap runs down the middle.

### Idea B — "Kvist" (a sprig with two leaves)
Two leaves on one stem: two people, growing well. Background moss green `#3E6B35` (a yellow-green, not teal).
- Stem: a straight line from (12, 20.5) up to (12, 9).
- Lower leaf, to the left: from (12, 14.5) curve to the tip (5.5, 10.5) via (9.5, 14.8), (6.6, 13.4); back to (12, 14.5) via (8.4, 9.4), (11.3, 10.9).
- Upper leaf, to the right: from (12, 10.5) curve to the tip (18.5, 6) via (12.4, 7.4), (15.2, 5.2); back to (12, 10.5) via (18.6, 9), (15.6, 11.2).

### Idea C — "Mappen" (the record folder)
Says "health records" at a glance. Background aubergine `#5A2E6E`.
- Folder: start (3.5, 8); down to (3.5, 18); round the corner to (5.5, 20); along to (18.5, 20); round to (20.5, 18); up to (20.5, 9.5); round to (18.5, 7.5); along to (12, 7.5); up-left to (10, 5); along to (5.5, 5); round to (3.5, 7); close. All corners radius 2.
- A small plus inside, centred at (12, 13.75): a vertical line from (12, 11) to (12, 16.5) and a horizontal line from (9.25, 13.75) to (14.75, 13.75).

Recommended: **A** — it is the only one that says "for two people", and it stays readable at 29 pt.

---

## 5. Details

### 5.1 Ten delight details

| # | Screen | Detail |
|---|---|---|
| 1 | Import — confirm a document | Each value sits beside a cut-out of the original page. Tap a value and the page zooms to that spot with a box around it. Unsure values are listed first. The decimal comma is drawn large: "0,5 mg". On the Mac, dropping a PDF on a tile starts the import already sorted to that module. |
| 2 | First start | After the first 1177 paper is confirmed, the Vaccin tile's figure counts up from 0 and the tile gives one soft tap. The five-minute win is seen, not told. |
| 3 | Idag strip | When the last thing is ticked, the strip folds to one line, "Allt klart idag", with one soft tap. No confetti, no streak, and tomorrow starts clean. |
| 4 | First screen — person switch | Switching between Erik, Maria and Vi två rolls every tile figure to the new number instead of blinking. VoiceOver says "Visar Maria". |
| 5 | Tandvård — tooth chart | Tap a tooth: it lifts, and its history slides up. VoiceOver reads "Tand 36, nedre vänster, 2 händelser". |
| 6 | Livslängd — a blood value | A small bar drawn to scale: the lab's own range as a band, the value as a dot, the last three values as small dots with the trend arrow. A tap turns the row over to the original cut-out. |
| 7 | Hälsoärenden — "Visa på min skärm" | One tap gives the doctor's page: large type, full brightness, the screen stays awake, no banners over it. Leaving it asks for Face ID, so the phone can be handed over. |
| 8 | Nödkort widget | Readable on the locked phone, black and white, works without internet, and says "Uppdaterad 12 nov" so nobody trusts an old card. |
| 9 | Sinne — mood | One tap, no number, no streak. A day without an entry leaves no gap and no mark. The words stay gentle. |
| 10 | Everywhere | The three settings Apple praised in its 2026 Inclusivity winner: with larger text the tiles go from two columns to one; with Increase Contrast the colours darken; with Differentiate Without Colour every mark keeps its word beside it permanently. |

### 5.2 Five things reviewers punish

| # | What is punished | Seen in | Screen of this app, and the guard |
|---|---|---|---|
| 1 | Lost typing and lost data | 1177 ("text lost when it closes"), How We Feel, CareClinic | Every edit page and the journal: keep a draft the moment a letter is typed; Avbryt asks before throwing typed text away; the yearly restore proof shows on the Settings page. |
| 2 | Reminders that do not come | MyTherapy ("forgets, a LOT") | Läkemedel: each medicine shows "Nästa påminnelse: i dag 20:00" so a missing one is visible; a "Testa påminnelse" button in Settings. |
| 3 | An import that still needs typing, or matches wrongly | Guava (typed every vaccine again), Carrot Care (names do not match) | Import — confirm: confirm a whole document in one tap; Swedish lab names matched by their NPU code and a list of known spellings, never by exact text only; a vaccine not on the list can always be typed freely. |
| 4 | Scores, pushing, advice | Apple's pulled redesign; Function Health (marks without context) | Livslängd: parts shown, never one number to chase; a normal value never turns red; "Forskningsförslag, inte råd" on every optimal range. Sinne: nothing counts days. |
| 5 | Logging in again and again; an app that is only a wrapper | 1177 (1.9 of 5) | Lock screen: one Face ID, then straight to the last screen, everything offline. No web pages inside the app. |

---

## 6. Open points for the owner

1. **Tandvård symbol:** `mouth.fill` (keeps rule 1) or one custom tooth (breaks it)?
2. **Red:** this proposal uses red only for "Försenad". Apple draws its own red on delete confirmations; inside our screens "Radera" is plain text with the bin symbol. Is that acceptable?
3. **Lowest system:** iOS 26 / macOS 26 (the build Mac is on macOS 26.6.2).
4. **Emergency card:** a locked phone cannot open the app from a widget, so the card lives in the widget and in Apple's Medical ID. The system "Require Face ID" lock must stay off for this app, or the widget goes blank.

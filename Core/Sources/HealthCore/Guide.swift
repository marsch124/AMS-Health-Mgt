import Foundation

// "Så fungerar det", "Nyheter" and "Tecken i appen": every text lives here as DATA so a test can check it
// (one sentence per line, at most 140 characters, every Mark listed once). The screens only draw it.
// 🚨 The truth is the code: a line describes only what is really on a screen in this version.

public enum Guide {
    /// The version the app shows and the newest release below must carry (a test checks it).
    public static let appVersion = "0.4"
    public static let date = "30 november 2026"

    // MARK: - How it works

    public enum PartKind: String, Sendable { case normal, signs }

    /// One part of "Så fungerar det": one picture of the real screen (day and night) and a few one-sentence lines.
    /// The picture's asset names are `guide-<key>-light` and `guide-<key>-dark`; line n belongs to circle n on the picture
    /// (circles come from GuideMarks.json — a line without a circle there simply has a dot).
    public struct Part: Identifiable, Sendable, Equatable {
        public let key: String
        public let title: String
        /// An SF Symbol.
        public let symbol: String
        /// The module whose colour the part uses (a key in `Modules`); "" = the neutral colour.
        public let module: String
        /// false = not written yet; the view hides it.
        public let ready: Bool
        public let hasPicture: Bool
        public let kind: PartKind
        public let lines: [String]
        public var id: String { key }
        public var pictureName: String { "guide-" + key }
    }

    private static func part(_ key: String, _ title: String, _ symbol: String, _ module: String, picture: Bool = true, kind: PartKind = .normal, ready: Bool = true, _ lines: [String]) -> Part {
        Part(key: key, title: title, symbol: symbol, module: module, ready: ready, hasPicture: picture, kind: kind, lines: lines)
    }

    public static let parts: [Part] = [
        part("forsta", "Första skärmen", "square.stack.fill", "vaccin", [
            "Varje del av appen är ett färgat band; tryck på bandet för att öppna den.",
            "Bredvid namnet står en siffra, till exempel ”9 doser”.",
            "Bleka band med ordet ”kommer” är delar som byggs i senare versioner.",
            "Raden ”Idag” visar högst tre saker och är helt borta när inget ska göras.",
            "Knappen ”Importera” tar in papper; kugghjulet uppe till höger öppnar Inställningar.",
            "”Profil” och ”Visa på mottagningen” är två smala band under de färgade.",
        ]),
        part("personer", "Ni två och ”Vi två”", "person.2.fill", "kontakter", [
            "Det som visas gäller den du valt överst: förnamnet på någon av er, eller ”Vi två”.",
            "”Vi två” visar båda på en gång, med namnet vid varje rad.",
            "En ny uppgift hör till den som använder enheten när ”Vi två” visas.",
            "Vem som använder enheten väljer du i Inställningar under ”Vem använder appen här”.",
            "Namnet skrivs i ändringsloggen vid varje ändring som görs på enheten.",
            "Den andra personen läggs till i Inställningar med ”Lägg till en person till”.",
        ]),
        part("importera", "Ta in ett papper", "doc.viewfinder", "dokument", [
            "”Importera” tar in PDF och bilder: ”Välj filer”, ”Skanna med kameran”, ”Klistra in” eller släpp filer i fönstret.",
            "Överst väljer du ”Vems papper?”; namnet som står på papperet avgör om det går att läsa.",
            "Originalet sparas orört först, som en vanlig fil i originalmappen.",
            "Före sändning svärtar telefonen varje personnummer, och bara de svärtade sidbilderna skickas till Claude.",
            "Läsningen kräver din egen nyckel i Inställningar under ”Läsning med Claude”.",
            "Utan nyckel sparas papperet och väntar; samma fil tas aldrig in två gånger.",
        ]),
        part("bekrafta", "Kontrollera det som lästes", "checkmark.seal.fill", "dokument", [
            "Allt som läses sparas som ”Ej bekräftad” tills någon av er har kontrollerat det.",
            "I ”Bekräfta värden” står varje värde bredvid ett utklipp ur originalet.",
            "Tryck på utklippet för att se hela sidan; ramen visar var värdet står.",
            "”Ändra” rättar ett värde; värden som läsaren var osäker på står först.",
            "Knappen ”Bekräfta alla” gör dem till ”Bekräftad”.",
            "”Vems är det här?” flyttar papperet och alla dess värden till den andra personen.",
        ]),
        part("dokument", "Dokument och ”Att göra klart”", "doc.text.fill", "dokument", [
            "Tre rutor överst: ”dokument”, ”att göra klart” i bärnsten och ”värden ej bekräftade”; knappen ”Importera” tar in ett papper.",
            "”Att göra klart” är ett kort med papper som väntar, inte gick att läsa eller har oklara bitar.",
            "”Läs väntande” läser alla väntande papper när nyckeln finns och läsningen är på.",
            "”Löst” markerar en oklar bit du har rättat; ”Stryk” tar bort en som inte spelar roll.",
            "”Alla dokument” står i kolumner: dag, titel med utfärdare under, status och värden; 15 visas, ”Visa alla N” öppnar resten.",
            "Gemet ”Öppna” visar originalet och ”Bekräfta värden” kommer när värden väntar; sökrutan visar alla träffar.",
        ]),
        part("vaccin", "Vaccin", "syringe.fill", "vaccin", [
            "Tre rutor överst: ”doser tagna”, ”planerad” med nästa sjukdom och dag, och ”att göra klart” i bärnsten.",
            "”Kommande” visar dag först, sedan sjukdom med fet stil, dosen och ”Planerad av mig”; en regel står med källa och datum.",
            "”Att göra klart” har en bärnstensbricka och ”Fyll i” per dos; ”Fyll i flera” ger samma produkt åt alla doser du kryssar för.",
            "”Vaccinationskort” är ett kort per sjukdom med doserna i kolumner, de nyaste först; ”N äldre doser” öppnar resten.",
            "Skyddet och nästa dos står till höger på kortet; tryck där för skyddets detaljer och källor, alltid enligt en namngiven regel.",
            "Längst ner ligger ”Inför resa” med länken till 1177; ”Lägg till dos” skriver in en ny dos.",
        ]),
        part("blod", "Blodvärden", "drop.fill", "livslangd", [
            "Värdena står som de är tryckta: decimalkomma, prefix och enhet, och inget räknas om.",
            "”Senaste provet” visar senaste provtillfället; ”Alla värden” visar alla.",
            "Värdena är grupperade, till exempel Blodfetter och Njurar; okända namn hamnar under ”Övrigt”.",
            "Ett värde utanför labbets eget intervall får en romb och orden över eller under referens, aldrig rött.",
            "Tryck på ett värde för diagrammet: verkliga mätningar som prickar, labbets intervall som en blek yta.",
            "”Forskning” är dold tills du trycker, och i 0.1 finns inga namngivna intervall inlagda.",
        ]),
        part("kondition", "Kondition och kropp", "figure.run", "livslangd", [
            "Fem kort: Vilopuls, VO2max, HRV, Vikt och Blodtryck.",
            "Varje kort har en mening som jämför med ditt eget värde för ett år sedan.",
            "Appen jämför aldrig med andra och säger inte om ett värde är bra eller dåligt.",
            "Värden kommer från Garmin eller Apple Hälsa, eller skrivs in med ”Lägg till mätning” (vikt och blodtryck).",
            "Två mätmetoder ritas aldrig på samma linje, till exempel ”Hemma” och ”Mottagning”.",
            "Värden äldre än ett år visas som veckomedianer, de större svagare prickarna.",
        ]),
        part("livslangd", "Livslängd", "tree.fill", "livslangd", [
            "Tre rutor överst: ”provtagningar”, ”formulär att göra” (bärnsten när det inte är 0) och ”kallelser öppna”.",
            "Knappen ”Fyll i kvartalsformuläret” står bredvid rutorna på Mac och under dem på iPhone.",
            "”Översikt” har fyra rader i kolumner: dag, område med sin siffra, ”Mot förr” mot ditt eget värde för ett år sedan, och ›.",
            "Pilen › öppnar Blodvärden, Hjärta och kärl (SCORE2 och Life's Essential 8), Kondition och kropp eller Biologisk ålder.",
            "Biologisk ålder (PhenoAge) kräver nio blodvärden från en provtagning, och den här sidan visar aldrig åldern.",
            "”Kvartalsformulär” visar varje person med senaste dag, och kortet ”Kallelser” har ”Ändra” och ”Lägg till kallelse”.",
        ]),
        part("tidslinje", "Tidslinje och Kontakter", "calendar.day.timeline.left", "tidslinje", [
            "Tre rutor överst: ”besök”, ”kommande” och ”kr totalt”; knappen ”Lägg till besök” står bredvid eller under dem.",
            "”Kommande” är ett kort; sökrutan ”Sök i besök” och sorterna filtrerar som förut.",
            "Varje år är ett kort med antal besök och kostnad; kolumnerna är dag, besök, kostnad och papper (gem).",
            "Sex besök visas per år; tryck öppnar ett besök, högerklick eller långtryck ger Ändra och Ta bort (svepet är borta).",
            "Under besöken ligger tre kort: Hälsoärenden, Läkemedel och behandlingar, och Egenvård; varje kort visar fem rader.",
            "Kontakter har rutor och kolumner för namn, telefon, adress och webb; två med samma namn kan slås ihop.",
        ]),
        part("visa", "Profil och Visa på mottagningen", "rectangle.portrait.and.arrow.forward", "tidslinje", [
            "Överst väljer du person, och tre rutor visar ålder, dagar sedan översyn och ”uppgifter saknas”.",
            "Knappen ”Ändra profil” står bredvid rutorna på Mac och under dem på iPhone.",
            "Kortet med namnet visar Född, Personnummer när det finns och Listad på; en bärnstensbricka säger vad som saknas.",
            "”Frågas vid varje besök” har Överkänslighet och Läkemedel just nu, med dag, vem som ändrade och ”Ändra”.",
            "”Visa på mottagningen” är en stor, lugn sida att hålla upp hos läkaren, och den är inte en journalhandling.",
            "”Skriv ut” och ”Dela som PDF” ger samma sida på A4; personnumret står bara där.",
        ]),
        part("trygg", "Era uppgifter är säkra", "lock.shield.fill", "livslangd", [
            "Uppgifterna ligger i en fil i appens mapp i iCloud och slås ihop post för post mellan era enheter.",
            "Appen skriver aldrig till filen innan den har lästs; så länge visar den ”Väntar på iCloud …” och ”Försök igen”.",
            "Är filen skadad väljer du ”Visa säkerhetskopior” eller ”Börja om på den här enheten”; den skadade filen sparas.",
            "En säkerhetskopia görs varje dag och läses tillbaka, och ändringsloggen visar vem, när, före och efter.",
            "Kan enheten inte läsa en sida, och alltså inte dölja personnumret, skickas inget förrän du sett den.",
            "Låset gäller appen och dess bild i appväxlaren, inte originalmappen: papper kan öppnas i Filer.",
        ]),
        part("paminnelser", "Påminnelser", "bell.fill", "tandvard", [
            "”Lugn sammanfattning kvällen före” är en enda påminnelse, klockan 20:00 från början.",
            "Den säger bara hur många saker det är: ”Du har 2 saker i morgon.”",
            "Aldrig ett ord om sjukdom, läkemedel, vaccin eller värde, eftersom den syns på låsskärmen.",
            "”Visa på den här enheten” väljer per enhet, och ”Tillåt påminnelser” frågar Apple en gång.",
            "”Säg till” sätter hur många dagar före en påfyllnadsdos den nämns på Idag; 30 från början.",
            "Ett blodvärde utanför labbets intervall ligger kvar på Idag tills någon har öppnat det.",
        ]),
        part("tecken", "Tecken i appen", "info.circle.fill", "", picture: false, kind: .signs, [
            "Varje tecken betyder en sak i hela appen, och står alltid bredvid sitt ord.",
            "Varje del har sin egen färg på bandet, rubrikerna och knapparna.",
            "Rött betyder bara ”Försenad”; bärnsten betyder bara ”något saknas”; ett värde utanför labbets intervall är aldrig rött.",
            "Listan nedan är hela uppsättningen.",
        ]),
        part("inte", "Vad appen inte gör", "hand.raised.fill", "", picture: false, [
            "Appen visar era egna uppgifter och publicerade källor med datum.",
            "Den ger aldrig personliga medicinska råd och föreslår ingen behandling.",
            "Den säger aldrig om ett värde är bra eller dåligt, utan jämför bara med ditt eget tidigare värde.",
            "En låst iPhone kan inte visa ett nödkort från en app, så fyll i Apples Medicinskt ID.",
            "Öppna appen Hälsa, tryck på din bild uppe till höger och välj Medicinskt ID.",
            "Slå på att det visas vid låst skärm, så når en hjälpare det via Nödsamtal.",
        ]),
    ]

    /// The parts the view shows.
    public static var shownParts: [Part] { parts.filter(\.ready) }

    // MARK: - Signs

    public enum SignKind: String, Sendable { case mark, colour }

    /// One mark or colour that means something, with its meaning in a few plain words.
    public struct Sign: Identifiable, Equatable {
        public let kind: SignKind
        /// An SF Symbol (a mark), or nil for a colour.
        public let symbol: String?
        /// Day and night colour (a colour sign), or nil for a mark.
        public let dayHex: String?
        public let nightHex: String?
        public let name: String
        public let meaning: String
        /// The mark this sign explains (marks only).
        public let mark: Mark?
        public var id: String { kind.rawValue + "-" + (mark?.rawValue ?? name) }
    }

    /// Where `Mark.meaning` does not match what the code does, the sign carries the true words instead.
    /// FINDING for the lead: `Mark.due` says "Tryck på ringen när det är gjort", but no ring can be tapped anywhere in 0.1.
    static let meaningOverrides: [Mark: String] = [
        .due: "Något som väntar på att göras.",
    ]

    public static func meaning(of mark: Mark) -> String { meaningOverrides[mark] ?? mark.meaning }

    /// The Swedish word for each part's colour.
    static let colourWords: [String: String] = [
        "arenden": "blå", "vaccin": "grön", "kroppsvard": "orange", "lakemedel": "violett", "sinne": "indigo", "tandvard": "rosa",
        "allergier": "senapsbrun", "livslangd": "plommon", "dokument": "skiffergrå", "tidslinje": "mörkbrun", "kontakter": "olivgrön", "kostnader": "gråbrun",
    ]

    /// The amber of the chip that says something is missing (Vaccin "Att göra klart"): the one meaning of this colour.
    public static let missingDayHex = "B25E00"
    public static let missingNightHex = "F0A030"

    /// Every mark (once, in the order of `Mark.allCases`), then every part's colour, then the one signal colour.
    public static let signs: [Sign] = {
        var out: [Sign] = Mark.allCases.map {
            Sign(kind: .mark, symbol: $0.symbol, dayHex: nil, nightHex: nil, name: $0.word, meaning: meaning(of: $0), mark: $0)
        }
        for m in Modules.all {
            let built = m.built ? "Bandet, rubrikerna och knapparna i \(m.name)." : "Bandet för \(m.name), som kommer i en senare version."
            out.append(Sign(kind: .colour, symbol: m.symbol, dayHex: m.dayHex, nightHex: m.nightHex, name: "\(m.name) · \(colourWords[m.key] ?? "")", meaning: built, mark: nil))
        }
        out.append(Sign(kind: .colour, symbol: nil, dayHex: missingDayHex, nightHex: missingNightHex, name: "Bärnsten", meaning: "Något saknas eller är kvar att göra här.", mark: nil))
        out.append(Sign(kind: .colour, symbol: Mark.overdue.symbol, dayHex: Modules.overdueDayHex, nightHex: Modules.overdueNightHex, name: "Röd", meaning: "Betyder bara ”Försenad”, och ingenting annat.", mark: nil))
        return out
    }()

    // MARK: - What's new

    public struct ReleaseGroup: Identifiable, Sendable, Equatable {
        public let title: String
        public let lines: [String]
        /// false = waits for another lane's report; the view hides it.
        public let ready: Bool
        public var id: String { title }
        init(_ title: String, ready: Bool = true, _ lines: [String]) { self.title = title; self.lines = lines; self.ready = ready }
    }

    public struct Release: Identifiable, Sendable, Equatable {
        public let version: String
        public let date: String
        public let intro: String
        public let groups: [ReleaseGroup]
        public var id: String { version }
    }

    /// Newest first.
    public static let releases: [Release] = [
        Release(version: "0.4", date: date, intro: "Livslängd, Kontakter och Profil har fått samma utseende som Vaccin, Tidslinje och Dokument. Under Vaccin fyller du nu i flera doser på en gång.", groups: [
            ReleaseGroup("Livslängd: överblick", [
                "Före: fyra färgade kort under varandra; nu: tre rutor överst som ger svaret direkt.",
                "”provtagningar” visar antalet provtagningar av blod.",
                "”formulär att göra” visar hur många av er som har kvartalsformuläret kvar detta kvartal, i bärnsten när det inte är 0.",
                "”kallelser öppna” visar antalet kallelser som inte är markerade som klara.",
                "Knappen ”Fyll i kvartalsformuläret” är nu en knapp i full färg överst: på Mac bredvid rutorna, på iPhone under dem.",
            ]),
            ReleaseGroup("Livslängd: Översikt", [
                "”Översikt” är ett kort per person; med ”Vi två” står förnamnet i rubriken.",
                "Fyra rader i kolumner: Datum (dagen för det nyaste värdet), Område med sin siffra, ”Mot förr” och pilen ›.",
                "Områdena är desamma som förut: Blodvärden, Hjärta och kärl, Kondition och kropp och Biologisk ålder.",
                "”Mot förr” jämför med ditt eget värde för ett år sedan, med pil och ord.",
                "Pilen › öppnar området, som förut; den biologiska åldern visas fortfarande aldrig på den här sidan.",
                "På iPhone tar varje rad två eller tre rader.",
            ]),
            ReleaseGroup("Livslängd: Kvartalsformulär och Kallelser", [
                "”Kvartalsformulär” är ett kort: en rad per person med dagen det senast fylldes i och ”Att göra detta kvartal” eller ”Ifyllt detta kvartal”.",
                "”Kallelser · N” är ett kort med kolumner: Mottagen, Program (med namnet vid ”Vi två”), status och en liten knapp ”Ändra”.",
                "Fem kallelser visas; ”Visa alla N” öppnar resten.",
                "Knappen ”Lägg till kallelse” sitter nu i kortet; förut var Kallelser en vanlig lista med knappen under rubriken.",
            ]),
            ReleaseGroup("Kontakter", [
                "Före: en vanlig lista med knappen vid nedre kanten; nu: tre rutor överst och kort.",
                "”kontakter” visar antalet, ”besök hos dem” antalet besök som pekar på en kontakt och ”utan telefon” antalet utan nummer.",
                "”utan telefon” är i bärnsten när det inte är 0.",
                "Knappen ”Lägg till kontakt” är en knapp i full färg överst; på Mac öppnas den också med ⌘N, som förut.",
                "”Slå ihop? · N” är ett kort när två kontakter har samma namn, med knappen ”Slå ihop” på varje rad; bekräftelsen är som förut.",
                "”Alla kontakter · N” är ett kort med kolumner: Namn (sort och antal besök i grått under), Telefon, Adress och Webb.",
                "Telefon visar ”Ring …”, eller en bärnstensfärgad bricka ”Telefon saknas”; adressen öppnas i Kartor.",
                "12 kontakter visas; ”Visa alla N” öppnar resten.",
                "Tryck på namnet för att ändra kontakten; högerklick (Mac) eller långtryck (iPhone) ger Ändra och Ta bort.",
                "Svepet åt vänster på iPhone är borta, som i Tidslinje i 0.3.",
            ]),
            ReleaseGroup("Profil", [
                "Före: en vanlig lista; nu: personvalet överst som förut, tre rutor och två kort.",
                "Första rutan visar åldern med ”år · född <dag>”.",
                "”dagar sedan översyn” räknar från den äldsta ändringen av Överkänslighet och Läkemedel just nu.",
                "”uppgifter saknas” räknar om födelsedag och Listad på saknas, i bärnsten när det inte är 0.",
                "Knappen ”Ändra profil” är en knapp i full färg överst: på Mac bredvid rutorna, på iPhone under dem.",
                "Ett kort med personens namn visar Född, Personnummer (bara när det är ifyllt) och Listad på; en bärnstensbricka säger vad som saknas.",
                "Kortet ”Frågas vid varje besök” har Överkänslighet och Läkemedel just nu, var och en med dag först, vem som ändrade och ”Ändra”.",
                "”Visa på mottagningen” ligger under korten, som förut.",
            ]),
            ReleaseGroup("Vaccin: fyll i flera doser", [
                "Före: varje dos som saknade produkt öppnades en och en med ”Fyll i”; nu fyller du i många på en gång.",
                "Kortet ”Att göra klart” har en liten knapp ”Fyll i flera” som öppnar sidan ”Fyll i flera doser”.",
                "Sidan listar varje dos som saknar produkt, ordnad efter sjukdom, med en ruta att kryssa för; ”Kryssa alla” tar en hel grupp.",
                "Under listan skriver du ”Produkt”, med samma ”Förslag” som för en enskild dos.",
                "”Skyddar mot” gäller bara kryssade doser som inte har någon sjukdom än; en dos som redan nämner sin sjukdom behåller den.",
                "”Spara” går att trycka när minst en dos är kryssad och en produkt är skriven, och säger antalet, till exempel ”Spara 3 doser”.",
                "”Avbryt” ändrar ingenting; på Mac är Escape samma som Avbryt.",
                "Varje ändrad dos får en egen rad i ändringsloggen, så varje dos kan läggas tillbaka för sig.",
                "En dos som också saknar dosnummer ligger kvar i ”Att göra klart” med brickan ”Dosnummer saknas”.",
            ]),
            ReleaseGroup("Inställningar", [
                "Före: de nedre delarna av Inställningar dröjde ett ögonblick när du rullade ner; nu finns de där direkt.",
                "Orsaken är mätt: appen frågade nyckelringen om Garmin-nyckeln vid varje omritning, 40 gånger på väg ner; nu en gång per person.",
                "Delen ”Enheter” läste dessutom sina filer just när den rullades fram; nu läses de i bakgrunden.",
                "Mätt på iPhone-simulatorn: 6 märkbara hack på väg ner till botten blev 0 till 1.",
                "Påminnelsen kvällen före ställs nu in i bakgrunden, så appen kan inte fastna när den öppnas.",
            ]),
            ReleaseGroup("Tecken och guide", [
                "Nytt tecken: den kryssade rutan ”Vald”, en rad du har kryssat för; den står i ”Tecken i appen”.",
                "Bärnsten har kvar sin enda betydelse, något saknas här, och används nu också i Livslängd, Kontakter och Profil.",
                "Guidens delar ”Livslängd”, ”Profil och Visa på mottagningen” och ”Tidslinje och Kontakter” beskriver de nya sidorna.",
                "Guidens del ”Vaccin” nämner ”Fyll i flera”.",
                "Bilderna till de ändrade delarna och deras numrerade cirklar görs om för de nya sidorna.",
            ]),
        ]),
        Release(version: "0.3", date: "30 november 2026", intro: "Tidslinje och Dokument har fått samma utseende som Vaccin: rutor överst, kort och kolumner. Resten är som i 0.2.", groups: [
            ReleaseGroup("Tidslinje: överblick", [
                "Före: en lång lista. Nu: tre rutor överst ger svaret direkt.",
                "”besök” visar antalet besök, ”kommande” antalet planerade besök och ”kr totalt” summan av alla kostnader.",
                "Knappen ”Lägg till besök” har flyttat från nedre kanten till toppen: på Mac bredvid rutorna, på iPhone under dem.",
                "Sökrutan ”Sök i besök” och sorterna är som förut.",
            ]),
            ReleaseGroup("Tidslinje: Kommande och år", [
                "”Kommande” är nu ett kort.",
                "Varje år är ett eget kort; rubriken är året med ”N besök · X kr”.",
                "Besöken står i kolumner: Datum, Besök (märke och titel, kontakten i grått under), Kostnad och Papper (gem och antal).",
                "På iPhone tar varje besök två eller tre rader.",
                "Sex besök visas per år; ”Visa alla N” öppnar resten. Under sökning eller filter visas alla träffar.",
            ]),
            ReleaseGroup("Tidslinje: öppna, ändra, ta bort", [
                "Tryck på ett besök öppnar det, som förut.",
                "Högerklick (Mac) eller långtryck (iPhone) ger Ändra och Ta bort.",
                "Svepet åt vänster på iPhone är borta; samma val finns nu med långtryck.",
                "Ursprungsordet (”Skrivet av mig · Notion”) står inte längre på varje rad; det visas när besöket öppnas.",
                "En rad nämner bara sitt ursprung när den lästs från ett papper.",
            ]),
            ReleaseGroup("Tidslinje: tre kort under besöken", [
                "”Hälsoärenden” är ett kort med period, namn (status under) och ”Angivet av läkare” eller ”Egen anteckning”.",
                "”Läkemedel och behandlingar” är ett kort med namn (verksamt ämne under), dos och ”Används nu” eller perioden.",
                "”Egenvård” är ett kort med dag, vad, typer och dos.",
                "Varje kort visar fem rader; ”Visa alla N” öppnar resten. Förut var de tre vanliga listor.",
            ]),
            ReleaseGroup("Dokument: överblick", [
                "Tre rutor överst: ”dokument” (antal), ”att göra klart” (antal, bärnsten när det inte är 0) och ”värden ej bekräftade” (antal).",
                "Knappen ”Importera” är nu en knapp i full färg överst; förut var den en grå knapp i verktygsraden.",
            ]),
            ReleaseGroup("Dokument: Att göra klart", [
                "”Att göra klart” är nu ett kort med samma innehåll som förut: väntande och misslyckade papper, oklara bitar med Löst och Stryk, och ”Läs väntande (N)”.",
            ]),
            ReleaseGroup("Dokument: Alla dokument", [
                "”Alla dokument” är nu ett kort med kolumner: Datum, Dokument (titel, utfärdaren i grått under) och Status.",
                "Status visar märket med sitt ord och ”N värden · M ej bekräftade”.",
                "Sist på raden: ”Öppna” (gem, öppnar originalet) och, när värden väntar, ”Bekräfta värden”.",
                "15 dokument visas; ”Visa alla N” öppnar resten. En sökning visar alla träffar.",
            ]),
            ReleaseGroup("Tecken och guide", [
                "Bärnsten har kvar sin enda betydelse: något saknas eller är kvar att göra här.",
                "Guidens delar ”Tidslinje och Kontakter” och ”Dokument” beskriver de nya sidorna i sex korta rader vardera.",
                "Bilderna till de två delarna och deras numrerade cirklar görs om för de nya sidorna.",
            ]),
        ]),
        Release(version: "0.2", date: "30 november 2026", intro: "Vaccin-sidan är ombyggd så att den går att läsa med en blick. Resten är som i 0.1.", groups: [
            ReleaseGroup("Vaccin: överblick", [
                "Före: en lång lista under varandra. Nu: tre rutor överst som ger svaret direkt.",
                "”doser tagna” visar antalet givna doser.",
                "”planerad” visar antalet planerade doser och nästa sjukdom med dag, till exempel ”TBE · 2 juni”.",
                "”att göra klart” visar antalet doser som saknar något, i bärnsten.",
            ]),
            ReleaseGroup("Vaccin: Kommande", [
                "”Kommande” är nu ett kort: dagen först, sedan sjukdomen med fet stil, dosens namn och märket ”Planerad av mig”.",
                "Förslag enligt en regel behåller raden ”enligt <regel> · uppdaterad <dag>”.",
            ]),
            ReleaseGroup("Vaccin: Att göra klart", [
                "Varje rad nämner nu sjukdomen; förut stod bara ”Dos 2 av 3 · produkt saknas”.",
                "En bärnstensfärgad bricka säger vad som saknas: ”Produkt saknas” eller ”Dosnummer saknas”.",
                "Knappen ”Fyll i” öppnar dosen direkt.",
                "Kortet visar tre rader; ”Visa alla N” öppnar resten.",
                "En planerad dos som inte är given än ligger inte längre här, utan under ”Kommande”.",
            ]),
            ReleaseGroup("Vaccin: Vaccinationskort", [
                "Ett kort per sjukdom, som det på papper: sjukdomens namn som rubrik och brickan ”N av M doser”.",
                "Till höger står skyddet och raden om nästa dos; tryck där för skyddets detaljer och källor.",
                "Den separata listan ”Skydd” är borta, eftersom skyddet nu står på kortet.",
                "Doserna står i kolumner: Datum, Dos · produkt, Plats och Papper (gem och antal).",
                "De nyaste doserna står överst; tre visas, och ”N äldre doser” öppnar resten.",
                "På iPhone staplas kolumnerna i två rader per dos.",
            ]),
            ReleaseGroup("Vaccin: Inför resa", [
                "”Inför resa” är nu ett litet kort längst ner med länken till 1177.",
            ]),
            ReleaseGroup("Inställningar", [
                "”Importera från Notion” ligger nu direkt under personerna; förut låg den allra sist och var svår att hitta.",
            ]),
            ReleaseGroup("Tecken och guide", [
                "Bärnsten har en enda betydelse: något saknas här, tryck för att fylla i det; det står i ”Tecken i appen”.",
                "Guidens del ”Vaccin” beskriver den nya sidan i sex korta rader.",
                "Bilden till ”Vaccin” och dess numrerade cirklar görs om för den nya sidan.",
            ]),
        ]),
        Release(version: "0.1", date: "30 november 2026", intro: "Första versionen. Allt här är nytt.", groups: [
            ReleaseGroup("Första skärmen", [
                "Ett färgat band för varje del, med en siffra bredvid namnet, till exempel ”9 doser”.",
                "Ni väljer person överst: förnamnet på någon av er, eller ”Vi två” som visar båda.",
                "Raden ”Idag” visar högst tre saker som ska göras och försvinner helt när inget ska göras.",
                "Delar som inte är byggda än syns som bleka band med ordet ”kommer”.",
                "Knappen ”Importera” längst ner tar in papper; på Mac öppnas den också med ⌘I.",
                "Två smala band, ”Profil” och ”Visa på mottagningen”, ligger under de färgade.",
                "En testversion slutar fungera 90 dagar efter att den byggts; från 15 dagar före säger första skärmen det.",
            ]),
            ReleaseGroup("Ta in papper", [
                "”Välj filer”, ”Skanna med kameran” (iPhone och iPad), ”Klistra in” och att släppa filer i fönstret.",
                "Du väljer ”Vems papper?”, men namnet som står på papperet avgör när det går att läsa.",
                "Originalet sparas orört och först, som en vanlig fil i en mapp per person.",
                "Samma fil tas inte in två gånger; den märks ”Finns redan”.",
                "Två papper läses åt gången i bakgrunden, och fönstret kan stängas medan det pågår.",
                "Före sändning läser telefonen själv papperet och svärtar varje personnummer; bara de svärtade sidbilderna skickas till Claude.",
                "Utan nyckel, med läsningen avstängd eller när månadens tak är nått sparas papperet och väntar.",
            ]),
            ReleaseGroup("Kontrollera det som lästes", [
                "Allt som läses sparas som ”Ej bekräftad” tills någon av er har kontrollerat det.",
                "”Bekräfta värden” visar varje värde bredvid ett utklipp ur originalet; tryck för att se hela sidan.",
                "”Ändra” rättar ett värde, och osäkra värden står först med skälet.",
                "”Bekräfta alla” gör alla öppna värden till ”Bekräftad”; ”Senare” stänger utan att ändra.",
                "”Vems är det här?” flyttar papperet och alla dess värden till den andra personen.",
            ]),
            ReleaseGroup("Dokument", [
                "En lista med alla papper: titel, dag, utfärdare, tecken för hur långt de kommit och antal värden.",
                "”Att göra klart” samlar papper som väntar, inte gick att läsa eller har oklara bitar, med ”Försök igen”, ”Löst” och ”Stryk”.",
                "”Läs väntande” läser alla väntande papper på en gång.",
                "Sökning i titel, utfärdare och text, och gemet ”Original” öppnar papperet var du än är.",
            ]),
            ReleaseGroup("Vaccin", [
                "Överst en mening: antal doser och nästa dos.",
                "”Lägg till dos” med produkt, sjukdomar, dag (även bara månad eller år), dosnummer, batchnummer och vaccinatör.",
                "”Planerad av mig” för en dos du själv planerar, som visas under ”Kommande”.",
                "”Vaccinationskort” per sjukdom, och ”Att göra klart” för doser som saknar produkt eller dosnummer.",
                "”Skydd” och nästa dos enligt namngivna regler från 1177, Folkhälsomyndigheten och FASS, alltid med källa och datum.",
                "Finns ingen regel står det ”fråga vaccinationsmottagningen”; en dag gissas aldrig.",
                "Riskområden för TBE i er del av landet, och en påminnelse före fästingsäsongen.",
                "”Visa kort” ger en stor, ren sida; ”Inför resa” länkar till 1177:s checklista.",
            ]),
            ReleaseGroup("Blodvärden", [
                "Värdena står exakt som de är tryckta, med decimalkomma, prefix som ”fP-Glukos” och enhet; inget räknas om.",
                "Grupperade (Blodfetter, Blodsocker, Njurar med flera) och med ”Senaste provet” eller ”Alla värden”.",
                "En mening överst, och ett värde utanför labbets intervall får en romb och orden över eller under referens, aldrig rött.",
                "Diagram per värde med prickar för verkliga mätningar och labbets intervall som en blek yta; olika enheter ritas var för sig.",
                "”Lägg till värde” och ”Ändra” för hand, med förslag på namn.",
                "Ett nytt värde utanför intervallet ligger kvar på Idag tills du har öppnat det.",
                "”Forskning” är dold tills du trycker; inga namngivna intervall är inlagda i 0.1, och för LDL, ApoB och non-HDL kan du skriva in ditt läkarmål.",
                "Träning de tre dygnen före ett prov står bredvid provet när det finns data från en klocka.",
            ]),
            ReleaseGroup("Kondition och kropp", [
                "Fem kort: Vilopuls, VO2max, HRV, Vikt och Blodtryck, var och ett med en mening mot ditt eget värde för ett år sedan.",
                "Aldrig en jämförelse med andra och aldrig ”bra” eller ”dåligt”.",
                "Värden från Garmin och Apple Hälsa, eller ”Lägg till mätning” för vikt och blodtryck (”Hemma” eller ”Mottagning”).",
                "En mätmetod per linje; värden äldre än ett år visas som veckomedianer.",
            ]),
            ReleaseGroup("Tidslinje och Kontakter", [
                "Besök år för år med antal och kostnad per år, och ”Kommande” överst.",
                "”Lägg till besök” med sort, dag, status, läkare eller mottagning, kostnad och anteckning; papper och kvitton som hör till besöket visas på det.",
                "Sök och filtrera på sort.",
                "Kontakter med telefon (ring med ett tryck), adress (öppnas i Kartor), webbadress och anteckning; dubbletter kan slås ihop.",
            ]),
            ReleaseGroup("Profil och Visa på mottagningen", [
                "Profil: namn, födelsedag, personnummer, ”Listad på”, ”Överkänslighet” och ”Läkemedel just nu”, med datum och vem som ändrade.",
                "”Visa på mottagningen”: en stor, lugn sida med överkänslighet, läkemedel, senaste dos per sjukdom och senaste blodprov.",
                "Varje rad visar var uppgiften kommer ifrån, och sidan säger att den inte är en journalhandling.",
                "”Skriv ut” och ”Dela som PDF” ger samma sida på A4.",
            ]),
            ReleaseGroup("Trygghet", [
                "Uppgifterna ligger i en fil i appens mapp i iCloud och slås ihop post för post mellan iPhone, iPad och Mac.",
                "En säkerhetskopia varje dag (60 sparas), läst tillbaka innan den räknas; ”Återställ” sparar först en kopia av hur det ser ut nu.",
                "”Bevisa att kopian går att läsa” jämför en ny kopia med allt som finns.",
                "Ändringsloggen visar vem, när, före och efter, och en tidigare version kan läggas tillbaka.",
                "”Skapa krypterad export” med alla uppgifter, loggen och originalpapperen, ett återställningsblad att skriva ut och ”Öppna ett exportarkiv”.",
                "Lås med Face ID, Touch ID eller enhetens lösenord, och ”Lås igen efter” Direkt, 5, 15 eller 60 minuter.",
                "”Radera en persons uppgifter” visar exakt vad som tas bort och vad som inte kan nås.",
                "Originalmappen väljs en gång per enhet; låset gäller appen, inte den mappen.",
                "Appen skriver aldrig till den delade filen innan den har lästs, och aldrig en tom fil; en ny enhet visar ”Väntar på iCloud …” tills filen har kommit.",
                "En ny enhet börjar bara från noll när du själv väljer ”Det finns inga uppgifter sedan tidigare — börja här”.",
                "En skadad fil ger valen ”Visa säkerhetskopior” och ”Börja om på den här enheten”; den skadade filen sparas bland kopiorna.",
                "Kan enheten inte läsa texten på en sida, och alltså inte dölja personnumret, skickas inget: du ser sidan först och väljer ”Skicka ändå” eller ”Läs inte”.",
                "Radering når inte en enhet som är utan nät; dess filer tas bort när den kommer tillbaka.",
            ]),
            ReleaseGroup("Påminnelser", [
                "En lugn sammanfattning kvällen före, bara med ett antal (”Du har 2 saker i morgon.”) och aldrig vad det gäller.",
                "Tid, per enhet och hur många dagar före en påfyllnadsdos som den nämns väljs i Inställningar.",
            ]),
            ReleaseGroup("Enheter och Notion", [
                "Garmin (en nyckel per person) och Apple Hälsa på iPhone, som bara läses; appen skriver ingenting dit.",
                "En källa per mått, så att två mätmetoder aldrig hamnar på samma linje.",
                "”Importera från Notion” läser en exportfil och gissar ingenting; det som saknas hamnar under ”Att göra klart”.",
            ]),
            ReleaseGroup("Så fungerar det och Nyheter", [
                "Den här guiden, med en bild av den riktiga skärmen per del och ”Tecken i appen”.",
                "Nyheter, med varje version, den nyaste överst.",
            ]),
            ReleaseGroup("Livslängd, översikt och formler", [
                "Fyra kort: Blodvärden, Hjärta och kärl, Kondition och kropp och Biologisk ålder (kortet visar aldrig åldern).",
                "”Kvartalsformulär”: ett per person och kvartal om rökning, sjukdomar formlerna frågar om, medicin, rörelse, sömn och kost; det syns på Idag.",
                "SCORE2 (ESC 2021, region med måttlig risk) för 40–69 år: ”Forskningsbaserad uppskattning: X % risk inom 10 år”, med varje indata listad.",
                "Utanför formelns gränser (till exempel 70 år eller äldre, e-cigarett, tidigare hjärt-kärlsjukdom) står ”Gäller inte för dig”, utan siffra.",
                "Life's Essential 8: varje del för sig och ett medel av de delar som finns; kost räknas inte in utan visas som egen skattning.",
                "Biologisk ålder enligt PhenoAge i hela år, bara när alla nio värden kommer från en provtagning och inget är ett ”<”- eller ”>”-värde.",
                "Ingen felmarginal anges eftersom artikeln inte ger någon, och ingen kurva visas förrän tre provtagningar finns.",
                "”Vad ett blodprov behöver innehålla” listar de nio värdena; ”Bygger på ej bekräftade värden” står där något är obekräftat.",
                "”Kallelser”: program, mottagen, bokad och klar för mammografi, cellprov, tarmcancerscreening, bukaorta och prostatatest.",
            ]),
            ReleaseGroup("Kommer senare", [
                "Hälsoärenden, Läkemedel, Tandvård, Kroppsvård, Sinne, Allergier och Kostnader syns som bleka band med ordet ”kommer”.",
            ]),
        ]),
    ]
}

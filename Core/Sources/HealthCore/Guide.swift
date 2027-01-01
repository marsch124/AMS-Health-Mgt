import Foundation

// "Så fungerar det", "Nyheter" and "Tecken i appen": every text lives here as DATA so a test can check it
// (one sentence per line, at most 140 characters, every Mark listed once). The screens only draw it.
// 🚨 The truth is the code: a line describes only what is really on a screen in this version.

public enum Guide {
    /// The version the app shows and the newest release below must carry (a test checks it).
    public static let appVersion = "1.6.4"
    public static let date = "3 december 2026"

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
            "Bredvid namnet står en siffra, till exempel ”7 doser”.",
            "Dra ett band upp eller ner för att ändra ordningen; alla tretton delar har nu sin egen färg.",
            "Raden ”Idag” visar högst tre saker och är helt borta när inget ska göras.",
            "Knappen ”Importera” tar in papper; kugghjulet uppe till höger öppnar Inställningar.",
            "”Profil” och ”Visa på mottagningen” är två smala band under de färgade.",
            "På Mac eller iPad med tangentbord visar ⇧⌘? alla tangenter i ett fönster: i två kolumner när det finns plats, annars under varandra.",
        ]),
        part("personer", "Ni två och ”Vi två”", "person.2.fill", "kontakter", [
            "Det som visas gäller den du valt överst: förnamnet på någon av er, eller ”Vi två”.",
            "”Vi två” visar båda på en gång, med namnet vid varje rad.",
            "En ny uppgift hör till den som använder enheten när ”Vi två” visas.",
            "Under ”Vem använder appen här” i Inställningar väljer du vem som använder enheten; på Mac finns också ”Öppna det första direkt”.",
            "Namnet skrivs i ändringsloggen vid varje ändring som görs på enheten.",
            "Den andra personen läggs till i Inställningar med ”Lägg till en person till”.",
        ]),
        part("anteckningar", "Anteckningar", "text.badge.checkmark", "", [
            "Ovanför varje längre anteckningsruta står knapparna Fet, Kursiv, Understruken, Genomstruken, Rubrik, Punktlista och Åtgärd.",
            "Gör ord feta, kursiva, understrukna eller genomstrukna med knappen, eller på Mac med ⌘B, ⌘I och ⌘U.",
            "”Rubrik” gör raden större, och ”Punktlista” startar en lista där Retur ger nästa punkt och Retur på en tom punkt avslutar den.",
            "”Åtgärd” gör raden till något att göra; i rutan börjar den med ☐, och efter PARAGON med ☑.",
            "Den grå raden under rutan säger att Retur ger ny rad, att ⌘Retur sparar och att Esc avbryter.",
            "I den sparade anteckningen har en åtgärdsrad knappen ”Lägg i PARAGON”, och sedan står ”Lagd i PARAGON”.",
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
        part("arenden", "Hälsoärenden", "stethoscope", "arenden", [
            "Tre rutor överst: ”pågående”, ”frågor till nästa besök” och ”nästa steg”; de räknar bara pågående ärenden.",
            "Knappen ”Nytt ärende” startar en mapp för en skada, en sjukdom eller något du vill följa.",
            "”Att göra nu” visar ”Inför besöket”, ”Vad sa läkaren?” och steg vars dag har kommit, med knappen ”Markera klar”.",
            "”Pågående” har en rad per ärende; i ärendets mapp ger ”Skriv ut ärendet” hela mappen på A4 eller som PDF.",
            "”Avslutade” visar period, namn och status som du skrev den; 15 rader visas, ”Visa alla N” öppnar resten.",
            "”Egenvård utan ärende” samlar det du gjort för dig själv och som inte hör till något ärende.",
        ]),
        part("vaccin", "Vaccin", "syringe.fill", "vaccin", [
            "Tre rutor överst: ”doser tagna”, ”planerad” med nästa sjukdom och dag, och ”att göra klart” i bärnsten.",
            "”Kommande” visar dag först, sedan sjukdom med fet stil, dosen och ”Planerad av mig”; en regel står med källa och datum.",
            "”Att göra klart” har en bärnstensbricka och ”Fyll i” per dos; ”Fyll i flera” ger samma produkt åt alla doser du kryssar för.",
            "”Vaccinationskort” är ett kort per sjukdom med doserna i kolumner, de nyaste först; ”N äldre doser” öppnar resten.",
            "Skyddet och nästa dos står till höger på kortet; tryck där för skyddets detaljer och källor, alltid enligt en namngiven regel.",
            "Längst ner ligger ”Inför resa” med länken till 1177; ”Lägg till dos” skriver in en ny dos.",
        ]),
        part("lakemedel", "Läkemedel", "pills.fill", "lakemedel", [
            "Tre rutor överst: ”används nu”, ”kvar att ta idag” och ”recept går ut snart”.",
            "Knappen ”Lägg till läkemedel” samlar recept, receptfria, växtbaserade medel och kosttillskott i en lista.",
            "”Idag” har en rad per läkemedel och tillfälle med ”Tagit”, ”Senare” och ”Hoppa över”; ”Ångra” tar tillbaka.",
            "”Används nu” visar dos, tider och sort; för recept också uttag kvar och giltig till; tryck på namnet för detaljer.",
            "”Recept” säger att 1177 kräver BankID, så uttag kvar och giltig till skriver du själv; ”Jämfört idag” sparar dagen.",
            "Sist kommer ”Används inte nu” och ”Källor och hjälp”; appen kontrollerar aldrig krockar mellan läkemedel.",
        ]),
        part("sinne", "Sinne", "brain.head.profile", "sinne", [
            "Tre rutor överst: ”samtal”, ”i dagboken” och ”formulärsvar”; de räknar bara det som är skrivet.",
            "Två lika stora knappar: ”Skriv i dagboken” i full färg och ”Nytt samtal”.",
            "”Hur känns det just nu?” har fem ord, från Tungt till Riktigt bra; ett tryck sparar ordet, och inget räknas.",
            "”Dagbok” är dina egna rader med dag och klockslag; fem visas, och ”Visa alla N” öppnar resten.",
            "”Samtal” är samma besök som i Tidslinje; ”Inför samtalet” i kortet samlar det du skrivit sedan förra samtalet.",
            "”Det som stressar” och ”Det som lugnar” är två listor du skriver själv; på en bred Mac står de i en kolumn till höger.",
            "”Sömn och HRV” visar sömnen de senaste 7 nätterna och HRV bredvid varandra, utan att säga vad som orsakar vad.",
            "”Formulär för vården” visar summan som på pappret, till exempel ”7 av 27”, utan färg och utan bedömning.",
            "”Vem kan jag ringa?” har ringlänkar till 112, 1177 och jourerna, med källa och dagen uppgiften kontrollerades.",
        ]),
        part("tandvard", "Tandvård", "mouth.fill", "tandvard", [
            "Tre rutor överst: ”besök”, ”åtgärder” och ”kr senaste 12 månaderna”, det som tandläkarbesöken kostade.",
            "Två lika stora knappar: ”Lägg till åtgärd” skriver in något som gjorts, ”Lägg till besök” ett tandläkarbesök.",
            "”Tandkarta” har 32 tänder, din högra sida till vänster; ”Har historik” är tonad, ”Finns inte” streckad och ”Vald tand” i full färg.",
            "Tryck på en tand för att se dess historik under kartan, med knapparna ”Lägg till åtgärd på tand N” och ”Ändra tanden”.",
            "”Besök” är samma som i Tidslinje, med kostnad och gem; varje besök har ”Lägg till åtgärd”, och ett tryck öppnar besöket.",
            "”Tandvårdsstöd — ungefär” lägger ihop det du skrivit av från kvittona, med källa och datum; vad du får tillbaka räknar Försäkringskassan.",
        ]),
        part("kroppsvard", "Kroppsvård", "figure.arms.open", "kroppsvard", [
            "Tre rutor överst: ”behandlingar”, ”övningar i gång” och ”kr senaste 12 månaderna”; ”Dagen efter” står överst när något väntar.",
            "”Visa för behandlaren” visar smärtlinjen och fem behandlingar; ”Skriv ut” ger en A4-sida, på Mac också som PDF; ”Klar” stänger.",
            "”Kroppskarta” har 34 namngivna ställen; på Mac står kartan till vänster och det valda ställets historik till höger.",
            "Färgen är senaste smärtan 0–10, och grått är ”Har historik”; tryck på ett ställe för dess smärta över tid.",
            "”Hemövningar” har ”Bocka av” eller ”Gjord idag”, ”4 av 7 dagar senaste veckan” och ”Påminnelse” en gång om dagen.",
            "”Behandlingar” är samma besök som i Tidslinje, med ställen, smärta före och efter, dagen efter och kostnad.",
        ]),
        part("hud", "Hud", "hand.raised.fill", "hud", [
            "Tre rutor överst: ”märken följs”, ”besvär pågår” och ”solbrännor i år”; ”Dags för hudkollen” står överst när det är dags.",
            "Två knappar: ”Nytt märke” och ”Nytt besvär”; kortet ”UV idag” visar dagens UV-index där du är och nästa dag med stark sol.",
            "”Hudkarta” är samma ställen som i Kroppsvård; siffran på ett ställe är antalet märken, starkare färg är ”Besvär nu”.",
            "Tryck på ett märke för fotona sida vid sida; ”Ta nytt foto” på iPhone visar förra fotot svagt över kameran.",
            "”Jämför med Claude” beskriver vad som skiljer två foton och går igenom A till E; det är aldrig en bedömning.",
            "”Sol” har din hudtyp, solbrännor och solskydd; ”Visa för hudläkaren” samlar allt på en sida att skriva ut.",
        ]),
        part("kost", "Kost", "fork.knife", "kost", [
            "Tre rutor överst: ”måltider, 7 dagar”, ”dagar skrivna, 14 dagar” och ”kosttillskott”; på Idag står aldrig något från Kost.",
            "Två knappar: ”Ny måltid” med dag, tid, slag, några ord, plan, symtom och foto, och ”Min matplan” med dina egna rader.",
            "Kortet ”Big 12S” har tre länkar som öppnar din egen Big 12S-app; inget kopieras hit.",
            "”Dagbok” visar de senaste 14 dagarna, och raden ”Det jag skrivit efter maten” räknar bara det du själv skrev.",
            "Ett foto läser Claude bara när du ber om det: vad som syns, och ”stämmer”, ”stämmer inte” eller ”kan inte ses” per planrad.",
            "Längre ner: ”Kost på ordination”, ”Näringsvärden”, ”Kosttillskott”, ”Vikt” och ”Visa för dietisten” att skriva ut.",
        ]),
        part("somn", "Sömn", "moon.zzz.fill", "somn", [
            "Tre rutor och två knappar: ”Nytt problem” i full färg, ”Ny anteckning om snarkning” med ram; en grå sömnrad kan stå på Idag.",
            "”Senaste natten” visar timmarna mot ditt mål som ett streck, stadierna och Garmins små siffror; ”Ändra målet” börjar på 7 timmar.",
            "”Senaste 7 nätterna” är en stapel per natt, bara i grått; en kort natt får ingen färg.",
            "Bara hos första personen: ”Från Morgonrutinen” visar nätterna din Morgonrutin-app skrev, drömmar bakom en pil.",
            "”Sömnproblem” och ”Snarkning och andning” samlar problem, det du provat och hjälpmedel som CPAP och bettskena.",
            "Längst ner: veckonotisen, reglaget ”Visa sömnraden på Idag” och ”Visa för läkaren”; raden på Idag kommer vid minst 3 korta nätter.",
        ]),
        part("horsel", "Hörsel", "ear.fill", "horsel", [
            "Tre rutor överst och två knappar: ”Nytt hörseltest” i full färg och ”Ny anteckning” med ram; på Idag står aldrig något från Hörsel.",
            "”Senaste hörseltest” ritar ett audiogram: vänster öra som ett ✕ med linje, höger öra som en ring med linje, 0 dB överst.",
            "Under ritningen står värdena i siffror, snittet per öra, taluppfattningen och ändringen sedan det första provet.",
            "”Alla hörseltest” och ”Hörapparater” visar proven, apparaterna, skötseln och garantin som en grå notering.",
            "”Tinnitus och öronbesvär” och ”Buller och hörselskydd” är dina egna anteckningar, med vad du provat.",
            "”Egen tonkoll” är en grov koll med dina hörlurar på iPhone; ”Visa för audionomen” gör en A4-sida att skriva ut.",
        ]),
        part("ogon", "Ögon", "eye.fill", "ogon", [
            "Tre rutor överst och två knappar: ”Nytt synprov” i full färg och ”Ny anteckning” med ram; på Idag står aldrig något från Ögon.",
            "”Senaste synprov” har kolumnerna vänster och höger med vanliga siffror och ett litet ögonmärke; ingen ritning, inget betyg.",
            "Under står ändringen sedan första provet, och en grå notering när nästa kontroll närmar sig.",
            "”Alla synprov” visar optikerns prov först; dina egna har märket ”Egen synkoll”.",
            "”Glasögon och linser”, ”Ögonbesvär” och ”Skärm och vila” är dina egna anteckningar; 20-20-20 är bara en grå rad.",
            "”Egen synkoll” är en grov bokstavskoll på skärmen, med storlek efter din skärm; ”Visa för optikern” gör en A4-sida att skriva ut.",
        ]),
        part("allergier", "Allergier", "allergens.fill", "allergier", [
            "Tre rutor överst: ”överkänsligheter”, ”på nödkortet” och ”ej ifyllt på nödkortet”, den sista i bärnsten när något saknas.",
            "Två lika stora knappar: ”Lägg till överkänslighet” i full färg och ”Visa nödkortet” med ram.",
            "Kortet ”Nödkort” visar kortets första rader och om det öppnas utan upplåsning; ”Ändra nödkortet” och ”Medicinskt ID” ligger under.",
            "Varje typ har ett eget kort med ämne, reaktion, visshet och ”På nödkortet”; allergi, intolerans och biverkning hålls isär.",
            "”Adrenalinpenna” har en rad per penna och när den går ut; inom 30 dagar står ”Att göra”, efter datumet rött ”gick ut”.",
            "”Läkarens plan” är planen avskriven från pappret, med pappret bredvid; appen skriver aldrig en plan själv.",
            "”Tidigare, gäller inte längre” sparar det som inte gäller längre som historik, och det står aldrig på nödkortet.",
            "”Pollen i Norrköping” visar prognosen från pollenrapporten.se oförändrad, med nivåns ord; utanför säsong säger kortet det.",
            "”Källor och hjälp” har länkar med den dag de kontrollerades; appen jämför aldrig en överkänslighet med dina läkemedel.",
        ]),
        part("nodkort", "Nödkort och Medicinskt ID", "cross.case.fill", "allergier", [
            "Huvudet i delens färg har ordet ”NÖDKORT”, namnet stort och födelsedag och språk.",
            "Under huvudet står ”Överkänslighet” i den största texten, med ”ANAFYLAXI” först när du satt det.",
            "Små kort står i den ordning en ambulans läser dem: adrenalinpenna, tillstånd, blodförtunnande, läkemedel, implantat, viktigt att veta.",
            "Det som inte är ifyllt står som ”Ej ifyllt” i grått, aldrig som ”Inga”.",
            "Nödkontakterna har sitt nummer som en ringlänk, och blodgruppen står sist och liten.",
            "”Skriv ut” ger kortet på A4, ”Medicinskt ID …” ger texter att kopiera till Apples Medicinskt ID, och ”Klar” stänger.",
            "Från låssidan öppnas samma kort med bara ”Klar”, och det visar aldrig anteckningar, papper, planens text eller antal pennor.",
        ]),
        part("kostnader", "Kostnader", "banknote.fill", "kostnader", [
            "Tre rutor överst: ”kr senaste 12 månaderna” och ”kvar till frikort” för vård och för läkemedel; ”Vi två” ger ett block per person.",
            "Två lika stora knappar: ”Nytt apoteksköp” och ”Läs kvitto”; under dem de små ”Ny kostnad” och ”Kvitton för ersättning”.",
            "Det som lästs har märket ”Från kvittot”; ett tryck visar var på fotot det stod, och inget sparas före Spara.",
            "Korten ”Högkostnadsskydd, vård” och ”läkemedel” säger ”ungefär” hur mycket som är betalt, med en list och periodens dagar.",
            "”Alla kostnader” har dag, vad, typ, ”Räknas” och belopp; chips väljer typ, och ett tryck öppnar raden.",
            "”Kvitton för ersättning” gör en PDF med valda kostnader och kvitton, till exempel för en försäkring.",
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
            "Under besöken står bara en grå rad: Hälsoärenden och egenvård finns nu under Hälsoärenden, läkemedel under Läkemedel.",
            "Kontakter har rutor och kolumner för namn, telefon, adress och webb; två med samma namn kan slås ihop.",
        ]),
        part("visa", "Profil och Visa på mottagningen", "rectangle.portrait.and.arrow.forward", "tidslinje", [
            "Överst väljer du person, och tre rutor visar ålder, dagar sedan översyn och ”uppgifter saknas”.",
            "Knappen ”Ändra profil” står bredvid rutorna på Mac och under dem på iPhone.",
            "Kortet med namnet visar Född, Personnummer när det finns och Listad på; en bärnstensbricka säger vad som saknas.",
            "”Frågas vid varje besök” har Överkänslighet från Allergier och Läkemedel från Läkemedel; din gamla rad står under, ”Egen rad från förr”.",
            "”Visa på mottagningen” följer läkarens ordning: besvär, läkemedel, överkänslighet, blodprov, sedan sist, frågor, vaccin.",
            "Läkemedlen visar ”Tagit 12 av 14 gånger de senaste 14 dagarna”; ”Skriv ut” och ”Dela som PDF” ger samma sida på A4.",
        ]),
        part("trygg", "Era uppgifter är säkra", "lock.shield.fill", "livslangd", [
            "Uppgifterna ligger i en fil i appens mapp i iCloud och slås ihop post för post mellan era enheter.",
            "Appen skriver aldrig till filen innan den har lästs; så länge visar den ”Väntar på iCloud …” och ”Försök igen”.",
            "Är filen skadad väljer du ”Visa säkerhetskopior” eller ”Börja om på den här enheten”; den skadade filen sparas.",
            "En säkerhetskopia görs varje dag och läses tillbaka, och ändringsloggen visar vem, när, före och efter.",
            "Kan enheten inte läsa en sida, och alltså inte dölja personnumret, skickas inget förrän du sett den.",
            "”Årligt bevis” under Säkerhetskopior läser en gång om året tillbaka en ny kopia och varje originalpapper, och säger vad som inte stämmer.",
            "”Exportera för vården” gör en patientsammanfattning för en person som en .json-fil i vårdens format; filen är inte krypterad.",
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
            "Kroppskartans fyra utseenden, ”Valt ställe” och de tre ”Dagen efter” har varsitt tecken här; bocken är ”Klar”.",
            "Listan nedan är hela uppsättningen.",
        ]),
        part("inte", "Vad appen inte gör", "hand.raised.fill", "", picture: false, [
            "Appen visar era egna uppgifter och publicerade källor med datum.",
            "Den ger aldrig personliga medicinska råd och föreslår ingen behandling.",
            "Den säger aldrig om ett värde är bra eller dåligt, utan jämför bara med ditt eget tidigare värde.",
            "Appens nödkort syns inte på iPhones egen låsskärm; där syns bara Apples Medicinskt ID, som appen inte kan skriva i.",
            "Fyll i det i appen Hälsa: tryck på din bild uppe till höger och välj Medicinskt ID; Allergier har texterna att kopiera.",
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
        .selected: "En rad du har kryssat för i ett formulär. En tom ruta är inte vald; ☐ och ☑ i en anteckning betyder inte Vald, se Åtgärd.",
        .noteAction: "En rad i en anteckning som du kan lägga i PARAGON; i skrivrutan börjar den med ☐. Den är inte lagd där än.",
        .noteActionSent: "Raden är lagd i PARAGON:s inkorg; i skrivrutan börjar den med ☑. Appen ändrar den inte där.",
        .onCard: "Uppgiften står på nödkortet, som kan öppnas utan att låsa upp appen.",
    ]
    /// 0.9: the one place the ring and the red mark also mean a date on an adrenaline pen.
    static let penMeaning = " Vid en adrenalinpenna: ringen är de 30 dagarna före månaden som står tryckt på pennan, och rött är när den har gått ut."

    public static func meaning(of mark: Mark) -> String {
        let base = meaningOverrides[mark] ?? mark.meaning
        return mark == .due || mark == .overdue ? base + penMeaning : base
    }

    /// The Swedish word for each part's colour.
    static let colourWords: [String: String] = [
        "arenden": "blå", "vaccin": "grön", "kroppsvard": "orange", "lakemedel": "violett", "sinne": "indigo", "tandvard": "rosa",
        "allergier": "senapsbrun", "livslangd": "plommon", "dokument": "stålblå", "tidslinje": "nötbrun", "kontakter": "lövgrön", "kostnader": "blåviolett", "hud": "terrakotta", "kost": "himmelsblå", "somn": "vinröd", "horsel": "skogsgrön", "ogon": "olivgul",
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
        // 0.8 Sinne: the five feeling words and the print button. Marks of their own screens, not `Mark` cases: they carry no state.
        for f in Feeling.all {
            out.append(Sign(kind: .mark, symbol: f.symbol, dayHex: nil, nightHex: nil, name: f.word, meaning: "Hur det kändes: ett ord du tryckte på, aldrig en siffra. Säger inget om bra eller dåligt.", mark: nil))
        }
        // 0.9 Allergier: signs of the part's own screens. None carries a colour that grades anything.
        out.append(Sign(kind: .mark, symbol: "ellipsis.rectangle", dayHex: nil, nightHex: nil, name: "Ej ifyllt", meaning: "Du har inte skrivit något här, och det betyder inte ”inga”. På nödkortet står ordet i grått.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "bold", dayHex: nil, nightHex: nil, name: "Anafylaxi", meaning: "Ett ord i fet stil som du själv ställer in när vården har använt det om en reaktion. Appen avgör det aldrig, och det är aldrig rött.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "calendar", dayHex: nil, nightHex: nil, name: "Pennan går ut …", meaning: "Grå rad med månaden som står tryckt på pennan, mer än 30 dagar bort. Det är ett datum, ingen uppmaning.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "circle.fill", dayHex: nil, nightHex: nil, name: "Pollenprick", meaning: "En prick för nivån i Norrköpings pollenprognos, alltid med nivåns eget ord, till exempel ”Höga”. Den säger inget om dig.", mark: nil))
        // 1.0 Årligt bevis: signs of the proof's own screens. The tick in the report is the existing "Klar"; amber is still only "something is missing".
        out.append(Sign(kind: .mark, symbol: "checkmark.shield", dayHex: nil, nightHex: nil, name: "Dags för årligt bevis", meaning: "Raden på Idag när det är dags att läsa tillbaka kopian och originalpappren. Den tas bort när beviset körts.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "exclamationmark.triangle.fill", dayHex: nil, nightHex: nil, name: "Stämmer inte", meaning: "Bara i beviset, i bärnsten: ett originalpapper saknas eller har ändrats. Titlarna står under raden.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "info.circle", dayHex: nil, nightHex: nil, name: "Bara räknat", meaning: "Bara i beviset: pappret finns men kunde inte läsas här, eller kunde bara räknas. Det är inget fel.", mark: nil))
        // 1.1 Hud: the looks of the skin map and the photo ghost.
        out.append(Sign(kind: .mark, symbol: "number.square.fill", dayHex: nil, nightHex: nil, name: "Har märken", meaning: "På hudkartan: ljus terrakotta med en siffra. Siffran är antalet märken du följer på stället.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "square.fill", dayHex: nil, nightHex: nil, name: "Besvär nu", meaning: "På hudkartan: stark terrakotta. Ett hudbesvär pågår på stället. Säger inget om hur illa det är.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "square", dayHex: nil, nightHex: nil, name: "Valt ställe (hudkartan)", meaning: "På hudkartan: ställe med tjock ram. Dess märken står under kartan.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "camera.filters", dayHex: nil, nightHex: nil, name: "Spöke", meaning: "I kameran på iPhone: förra fotot av märket, svagt ovanpå, så att du tar det nya från samma håll.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "printer", dayHex: nil, nightHex: nil, name: "Skriv ut", meaning: "Skriver ut sidan på A4; på Mac kan du också spara den som PDF.", mark: nil))
        // 1.2 Kost: quiet signs. Nothing here has a colour, and none is counted.
        out.append(Sign(kind: .mark, symbol: "list.bullet.clipboard", dayHex: nil, nightHex: nil, name: "Plan-ordet", meaning: "På en måltid: ”Enligt min plan” eller ”Utanför min plan”, som du själv valde. Det har ingen färg och räknas aldrig.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "tag", dayHex: nil, nightHex: nil, name: "Det jag skrivit efter maten", meaning: "Små knappar med ord för det du själv kände, som ”Orolig mage” och ”Mådde bra”. Appen säger aldrig att maten orsakade något.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "photo", dayHex: nil, nightHex: nil, name: "Har foto", meaning: "En liten bild på en måltid i dagboken: den har ett foto, som bara ligger i appen.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "checkmark", dayHex: nil, nightHex: nil, name: "Fotot mot planen", meaning: "Efter att Claude läst ett foto: en bock, ett kryss eller ett frågetecken med sitt ord (stämmer, stämmer inte, kan inte ses) vid varje planrad. Ingen färg, ingen poäng.", mark: nil))
        // 1.3 Sömn: quiet signs. Nothing here is red or amber, and no night is scored.
        out.append(Sign(kind: .mark, symbol: "target", dayHex: nil, nightHex: nil, name: "Målstrecket", meaning: "Timmarna du sov mot ditt eget mål, i Sömns egen färg. Strecket ändrar aldrig färg, och mer än målet är bara fullt.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "chart.bar", dayHex: nil, nightHex: nil, name: "Stapel per natt", meaning: "Timmar en natt, i grått mot Sömns färg. Talet under är dagen du vaknade. En kort natt får ingen färg.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "sunrise", dayHex: nil, nightHex: nil, name: "Från Morgonrutinen", meaning: "Nätter som din egen Morgonrutin-app skrev: hur natten kändes i ord, tider och drömmar bakom en pil. Ingen färg och inget betyg, och Garmins siffror blandas inte in.", mark: nil))
        // 1.4 Hörsel: quiet signs. Nothing here is red or amber, and no test is scored.
        out.append(Sign(kind: .mark, symbol: "xmark", dayHex: nil, nightHex: nil, name: "Vänster öra (✕)", meaning: "På audiogrammet: vänster öras värden som ett kryss på en linje, i Hörsels färg. Inget betyg, ingen färg efter hur värdena ser ut.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "circle", dayHex: nil, nightHex: nil, name: "Höger öra (○)", meaning: "På audiogrammet: höger öras värden som en ring på en linje, i en ljusare ton av Hörsels färg. Ringen och krysset skiljer öronen åt, inte bra och dåligt.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "headphones", dayHex: nil, nightHex: nil, name: "Egen tonkoll", meaning: "Ett prov du gjort själv i appen med dina egna hörlurar. Det är en grov siffra, inte ett hörseltest, och ger ingen diagnos.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "shield", dayHex: nil, nightHex: nil, name: "Garantinotering", meaning: "En grå rad på en hörapparat, till exempel ”Garantin går ut om 41 dagar”. Bara en notering, aldrig en varning.", mark: nil))
        // 1.5 Ögon: quiet signs. Nothing here is red or amber, and no test is scored.
        out.append(Sign(kind: .mark, symbol: "eye", dayHex: nil, nightHex: nil, name: "Ögonmärke (vänster och höger)", meaning: "Över varje kolumn i ”Senaste synprov”: det lilla ögat visar vilket öga siffrorna gäller, i Ögons färg. Inget betyg, ingen färg efter hur siffrorna ser ut.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "textformat.size", dayHex: nil, nightHex: nil, name: "Egen synkoll", meaning: "Ett prov du gjort själv i appen med bokstäver på skärmen. Det är en grov siffra, inte ett synprov, och ger ingen diagnos.", mark: nil))
        out.append(Sign(kind: .mark, symbol: "text.alignleft", dayHex: nil, nightHex: nil, name: "Grå notering i Ögon", meaning: "En grå rad, till exempel att nästa kontroll är om 40 dagar, att glasögon snart ska bytas eller 20-20-20-tipset. Bara en notering, aldrig en varning och ingen notis.", mark: nil))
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
        Release(version: "1.6.4", date: "1 januari 2027", intro: "Sök i varje lång lista. Inget annat har ändrats. Dataformatet är detsamma (13).", groups: [
            ReleaseGroup("Nytt: sök där du väljer ur en lång lista", [
                "Före: långa listor öppnades som en meny, och du fick bläddra. Nu: listan har en sökruta överst, och du kan börja skriva direkt. Stora och små bokstäver, prickar och accenter spelar ingen roll.",
                "Under namnet står det som skiljer två lika namn åt, till exempel vem besöket var hos eller läkemedlets styrka. Sökningen hittar det också.",
                "På Mac: piltangenterna och Enter väljer, Escape stänger bara listan.",
            ]),
            ReleaseGroup("Listorna som fick sökning", [
                "Besök: ”Ställd vid besök” i ett ärende, ”Gavs vid” för en övning och ”Vid besök” i Tandvård.",
                "Koppla ett besök: före stod alla besök under varandra. Nu står de kvar där, med en sökruta överst på samma sida. ”Avbryt” står bredvid sökrutan.",
                "Ärenden: ”Ärende” i en ny fråga, och ”Hör till ärende” för ett besök, ett läkemedel och en ordination.",
                "Läkemedel: i en kostnad, på raderna i ett kvitto, i ”Det jag provat” (Sömn) och i ”Det du använde” (Hud).",
                "Vaccin: ”Förslag” på produkt och ”Skyddar mot”, för en dos och för flera doser. Skriv till exempel TBE för att hitta rätt produkt.",
                "”Sort” för ett besök, ”Ställe” när du skriver in smärta, ”Listad på” i Profil och ”Sort” i Ändringsloggen.",
                "Tidigare behandlare och tidigare kontakt: knappen bredvid namnet i Kroppsvård och Sinne.",
            ]),
            ReleaseGroup("Rättat", [
                "Ett läkemedel, ett ärende eller en kontakt som du valt men som inte längre finns visades som en tom rad. Nu säger raden att det inte finns längre, och inget ändras förrän du väljer något annat.",
                "Ett tryck på kanten av en ruta börjar också skriva i den.",
            ]),
        ]),
        Release(version: "1.6.3", date: "31 december 2026", intro: "En Garmin-nyckel räcker för tre appar. Inget annat har ändrats. Dataformatet är detsamma (13).", groups: [
            ReleaseGroup("Nytt: nyckeln från AMS Triathlon Training", [
                "Under Inställningar › Enheter finns knappen ”Använd nyckeln från AMS Triathlon Training”, när en nyckel finns där. Välj den en gång, för en av er; det gäller sedan på alla enheter.",
                "En ny nyckel i AMS Triathlon Training eller AMS Try It följer med hit av sig själv. Före: nyckeln skrevs in i den här appen på varje enhet.",
                "Appen frågar först vems nyckel det är, så att ingen får den andras värden.",
                "”Ta bort nyckeln” slutar bara använda den här; den finns kvar i de andra apparna.",
            ]),
            ReleaseGroup("Rättat: varje ruta att skriva i syns", [
                "Mac: rutorna för nycklar och lösenfraser hade ingen ram och syntes inte när de var tomma. Nu har de en ram, och Garmin-rutan säger ”Klistra in nyckeln här”.",
                "iPhone: många rader visade bara ett namn, till exempel Styrka eller Dos, men inte var man skriver. Nu har varje ruta en ram.",
            ]),
        ]),
        Release(version: "1.6.2", date: "26 december 2026", intro: "Säkrare påminnelser. Inget annat har ändrats. Dataformatet är detsamma (13).", groups: [
            ReleaseGroup("Rättat: påminnelser går inte förlorade", [
                "Före: appen tog bort alla påminnelser och lade sedan in dem igen. Stängdes appen just då kunde en påminnelse försvinna tills appen öppnades nästa gång. Nu: varje påminnelse byts ut på sin plats, och bara de som inte längre gäller tas bort.",
                "Före: om iCloud inte hade svarat och enheten inte hade något eget sparat togs påminnelserna bort. Nu: de ligger kvar tills appen har läst uppgifterna.",
                "Före: en påminnelse som kom medan appen var öppen visades inte. Nu: den visas även då.",
                "Före: när du tillät påminnelser, eller slog på ”Visa på den här enheten”, lades bara kvällens sammanfattning in genast. Nu: alla sorter läggs in genast, även läkemedel och övningar.",
                "Före: veckonotisen om sömn togs bort om Garmin inte svarade. Nu: den ligger kvar.",
            ]),
            ReleaseGroup("Nytt: appen säger till", [
                "Formuläret för ett läkemedel med ”Påminn vid klockslaget” säger om påminnelser är avstängda på enheten. Är enheten inte tillfrågad än finns knappen ”Tillåt påminnelser”. Före: ingenting syntes.",
                "Om en påminnelse inte kunde ändras säger appen det, och varför. Raden står kvar under Påminnelser i Inställningar tills det fungerar igen. Gäller det läkemedel står den även på Läkemedel.",
            ]),
        ]),
        Release(version: "1.6.1", date: "25 december 2026", intro: "Fyra delar har fått starkare färger. Inget annat har ändrats. Dataformatet är detsamma (13).", groups: [
            ReleaseGroup("Ändrat: starkare färger på fyra delar", [
                "Dokument: före skiffergrå, nu stålblå.",
                "Tidslinje: före mörkbrun, nu nötbrun. Brunt utan orange ton, så att det inte liknar bärnstensfärgen för ”något saknas”. Profil har samma färg.",
                "Kontakter: före olivgrön, nu lövgrön.",
                "Kostnader: före gråbrun, nu blåviolett.",
                "Färgen följer med överallt där delen syns: bandet på första skärmen, huvudbandet och knapparna på delens sida, och kort på andra sidor som handlar om delen.",
                "Vit text på de nya färgerna går fortfarande bra att läsa, dag och natt.",
            ]),
            ReleaseGroup("Inte ändrat", [
                "De andra tretton delarnas färger, rött för ”Försenad” och bärnsten för ”något saknas”.",
                "Bilderna i Så fungerar det visar ännu de gamla färgerna. De tas om efter årsskiftet.",
            ]),
        ]),
        Release(version: "1.6", date: "25 december 2026", intro: "Hela appen har fått ett nytt utseende: den öppna pärmen. Inget innehåll, ingen knapp och ingen funktion har ändrats. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Nytt utseende: varje del är en färgad flik", [
                "Före: varje sida var vita rutor på vit botten. Delens färg fanns bara i rubriker och knappar, och de tre siffrorna överst stod i tre grå rutor.",
                "Nu: sidan öppnas med ett huvudband fyllt med delens färg. De tre siffrorna står i vitt på bandet, den första ett steg större, och delens symbol syns svagt i hörnet.",
                "En siffra som ber om något (bärnsten: något saknas) står på en vit platta i bandet, så att den syns direkt.",
                "Huvudknappen har samma färg som bandet, med en mjuk skugga i sin egen färg.",
            ]),
            ReleaseGroup("Nytt: varje kort har sin egen färg", [
                "Före: alla kort på en sida hade samma färg i rubriken, så en hel sida blev en enda färg.",
                "Nu: varje kort har ett litet färgmärke med sin symbol, rubriken i samma färg och en ljus ton bakom rubriken.",
                "Ett kort som handlar om en annan del bär den delens färg: piller är alltid Läkemedels violetta, ett dokument alltid Dokuments skiffergrå. Övriga kort får en av tio starka färger, och samma slags kort har samma färg på alla sidor.",
                "Kortens färger skiljer bara korten åt. Knappar och länkar på sidan har kvar delens färg. Rött betyder fortfarande bara Försenad och bärnsten bara att något saknas.",
            ]),
            ReleaseGroup("Ändrat: första skärmen", [
                "Flikarna: symbolen står nu på en egen mörkare platta och namnet i rundad stil.",
                "Före fanns inget som visade vilken del som var öppen på Mac och iPad. Nu sticker den öppna fliken ut 10 punkter, har en skugga i sin färg och en fylld pil.",
                "Idag är nu ett vitt kort med en blå kant till vänster, och varje rad har delens färgmärke. Före: en grå ruta.",
                "Profil och Visa på mottagningen är vita med blå ram, och fyllda med midnattsblått när de är öppna. Före: grå.",
            ]),
            ReleaseGroup("Ändrat: botten, djup och rörelse", [
                "Botten är blåtonat papper på dagen och djupt marinblå på natten. Före: vitt och svart. På en dels sida är bottnen lätt tonad i delens färg.",
                "Korten ligger ovanpå bottnen med en tunn kant och, på dagen, en mjuk skugga.",
                "Små knappar (Ändra, Fyll i) är fyllda med en ljus ton av delens färg. Före: bara en ram. Den andra knappen bredvid en huvudknapp har ljus ton och ram.",
                "Knappar sjunker en aning när de trycks och ljusnar under pekaren på Mac. Rader som går att välja får en svag ton under pekaren, och den valda raden har delens färg med ett streck till vänster.",
                "När en del öppnas glider sidan upp 8 punkter på en kvarts sekund. Med ”Minska rörelse” påslaget står den still.",
            ]),
            ReleaseGroup("Ändrat: text, hörn och avstånd", [
                "Rubriker, siffror och knappar står i rundad stil. Löptexten är som förut, och alla storlekar är Apples egna, samma som före.",
                "Rubriker mellan grupper av kort står i fet stil i delens färg med en tunn linje efter. Före: samma ord utan linje.",
                "Hörnen är 14 punkter (före 12). Sidans kant är 12 punkter (före 16), så mer får plats på bredden.",
                "Låssidan är midnattsblå, som appens symbol, med en vit knapp. Före: vit med plommonfärgad knapp.",
                "På iPhone och iPad döljs telefonens egen rad med klocka och batteri medan appen är låst: den är mörk på dagen och gick inte att läsa på det midnattsblå.",
                "Appens egen färg för reglage och länkar i Inställningar är blå. Före: plommon.",
            ]),
            ReleaseGroup("Inte ändrat", [
                "Inget innehåll, ingen ordning, ingen knapp och ingen funktion har ändrats. Inget tecken har fått ny betydelse, och inget i dina uppgifter ändras.",
                "Bilderna i Så fungerar det och listan Tecken i appen visar ännu det gamla utseendet. De görs om efter den 31 december.",
            ]),
        ]),
        Release(version: "1.5.9", date: "21 december 2026", intro: "AMS Walk Through visar nu dagens läkemedel från Health Mgt. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Nytt: siffran till Walk Throughs tavla", [
                "Före: Walk Throughs tavla visste inget om Health Mgt.",
                "Nu: på iPhone och iPad skickar appen en liten fil till Walk Through: hur många av dagens läkemedelsdoser som är tagna (till exempel ”2 av 3”), nästa dos, försenade rader på Idag, recept som håller på att ta slut och nästa bokade besök. Båda personerna räknas ihop.",
                "Rutan lyser upp när en dos med klockslag har passerat utan att vara kryssad, eller när något på Idag är försenat. Walk Throughs steg bockas av när allt för dagen är klart.",
                "Filen innehåller aldrig namn på läkemedel, besök eller personer, bara antal, klockslag och dagar. Den ligger i din egen iCloud. Inget ändras i dina uppgifter.",
            ]),
        ]),
        Release(version: "1.5.8", date: "8 december 2026", intro: "Fönstret ”Alla tangenter” passar nu på iPhone och på en stående iPad. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Rättat: fönstret Alla tangenter", [
                "Före: på en iPhone var fönstret avklippt till vänster och höger, och på en stående iPad bredvid sidofältet var det avklippt till höger.",
                "Nu: på en iPhone står korten under varandra och rullar om de är höga. På en bred iPad står de i två kolumner som förut. Mac-fönstret är oförändrat.",
                "Inget tecken ändrar betydelse, och inget i dina uppgifter ändras.",
            ]),
        ]),
        Release(version: "1.5.7", date: "8 december 2026", intro: "Så fungerar det börjar med en rad som öppnar appens kurs. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Nytt: kursen", [
                "Före: Så fungerar det började med meningen om bilderna. Nu: första raden är ”Kurs: lär dig appen på en övningsskärm”. Tryck på den, så öppnas appens kurs i webbläsaren: en övningsskärm där du prövar varje del utan att röra dina egna uppgifter.",
                "Inget tecken ändrar betydelse, och inget i dina uppgifter ändras.",
            ]),
        ]),
        Release(version: "1.5.6", date: "3 december 2026", intro: "Tangenten för alla tangenter är nu ⇧⌘?, samma i alla mina appar. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Ändrat: tangenten", [
                "Före: fönstret ”Alla tangenter” öppnades med ⌘?, men på Mac hände ingenting, för Mac håller ⇧⌘? åt sin egen Hjälp-meny.",
                "Nu: tryck ⇧⌘? (Skift, Kommando och ?), så öppnas fönstret på Mac. På iPad med tangentbord är tangenten densamma.",
                "Menyvalet Hjälp ▸ Visa alla tangenter visar samma tangent.",
            ]),
            ReleaseGroup("Ändrat: fönstret", [
                "Markören står i sökrutan när fönstret öppnas. Tab går till Hjälp, Retur = Klar, Esc stänger.",
            ]),
            ReleaseGroup("Så fungerar det", [
                "Första skärmen nämner ⇧⌘?. Inget tecken ändrar betydelse, och inget i dina uppgifter ändras.",
            ]),
        ]),
        Release(version: "1.5.5", date: "3 december 2026", intro: "Ett nytt fönster med alla tangenter. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Nytt: alla tangenter", [
                "Före: tangenterna stod bara i menyerna och i några rader i guiden. Nu: tryck ⌘? (Hjälp ▸ Visa alla tangenter) på Mac eller iPad med tangentbord, så visar ett fönster alla tangenter i små kort efter ämne, med sökruta överst.",
                "Varje tangent står direkt efter sina ord. Skriv några bokstäver i rutan, så blir bara de rader kvar som passar.",
                "Hjälp i fönstret öppnar ”Så fungerar det”, och Klar (eller Esc) stänger det. Tangenterna går inte att ändra, så det finns ingen knapp för inställningar.",
            ]),
            ReleaseGroup("Så fungerar det", [
                "Första skärmen nämner ⌘?. Inget tecken ändrar betydelse, och inget i dina uppgifter ändras.",
            ]),
        ]),
        Release(version: "1.5.4", date: "2 december 2026", intro: "Två små rättelser av sömnraden på Idag, och nya bilder i guiden för Sömn. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Rättat: sömnraden på Idag", [
                "Före: sömnraden valde person på sitt eget sätt och kunde visa en annan person än resten av Idag. Nu: den visar samma person som resten av Idag. Med ”Vi två” är det som förut.",
                "Före: nätterna som appen hållit i minnet uppdaterades aldrig efter midnatt, så raden kunde visa ett gammalt antal. Nu räknas bara nätter från de senaste 7 dagarna, räknat från idag, och är den nyaste hämtade natten äldre än ett dygn visas ingen rad alls. Idag hämtar fortfarande aldrig något från Garmin.",
            ]),
            ReleaseGroup("Så fungerar det", [
                "Bilderna för Sömn är tagna på nytt och visar kortet ”Från Morgonrutinen”.",
            ]),
        ]),
        Release(version: "1.5.3", date: "2 december 2026", intro: "Sömn delar nu dina Garmin-nätter med Morgonrutinen och kan visa en lugn rad om sömnen på Idag. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Nytt: nätterna till Morgonrutinen", [
                "Före: Morgonrutinen kunde inte se dina Garmin-nätter. Nu: när Sömn har hämtat nätterna för den första personen i appen (den som Morgonrutinen är gjord för) skrivs de senaste 30 nätterna till filen Health-nights/garmin-nights.json i mappen för originalen som du valt under Inställningar.",
                "Filen har bara siffror och tider: sömntid, djup, lätt, REM, vaken, när du gick till sängs och vaknade, HRV och vilopuls. Inga anteckningar, inga problem, ingen snarkning och inget annat från Sömn.",
                "Har du inte valt någon mapp händer ingenting, och inget felmeddelande kommer. Filen skrivs i ett steg så att ingen hinner läsa en halv fil. En fil från en nyare version skrivs aldrig över, och en fil med nätter ersätts aldrig av en tom lista.",
            ]),
            ReleaseGroup("Nytt: en lugn sömnrad på Idag", [
                "Före: på Idag stod aldrig något från Sömn. Nu: en enda grå rad, till exempel ”Sömn: 3 av senaste 7 nätterna under 7 h”, med målet från din egen Sömn-sida (7 timmar om du inte ändrat det).",
                "Raden kommer bara när minst 3 av de senaste 7 nätterna var under målet, bara från nätter som appen redan har hämtat (Idag hämtar aldrig något från Garmin), och inte alls om inga nätter är hämtade. Den har ingen poäng, ingen färg och ingen räkning av rader i rad.",
                "Idag viker sig fortfarande bort när inget är att göra, och sömnraden håller den aldrig öppen: den visas bara när Idag redan visas av andra skäl. Ett tryck på raden öppnar Sömn.",
                "Nytt reglage på Sömn-sidan, ”Visa sömnraden på Idag”. Det är på från början och gäller bara den här enheten.",
            ]),
            ReleaseGroup("Så fungerar det", [
                "Sömn har en ny rad om sömnraden på Idag och reglaget. Raden på Idag har ingen egen färg och inget nytt tecken.",
            ]),
        ]),
        Release(version: "1.5.2", date: "2 december 2026", intro: "Sömn visar nu också nätterna som din egen app Morgonrutinen skriver: hur natten kändes, när du gick och steg upp och dina drömmar. Dataformatet är oförändrat, 13; appen bara läser och skriver aldrig i den filen.", groups: [
            ReleaseGroup("Nytt i Sömn", [
                "Före: Sömn visade bara Garmins nätter, och Morgonrutinen fanns bara som en knapp. Nu: ett nytt kort ”Från Morgonrutinen” med de senaste 14 nätterna: dagen, hur natten kändes med ett av fem lugna ord (Tungt, Lite tungt, Okej, Bra, Riktigt bra), tid till sängs och när du vaknade, hur lång tid det tog att somna och hur många gånger du vaknade, om du skrev det.",
                "Drömmarna du skrev ligger hopfällda bakom en liten pil under varje natt, och bakom appens lås som allt annat. Står det att du inte mindes någon dröm, säger kortet det.",
                "Kortet är en egen lista. Garmins siffror (stadier, HRV, puls) blandas aldrig in i det, och Morgonrutinens ord blandas aldrig in i Garmins nätter.",
                "Ingen natt får poäng eller färg, inte heller en tung natt. Det är samma ord för alla nätter.",
                "Kortet visas bara för den första personen i appen, den som Morgonrutinen är gjord för. Den andra personen får inget kort.",
            ]),
            ReleaseGroup("Var filen läses", [
                "Appen läser filen Morning-nights/nights.json i mappen för originalen som du valt under Inställningar (”AMS Health Mgt”-mappen i iCloud Drive). Har du inte valt någon mapp, eller finns ingen fil än, visas inget kort och inget felmeddelande.",
                "Är filen från en nyare version av Morgonrutinen står det en lugn rad, ”Nights file is from a newer Morning app”, och inga nätter visas. Är filen trasig visas inget alls.",
                "Appen skriver, flyttar och tar aldrig bort något i filen eller mappen.",
            ]),
            ReleaseGroup("Visa för läkaren", [
                "Före: läkarsidan nämnde inga drömmar. Nu: en enda rad, ”Drömmar i appen: N av 30 nätter”, som räknar nätter där du skrivit en dröm. Ingen dröm och inget om hur natten kändes kommer på papperet.",
            ]),
            ReleaseGroup("Ändrat", [
                "Texten under knappen ”Öppna Morgonrutinen” sa att inget kopieras hit än. Nu säger den att nätterna visas ovanför och att inget kopieras in i Hälsa.",
            ]),
        ]),
        Release(version: "1.5.1", date: "2 december 2026", intro: "En putsrunda efter Ögon: bilder i guiden för Kost, Hörsel och Ögon, ett trasigt formulär rättat på iPhone i nattläge och en egen synkoll som räknar bokstävernas storlek efter just din skärm. Dataformatet är oförändrat, 13.", groups: [
            ReleaseGroup("Bilder i Så fungerar det", [
                "Före: delarna Kost, Hörsel och Ögon visade bara en ram med ”Bilden kommer”. Nu: en riktig bild av skärmen i dag och natt för var och en, med påhittade värden (Erik och Maria Testsson), och numrerade cirklar som hör till raderna.",
                "Sömn hade redan sina bilder sedan 1.3.",
            ]),
            ReleaseGroup("Ändrat", [
                "Före: bokstävernas storlek i ”Egen synkoll” räknades med fasta tal, 153 punkter per tum på iPhone och 127 på Mac. Nu: på Mac läser appen skärmens verkliga storlek och räknar efter den, så rätt storlek hålls även om du ändrar skärmens läge (på den här Macen är det 127 i standardläget men 96 i läget med större text). På iPhone är det 153 för skärmar med 460 pixlar per tum och 163 för äldre med 326.",
                "Storleken är fortfarande ungefärlig och gäller 40 cm; jämförelse med en riktig synprovstavla har ännu inte gjorts.",
            ]),
            ReleaseGroup("Rättat", [
                "Före: i formuläret ”Ändra synprov” på iPhone (nattläge) bröts värdena i raderna Sfär, Cylinder och Axel ett tecken per rad, och ”ej mätt” och ”ingen” likaså. Nu: varje rad står på en rad, med tätare avstånd och värden som kan krympa.",
                "Kontrollerat i nattläge på iPhone: Ögon, Hörsel, Sömn och Kost (överst och nederst), samt formuläret för synprov och sidan Egen synkoll. Inget annat var trasigt.",
            ]),
        ]),
        Release(version: "1.5", date: "2 december 2026", intro: "En ny del: Ögon. Dina synprov med värden per öga, glasögon och linser med skötsel, ögonbesvär, skärmdagar och vila, en egen synkoll med bokstäver på skärmen och en sida för optikern. Dataformatet är nu 13, så uppdatera BÅDA enheterna till 1.5 innan du skriver något i Ögon.", groups: [
            ReleaseGroup("Ny del: Ögon", [
                "Före: Ögon fanns bara i planen för senare delar. Nu: ett eget band i olivgul som öppnar en egen sida.",
                "Sidan har tre rutor överst: senaste synprov, glasögon i bruk och ögonbesvär.",
                "Två knappar: ”Nytt synprov” i full färg och ”Ny anteckning” med ram; små knappar för ”Nya glasögon” och ”Skärmdag”.",
                "Allt i Ögon hör till en person; med ”Vi två” visas båda, med namnet vid varje kort.",
                "Idag-raden på första skärmen påminner aldrig om Ögon.",
            ]),
            ReleaseGroup("Synprov", [
                "Ett synprov har dag, plats, styrka (sfär och cylinder, i dioptrier) och axel per öga, läsdel, synskärpa per öga, ögontryck, dag för nästa kontroll, en anteckning och, om du vill, en bild av pappret.",
                "Kortet ”Senaste synprov” har två kolumner, vänster och höger, med styrka, synskärpa och tryck som vanliga siffror. Det finns ingen ritning.",
                "”Ändring sedan första provet” jämför bara med dina egna prov från optikern, per öga.",
                "Har du skrivit en dag för nästa kontroll står en grå notering om hur lång tid det är kvar.",
                "”Alla synprov” visar optikern först; dina egna synkoller har märket ”Egen synkoll” och en rad om att de inte är ett riktigt prov.",
            ]),
            ReleaseGroup("Egen synkoll", [
                "Knappen ”Egen synkoll” visar rader med fem bokstäver, först stora och sedan mindre, ett öga i taget. Du trycker ”Jag ser dem” eller ”Jag ser dem inte”.",
                "Före start står vad som behövs: skärmen på armlängds avstånd (ungefär 40 cm), glasögon på om du använder dem och att ena ögat täcks. Det står också att det är en grov koll, inte ett synprov.",
                "Bokstävernas storlek är ungefärlig: den räknas för 40 cm och en vanlig skärm på iPhone eller Mac, så avstånd och skärm påverkar siffran.",
                "Sista raden du läste blir resultatet per öga som synskärpa. Resultatet sparas som ett eget prov, märkt ”Egen synkoll”, och räknas aldrig med i ändringen sedan första provet.",
            ]),
            ReleaseGroup("Glasögon, linser och skötsel", [
                "Glasögon och linser har namn, slag (avstånd, läs, progressiva, skärm, sol, linser eller annat), glastyp, köpt dag, butik, ur bruk dag och byt senast.",
                "Skötsel läggs som rader: linsbyte, lösning, reparation, justering eller annat.",
                "Närmar sig ”byt senast” står en grå notering. Den är aldrig röd och ger ingen notis.",
            ]),
            ReleaseGroup("Ögonbesvär, skärm och vila", [
                "”Ögonbesvär”: dag, slag (torra, trötta, flugor, blixtar, infektion, röda, dimsyn eller annat), öga, styrka 0 till 10, vad du provat och om det hjälpte.",
                "”Skärm och vila”: skärmdagar med timmar, om du hade pauser och hur trötta ögonen var 0 till 10. Ovanför står bara ett antal och ett snitt, till exempel skärmdagar de senaste 30 dagarna.",
                "Tipset 20-20-20 (var 20:e minut, titta på något 6 meter bort i 20 sekunder) är bara en grå rad. Det finns ingen påminnelse och inget sparas.",
            ]),
            ReleaseGroup("Visa för optikern", [
                "En sida per person: senaste provet från optikern med värden, det första provet och ändringen, glasögon och linser, ögonbesvär och skärmdagar. Egna synkoller finns aldrig på den.",
                "”Skriv ut” gör en A4-sida, och ”Dela som PDF” ger en fil.",
            ]),
            ReleaseGroup("Det här gör appen medvetet inte", [
                "Den ger inget betyg, ingen poäng och inget ”bör” för ett synprov. Ett sämre prov har ingen färg.",
                "Inget i Ögon är rött eller bärnstensfärgat; bärnsten betyder fortfarande bara ”något saknas” och rött bara ”Försenad”.",
                "Den ger ingen diagnos och inga råd, inte heller efter en egen synkoll.",
            ]),
            ReleaseGroup("Övrigt", [
                "Tre nya tecken under Tecken i appen: ”Ögonmärke (vänster och höger)”, ”Egen synkoll” och ”Grå notering i Ögon”, och ett nytt avsnitt ”Ögon” i Så fungerar det.",
                "Dataformatet är nu 13 (förut 12). En enhet med en äldre version visar allt men sparar inget förrän den är uppdaterad. Uppdatera BÅDA enheterna till 1.5 först.",
            ]),
        ]),
        Release(version: "1.4", date: "2 december 2026", intro: "En ny del: Hörsel. Dina hörseltest som audiogram, hörapparater med skötsel och garanti, tinnitus och andra öronbesvär, höga ljud och hörselskydd, en egen tonkoll på iPhone och en sida för audionomen. Dataformatet är nu 12, så uppdatera BÅDA enheterna till 1.4 innan du skriver något i Hörsel.", groups: [
            ReleaseGroup("Ny del: Hörsel", [
                "Före: Hörsel fanns bara i planen för senare delar. Nu: ett eget band i skogsgrön som öppnar en egen sida.",
                "Sidan har tre rutor överst: senaste hörseltest, hörapparater i bruk och öronbesvär.",
                "Två knappar: ”Nytt hörseltest” i full färg och ”Ny anteckning” med ram; små knappar för ”Ny hörapparat” och ”Hög ljudnivå”.",
                "Allt i Hörsel hör till en person; med ”Vi två” visas båda, med namnet vid varje kort.",
                "Idag-raden på första skärmen påminner aldrig om Hörsel.",
            ]),
            ReleaseGroup("Hörseltest och audiogram", [
                "Ett test har dag, plats, sex värden per öra (250, 500, 1 000, 2 000, 4 000 och 8 000 Hz), taluppfattning i procent, en anteckning och, om du vill, en bild av pappret.",
                "Kortet ”Senaste hörseltest” ritar audiogrammet: frekvenser tvärs över, dB nedåt med 0 överst. Vänster öra är ett ✕ med linje, höger öra en ring med linje i en ljusare ton.",
                "Under ritningen står värdena i siffror, snittet per öra (500, 1 000, 2 000 och 4 000 Hz) med de vanliga orden för nivån, och taluppfattningen.",
                "”Ändring sedan första testet” jämför bara med dina egna prov från kliniken, per öra, i dB.",
                "”Alla hörseltest” visar kliniken först; dina egna tonkoller har märket ”Egen tonkoll” och en rad om att de inte är ett riktigt test.",
            ]),
            ReleaseGroup("Egen tonkoll på iPhone", [
                "Knappen ”Egen tonkoll” spelar rena toner för ett öra i taget, sex frekvenser, som blir tystare steg för steg. Du trycker ”Jag hör den” så länge du hör den.",
                "Före start står vad som behövs: hörlurar på, ett tyst rum och din egen volym inställd en gång. Det står också att det är en grov koll, inte ett test.",
                "Resultatet visas med siffror per frekvens och sparas som ett eget prov, märkt ”Egen tonkoll”. Det räknas aldrig med i ändringen sedan första testet.",
                "På Mac står att tonkollen behöver hörlurar på iPhone; knappen öppnar ändå kollen, som använder Macens ljud.",
                "Ingen mikrofon och inga tillstånd behövs.",
            ]),
            ReleaseGroup("Hörapparater", [
                "En hörapparat har namn, öra, köpt dag, garanti till och ur bruk dag. Skötsel läggs som rader: nytt batteri, nytt filter eller slang, service, justering hos audionom eller annat.",
                "Raden på apparaten säger när den köptes, när garantin går ut och när den senast serviceades.",
                "Närmar sig garantin sitt slut står en grå notering, till exempel ”Garantin går ut om 41 dagar”. Den är aldrig röd och ger ingen notis.",
            ]),
            ReleaseGroup("Tinnitus, öronbesvär och buller", [
                "”Tinnitus och öronbesvär”: dag, slag (tinnitus, öronvax, öroninflammation, yrsel, tryck, öronvärk eller annat), öra, styrka 0 till 10, vad du provat och om det hjälpte.",
                "Med tre eller fler tinnitusanteckningar ritas styrkan som en enkel linje, utan färg efter nivån.",
                "”Buller och hörselskydd”: höga dagar med vad, timmar och om du hade hörselskydd. Ovanför står bara ett antal, till exempel hur många höga dagar de senaste 90 dagarna.",
            ]),
            ReleaseGroup("Visa för audionomen", [
                "En sida per person: senaste klinikprovet per öra med värden, det första provet och ändringen, hörapparater, öronbesvär och höga dagar.",
                "”Skriv ut” gör en A4-sida, och ”Dela som PDF” ger en fil.",
            ]),
            ReleaseGroup("Det här gör appen medvetet inte", [
                "Den ger inget betyg, ingen poäng och inget ”bör” för ett hörseltest. Ett sämre prov har ingen färg.",
                "Inget i Hörsel är rött eller bärnstensfärgat; bärnsten betyder fortfarande bara ”något saknas” och rött bara ”Försenad”.",
                "Den ger ingen diagnos och inga råd, inte heller efter en egen tonkoll.",
            ]),
            ReleaseGroup("Övrigt", [
                "Fyra nya tecken under Tecken i appen: ”Vänster öra (✕)”, ”Höger öra (○)”, ”Egen tonkoll” och ”Garantinotering”, och ett nytt avsnitt ”Hörsel” i Så fungerar det.",
                "Raden i Sömn som sa att hörsel kommer senare pekar nu på Hörsel.",
                "Dataformatet är nu 12 (förut 11). En enhet med en äldre version visar allt men sparar inget förrän den är uppdaterad. Uppdatera BÅDA enheterna till 1.4 först.",
            ]),
        ]),
        Release(version: "1.3", date: "2 december 2026", intro: "En ny del: Sömn. Dina nätter från Garmin på en sida, ett mål för timmar, sömnproblem och vad du provat, snarkning och andning, läkemedel för sömn, en länk till Morgonrutinen och en sida för läkaren. Dataformatet är nu 11, så uppdatera BÅDA enheterna till 1.3 innan du skriver något i Sömn.", groups: [
            ReleaseGroup("Ny del: Sömn", [
                "Före: Sömn fanns bara i planen för senare delar. Nu: ett eget band i vinröd som öppnar en egen sida.",
                "Sidan har tre rutor överst: nätter de senaste 7 dagarna, sömnproblem som pågår och antal hjälpmedel.",
                "Två knappar: ”Nytt problem” i full färg (⌘N på Mac) och ”Ny anteckning om snarkning” med ram.",
                "Allt i Sömn hör till en person; med ”Vi två” visas båda, med namnet vid varje kort.",
                "Idag-raden på första skärmen påminner aldrig om Sömn.",
            ]),
            ReleaseGroup("Nätterna från Garmin", [
                "Kortet ”Senaste natten” visar timmar mot ditt mål, stadierna djup, lätt, REM och vaken, när du gick till sängs och vaknade.",
                "Små siffror under: HRV på natten, vilopuls, body battery och stress, och en rad om nattandningen (syresättning, lägst och andetag per minut).",
                "Kortet ”Senaste 7 nätterna” har en stapel per natt, bara i grått; talet under är dagen du vaknade.",
                "Nätterna läses från Garmin när sidan öppnas och sparas aldrig i appen. De hämtas högst en gång på 10 minuter.",
                "Utan Garmin-nyckel står det tydligt att inga nätter finns; Garmin kopplas under Inställningar.",
                "Appen är byggd efter Garmins beskrivning men inte prövad mot en riktig Garmin än; står något fel eller saknas en siffra är det bra att veta.",
            ]),
            ReleaseGroup("Ditt mål", [
                "Före: inget mål för sömn. Nu: ett eget mål, 7 timmar från början, som du ändrar med ”Ändra målet” i steg om 15 minuter.",
                "Målet syns som ett streck och orden ”6 tim 20 min av 7 tim”. Strecket ändrar aldrig färg; en natt över målet är bara fullt.",
            ]),
            ReleaseGroup("Sömnproblem och det du provat", [
                "Ett problem har slag (svårt att somna, vaknar på natten, vaknar för tidigt, orolig sömn, trött trots sömn eller annat), från dag, till dag och en anteckning. Utan slutdag står det som pågående.",
                "Under varje problem står ”Det jag provat”: egna ord eller ett läkemedel du valt ur din egen lista, med dag och om det hjälpte (hjälpte, hjälpte lite, hjälpte inte eller inte sagt).",
            ]),
            ReleaseGroup("Snarkning och andning", [
                "Anteckningar om snarkning, andningsuppehåll, att vakna kvävd eller torr i munnen, med dag, om du själv eller någon annan märkte det, och hur högt.",
                "Hjälpmedel: CPAP, bettskena, nässtrips eller nässpray, att sova på sidan och sömnutredning, med från dag, till dag och om det hjälpte.",
            ]),
            ReleaseGroup("Läkemedel, kvällsmat och Morgonrutinen", [
                "”Läkemedel för sömn” visar de läkemedel i din egen lista som handlar om sömn; tryck för att öppna läkemedlet.",
                "”Kvällsmat de senaste dagarna” visar måltider från Kost som skrivits efter klockan 19:00 de senaste 7 dagarna; tryck för att öppna Kost.",
                "En liten knapp ”Sinne” öppnar Sinne. Hörsel och tinnitus har nu en egen del, Hörsel, med ett eget band.",
                "Knappen ”Öppna Morgonrutinen” öppnar din egen app. Inget kopieras hit; att hämta in nätter därifrån kommer i en senare version av den appen.",
                "Finns appen inte på enheten står ”Morgonrutinen är inte installerad på den här enheten”.",
            ]),
            ReleaseGroup("Veckonotis", [
                "Söndag klockan 19:00 kommer en notis, ”Veckans sömn”, som bara säger ”Öppna Sömn för veckans siffror”. Inga siffror står på låsskärmen.",
                "Notisen kommer bara när minst 3 nätter är kända, och bara på enheter där ”Visa på den här enheten” är på.",
                "Den har en egen knapp, ”Veckonotis om sömn”, längst ner på sidan. Den är på från början och gäller bara den enheten.",
            ]),
            ReleaseGroup("Visa för läkaren", [
                "En sida per person: de senaste 30 nätterna i snitt, sömnproblem med det du provat, snarkning och andning, hjälpmedel och utredningar, och läkemedel för sömn som används nu.",
                "”Skriv ut” gör en A4-sida, och ”Dela som PDF” ger en fil.",
            ]),
            ReleaseGroup("Det här gör appen medvetet inte", [
                "Den visar inget betyg från Garmin, ingen poäng och inga dagar i rad.",
                "En kort natt får ingen färg och inget ”bör”. Inget i Sömn är rött eller bärnstensfärgat; bärnsten betyder fortfarande bara ”något saknas” och rött bara ”Försenad”.",
                "Den har ingen dagbok och ingen kvällsregistrering.",
                "Den ger inga sömnråd.",
            ]),
            ReleaseGroup("Övrigt", [
                "Två nya tecken under Tecken i appen: ”Målstrecket” och ”Stapel per natt”.",
                "Ett nytt avsnitt ”Sömn” i Så fungerar det.",
                "Dataformatet är nu 11 (förut 10). En enhet med en äldre version visar allt men sparar inget förrän den är uppdaterad. Uppdatera BÅDA enheterna till 1.3 först.",
            ]),
        ]),
        Release(version: "1.2", date: "2 december 2026", intro: "En ny del: Kost. En lätt matdagbok, din egen matplan, länkar till din Big 12S-app, kost på ordination, näringsvärden, kosttillskott och vikt, och en sida för dietisten. Dataformatet är nu 10, så uppdatera BÅDA enheterna till 1.2 innan du skriver något i Kost.", groups: [
            ReleaseGroup("Ny del: Kost", [
                "Före: Kost fanns bara i planen för senare delar. Nu: ett eget band i himmelsblått som öppnar en egen sida.",
                "Sidan har tre rutor överst: måltider de senaste 7 dagarna, dagar skrivna de senaste 14 och antal kosttillskott.",
                "Två knappar i full färg: ”Ny måltid” (⌘N på Mac) och ”Min matplan”.",
                "Allt i Kost hör till en person; med ”Vi två” visas båda, med namnet vid varje kort.",
                "Bandet visar bara ”N måltider senaste 7 dagarna”, och inget alls när du inte skrivit något.",
            ]),
            ReleaseGroup("Dagbok", [
                "En måltid har dag, klockslag (valfritt), slag (frukost, lunch, middag, mellanmål, dryck eller annat) och några ord om vad det var.",
                "Du kan välja ”Enligt min plan” eller ”Utanför min plan”, eller låta bli. Valet är bara ord, utan färg och utan räkning.",
                "Symtom väljs med knappar: sug efter socker, orolig mage, uppsvälld, trött efteråt, huvudvärk, hudbesvär, stressad och mådde bra.",
                "Dagboken visar de senaste 14 dagarna, grupperade per dag, med en liten bild när måltiden har foto; tryck på en rad för att ändra den.",
                "Under rubriken står ”Det jag skrivit efter maten”: en rad som räknar de symtom du skrev, till exempel ”Sug efter socker 4”. ”Mådde bra” räknas inte med där.",
                "Appen säger aldrig att en måltid orsakade ett symtom, och bedömer aldrig maten.",
            ]),
            ReleaseGroup("Min matplan", [
                "Du skriver din egen matplan med dina egna ord, en regel på varje rad, och dagen den gäller från.",
                "”Ändra planen” sparar en ny version; den gamla finns kvar under ”Tidigare planer” och kan öppnas.",
                "Den nyaste versionen är den som gäller. Appen ändrar, bedömer eller ”förbättrar” aldrig planen.",
            ]),
            ReleaseGroup("Big 12S", [
                "Kortet ”Big 12S” har tre knappar: ”Sug just nu”, ”Dagens läsning” och ”Möte och sponsor”.",
                "De öppnar din egen app Big 12S. Finns den inte på enheten står ”Big 12S är inte installerad på den här enheten”.",
                "Inget kopieras från Big 12S till Hälsa. Läsning, möten, sponsor och sug bor kvar där.",
            ]),
            ReleaseGroup("Kost på ordination", [
                "En kost som en läkare eller dietist har sagt, till exempel lågfodmap eller glutenfritt: namn, vem som sagt det (läkare, dietist eller egen anteckning), från dag och till dag.",
                "Du skriver vad det betyder i praktiken, med läkarens eller dietistens ord, och kan koppla det till ett hälsoärende.",
                "En kost utan slutdag står som pågående.",
            ]),
            ReleaseGroup("Näringsvärden, kosttillskott och vikt", [
                "Näringsvärden är de blodvärden som gäller näring, som D-vitamin, B12, folat, ferritin, järn, zink, magnesium och kalcium; senaste värdet per analys.",
                "Tryck på ett värde för att öppna det vanliga blodvärdet. Inget värde får färg här, och appen säger inte om det är bra eller dåligt.",
                "Kosttillskott är läkemedlen du själv skrivit in som ”Kosttillskott” och som används nu; tryck för att öppna läkemedlet.",
                "Vikt visar senaste vikten med dag och hur den ändrats sedan ungefär tre månader, eller sedan första värdet. Vikten kommer från Apple Hälsa, Garmin eller det du skriver in.",
                "”Ny vikt” öppnar samma formulär som under Kondition och kropp.",
                "Om en Garmin-nyckel är inlagd kan en rad ”Vatten idag … ml” visas under Vikt. Den är byggd efter Garmins beskrivning men inte prövad mot Garmin än; utan nyckel eller svar står ingenting.",
            ]),
            ReleaseGroup("Foto på måltiden", [
                "En sparad måltid kan få ett foto: på iPhone tar du det med kameran, på Mac väljer du en bildfil, drar en bild till knappen eller tar bilden med iPhone.",
                "Fotot sparas bara i appen, i appens egen iCloud-mapp bakom låset; det hamnar aldrig i Bilder och aldrig i pappersmappen.",
                "Du kan be Claude läsa fotot. Appen säger vad det ungefär kostar (cirka 0,15 kr) och frågar innan något skickas.",
                "Då skickas bara fotot och raderna i din matplan, aldrig namn eller personnummer.",
                "Svaret är en kort lista över vad som syns, ett ord om synligt socker (inget synligt, synligt socker eller kan inte ses) och, per rad i din plan, ”stämmer”, ”stämmer inte” eller ”kan inte ses”.",
                "Claude säger ”kan inte ses” när det inte går att veta, till exempel vad som finns i en sås. Orden har ingen färg, ingen poäng och ingen dom över dig.",
                "Under varje läsning står alltid appens egna rad: Claude säger bara vad som syns på fotot, det är ingen bedömning av dig eller maten, och inget kostråd.",
                "Läsningen finns bara när en nyckel för Claude är inlagd och läsning med Claude är på. Den räknas mot månadens tak som all annan läsning och loggas som ”Måltidsfoto”.",
            ]),
            ReleaseGroup("Visa för dietisten", [
                "En sida per person: din matplan med dagen den gäller från, kost på ordination som pågår, kosttillskott, näringsvärden, vikt och dagboken de senaste 14 dagarna.",
                "Sist på sidan står raden med symtomen du själv skrev.",
                "”Skriv ut” gör en A4-sida, och ”Dela som PDF” ger en fil.",
            ]),
            ReleaseGroup("Det här gör appen medvetet inte", [
                "Den räknar inga kalorier och visar inga näringsmängder.",
                "Den räknar inga dagar i rad och visar aldrig ”bruten serie”.",
                "En dag utanför planen får ingen färg och ingen räkning; det står bara ett vanligt ord på måltiden.",
                "Inget i Kost är rött eller bärnstensfärgat. Bärnsten betyder fortfarande bara ”något saknas” och rött bara ”Försenad”.",
                "Idag-raden på första skärmen påminner aldrig om Kost: ingen påminnelse och ingen notis.",
                "Den ger inga kostråd och säger aldrig om en måltid var bra eller dålig.",
            ]),
            ReleaseGroup("Övrigt", [
                "Fyra nya tecken under Tecken i appen: ”Plan-ordet”, ”Det jag skrivit efter maten”, ”Har foto” och ”Fotot mot planen”.",
                "Ett nytt avsnitt ”Kost” i Så fungerar det.",
                "Dina måltidsfoton tas bort när du raderar personen.",
                "Dataformatet är nu 10. En enhet med en äldre version visar allt men sparar inget förrän den är uppdaterad.",
            ]),
        ]),
        Release(version: "1.1", date: "2 december 2026", intro: "En ny del: Hud. Följ födelsemärken med foton över tid, skriv in hudbesvär, och håll koll på solen: UV-index idag, solbrännor, hudtyp och solskydd. Dataformatet är nu 9, så uppdatera BÅDA enheterna till 1.1 innan du skriver något i Hud.", groups: [
            ReleaseGroup("Ny del: Hud", [
                "Före: Hud fanns bara i planen för senare delar. Nu: ett eget band i terrakotta, före Dokument, som öppnar en egen sida.",
                "Sidan har tre rutor överst: märken som följs, besvär som pågår och solbrännor i år.",
                "Två knappar i full färg: ”Nytt märke” (⌘N på Mac) och ”Nytt besvär”.",
                "Allt i Hud hör till en person; med ”Vi två” visas båda, med namnet vid varje rad.",
            ]),
            ReleaseGroup("Födelsemärken", [
                "Ett märke sätts på samma kroppskarta som i Kroppsvård, framsida eller baksida, med ett eget namn och några ord om var det sitter.",
                "På kartan står antalet märken på varje ställe; tryck på stället för att se dess märken.",
                "Varje märke har sina foton i ordning från äldst till nyast, och två av dem visas sida vid sida, först och senast från början.",
                "Tryck på ett foto för att välja vilket som står till vänster och till höger.",
                "”Sluta följa” och ”Borttaget av vården” flyttar märket till ”Avslutade märken”; fotona finns kvar.",
            ]),
            ReleaseGroup("Foton med spöke", [
                "På iPhone visar ”Ta nytt foto” kameran med förra fotot svagt ovanpå, så att det nya tas på samma avstånd och från samma håll.",
                "Hur starkt spöket syns ställer du med reglaget, och ”Spöke på/av” tar bort det helt.",
                "Efter bilden väljer du ”Använd foto” eller ”Ta om”.",
                "På Mac väljer du en bildfil, drar en bild till knappen eller tar bilden med iPhone via ”Ta bild med iPhone”.",
                "Fotona sparas bara i appen, i appens egen iCloud-mapp bakom låset; de hamnar aldrig i Bilder och aldrig i pappersmappen.",
            ]),
            ReleaseGroup("Jämför med Claude", [
                "Ny knapp vid två foton av samma märke: ”Jämför med Claude”. Appen säger vad det ungefär kostar och frågar innan något skickas.",
                "Bara de två fotona skickas, aldrig namn eller personnummer.",
                "Svaret är en kort lista över vad som skiljer bilderna, och A till E: asymmetri, kant, färg, diameter och förändring, var och en ”ja”, ”nej” eller ”kan inte ses”.",
                "Under svaret står alltid: det är ingen bedömning, och förändringar är värda att visa för en läkare.",
                "Ett jämfört foto får tecknet ”Jämförd”.",
                "Knappen finns bara när en nyckel för Claude är inlagd och läsning med Claude är på.",
            ]),
            ReleaseGroup("Hudbesvär", [
                "Ett besvär har typ (eksem, utslag, torr hud, akne, psoriasis, klåda eller annat), dag, ställen på kartan och hur illa, 0–10.",
                "Du kan lägga till foton, läkemedel från Läkemedel, annat du använt och om det hjälpte.",
                "Möjliga utlösare väljs med knappar, till exempel stress, kyla, ny produkt; appen räknar dem men säger aldrig att något orsakade besväret.",
                "Pågående besvär syns med starkare färg på kartan.",
            ]),
            ReleaseGroup("Sol", [
                "Kortet ”UV idag” visar dagens högsta UV-index där du är, med Strålsäkerhetsmyndighetens ord för nivån.",
                "Från UV 3 står deras råd om solskydd; från UV 6 står ”Stark sol”, också på raden Idag.",
                "Prognosen kommer från Open-Meteo och gäller där enheten är; utan plats visas Norrköping.",
                "Solbrännor skrivs in med dag, ställen, hur illa och var det hände.",
                "Hudtyp 1–6 väljs en gång per person, med Strålsäkerhetsmyndighetens beskrivning.",
                "Solskydd har märke, SPF och dagen det öppnades; efter månaderna på tubens symbol står att det är öppnat länge.",
            ]),
            ReleaseGroup("Påminnelser", [
                "Var tredje månad: ”Dags för hudkollen” på raden Idag, med de märken som behöver ett nytt foto. ”Klar med hudkollen” bockar av den.",
                "En gång om året: ”Boka hudkoll hos läkare”, borta så fort ett besök hos hudläkare är bokat i Tidslinje.",
                "På morgonen en dag med stark sol: en kort notis klockan 08.00. Den kan slås av under Inställningar › Påminnelser.",
                "Notiserna på låsskärmen nämner aldrig namn eller besvär.",
            ]),
            ReleaseGroup("Visa för hudläkaren", [
                "En sida per person: varje märke med första och senaste fotot och Claudes anteckningar, solbrännor per år och hudtyp.",
                "Besvär de senaste 12 månaderna, med vad som användes och om det hjälpte.",
                "”Skriv ut” och ”Dela som PDF”.",
            ]),
            ReleaseGroup("Övrigt", [
                "Ny besökstyp i Tidslinje: Hudläkare. Den räknas som vård under Kostnader.",
                "Två nya tecken: ”Jämförd” och ”Stark sol”, beskrivna under Tecken i appen.",
                "Fakta om UV, hudtyper och A till E har källa och datum; de står under ”Källor” i Hud.",
                "Dataformatet är nu 9. En enhet med en äldre version visar allt men sparar inget förrän den är uppdaterad.",
            ]),
        ]),
        Release(version: "1.0.1", date: "2 december 2026", intro: "Filen från Exportera för vården är nu kontrollerad av vårdens officiella kontrollprogram, och klarade det utan fel.", groups: [
            ReleaseGroup("Kontrollerad", [
                "Före: filen var bara kontrollerad av appens egna tester. Nu: HL7:s officiella kontrollprogram har läst två påhittade filer, en full och en tom.",
                "Resultat: 0 fel och 0 varningar på båda.",
                "Den har ännu inte lästs in i något riktigt vårdsystem. Prova gärna med vården.",
            ]),
            ReleaseGroup("Ändrat i filen", [
                "Varje post i filen har nu en egen kort läsbar rad på svenska, samma rad som avsnittet visar.",
                "Egna mätvärden (vikt, längd, blodtryck, vilopuls) anger nu att du själv har mätt dem.",
                "Inget nytt eller borttaget innehåll: samma delar kommer med och samma delar lämnas utanför.",
            ]),
        ]),
        Release(version: "1.0", date: "2 december 2026", intro: "Version 1.0: alla nio delar i den ursprungliga planen är byggda. Nytt är Exportera för vården, en patientsammanfattning i vårdens eget format, och Årligt bevis, som läser tillbaka kopian och varje originalpapper en gång om året. Dessutom putsar iPhone-sidorna. Dataformatet är fortfarande 8.", groups: [
            ReleaseGroup("Exportera för vården", [
                "Ny: en fil med en persons uppgifter som patientsammanfattning i vårdens internationella format (HL7 FHIR R4, International Patient Summary), en .json-fil.",
                "Du öppnar den under Inställningar › Exportera › ”Exportera för vården (FHIR)”, och från Profil med knappen ”Exportera för vården”.",
                "Sidan visar först vad som kommer med, med antal, och vad som inte gör det. Sedan trycker du ”Spara fil”.",
                "Med i filen: läkemedel som används nu, allergier och överkänslighet, pågående ärenden och diagnoser, givna vaccinationer och provsvar.",
                "Också med: egna mätvärden du skrivit in (vikt, längd, blodtryck, vilopuls), avslutade ärenden och tandvårdens åtgärder.",
                "Inte med: egna anteckningar, Sinne, kostnader och kvitton, smärta och övningar, besök och anteckningar, kallelser, originalpapper och mätserier från klocka och våg.",
                "Varje rad anger sin källa, och inget värde bedöms: appen skriver varken ”högt”, ”lågt” eller ”normalt”.",
            ]),
            ReleaseGroup("Exportera för vården: regler", [
                "En kod skrivs bara där någon har gett en: ICD-10-SE på ett ärende som läkaren har angett, ATC på ett läkemedel och NPU på ett blodvärde. Appen hittar aldrig på en kod.",
                "Saknas koden står orden precis som du skrev dem.",
                "En tom lista står som ”ingen uppgift”, aldrig som ”inga”. Din egen ruta ”Inga kända läkemedelsallergier” följer med som en rad i ord.",
                "Personnumret lämnas utanför, om du inte slår på ”Ta med personnummer” för just den filen.",
                "Filen är inte krypterad: den som har den kan läsa allt i den. Sidan säger det, så spara den där du har koll på den.",
                "Varje fil gäller en person. För er båda gör du två filer.",
            ]),
            ReleaseGroup("Exportera för vården: ärligt om gränsen", [
                "Filen är kontrollerad av appens egna tester, men ännu inte av HL7:s officiella kontrollprogram.",
                "Den har inte heller lästs in i något riktigt vårdsystem. Prova den med vården innan du litar på den.",
                "Vill du ha något en människa läser finns ”Visa på mottagningen” med Skriv ut och PDF, som förut.",
            ]),
            ReleaseGroup("Årligt bevis", [
                "Före: knappen ”Bevisa att kopian går att läsa” skrev en kopia, läste tillbaka den och jämförde den med allt som finns.",
                "Nu: knappen heter ”Årligt bevis: läs tillbaka allt” under Säkerhetskopior och öppnar ett blad med knappen ”Kör beviset”.",
                "Beviset skriver en ny säkerhetskopia och läser tillbaka den post för post.",
                "Sedan läses varje originalpapper och jämförs med avtrycket som togs när pappret sparades.",
                "Rapporten säger hur många papper som är exakt lika, och hur många som bara kunde räknas, eftersom gamla papper saknar avtryck.",
                "Papper som ligger i iCloud men inte är hämtade till enheten står för sig. Det är inget fel, och rapporten säger hur du hämtar dem.",
                "Papper som har ändrats eller saknas står med titlar och vad du kan göra: leta i ”Senast raderade” i Filer eller hämta dem ur den senaste krypterade exporten.",
                "Rapporten säger också hur gammal den senaste krypterade exporten är, eftersom den är kopian som finns kvar även om iCloud försvinner.",
                "Inget i dina uppgifter ändras av beviset.",
            ]),
            ReleaseGroup("Årligt bevis: när det är dags", [
                "En rad på Idag med skölden och en bock säger när det är dags: första gången en månad efter den första posten, sedan en gång om året.",
                "Ett tryck på raden öppnar beviset. Raden försvinner när beviset körts.",
                "Under Säkerhetskopior står ”Dags att bevisa” i bärnsten när det är dags.",
                "Resultatet sparas som en rad under Säkerhetskopior och i ändringsloggen.",
                "Kvällspåminnelsen säger aldrig något om beviset; raden finns bara i appen.",
            ]),
            ReleaseGroup("Putsning på iPhone", [
                "Orden i rutorna bryts aldrig mitt i ett ord: ”överkänsligheter” står kvar på en rad och blir lite mindre i stället.",
                "Före: rubriken ”Gäller inte längre” stod två gånger på formuläret för en allergi. Nu heter rubriken ”Status”.",
                "Raden ”Dela upp i 3 kvitton” i granskningen av ett kvitto bryts nu till flera rader, och knappen står under texten på iPhone.",
                "Texten på första skärmen och personväljaren i importfacket bryts nu också vid största textstorleken.",
                "Källänken på Allergier och ”Visa på mottagningen” i Profil har nu färgen på sin del.",
                "Känsloorden på Sinne står alltid på en rad.",
            ]),
            ReleaseGroup("Radera en persons uppgifter", [
                "Före: stod personen kvar som nödkontakt hos den andra personen sa sidan ingenting om det.",
                "Nu står det på raderasidan: ”Maria står kvar som nödkontakt hos Erik — ändra det på nödkortet.”",
                "Appen ändrar aldrig den andras nödkort själv. Den säger det bara.",
            ]),
            ReleaseGroup("Guiden", [
                "”Era uppgifter är säkra” i ”Så fungerar det” har två nya rader: Årligt bevis och Exportera för vården.",
                "”Tecken i appen” har tre nya tecken: skölden med bock på Idag, den bärnstensfärgade triangeln ”Stämmer inte” och ringen ”Bara räknat”.",
                "Bocken i rapporten är samma ”Klar” som förut, och bärnsten betyder fortfarande bara att något saknas.",
            ]),
            ReleaseGroup("Dataformat", [
                "Dataformatet är fortfarande 8. Det enda nya som sparas är en kort rad om senaste beviset bland inställningarna.",
                "En enhet med 0.11.1 kan läsa och spara som förut.",
            ]),
            ReleaseGroup("Inte i 1.0", [
                "Ingen delning med ett andra Apple-konto, till exempel Annas egen iPhone: ni använder fortfarande bådas uppgifter på enheter med samma Apple-konto.",
                "Ingen körning av HL7:s officiella kontrollprogram på filen från Exportera för vården.",
                "Ingen inläsning av filen i ett riktigt vårdsystem.",
            ]),
        ]),
        Release(version: "0.11.1", date: "2 december 2026", intro: "En liten putsning av Läs kvitto: valet om högkostnadsskyddet finns redan i granskningen, en PDF med flera sidor kan delas upp i ett kvitto per sida, typknapparna får plats och länkarna har sin dels färg. Dataformatet är fortfarande 8 och inget nytt tecken tillkommer.", groups: [
            ReleaseGroup("Räknas mot högkostnadsskyddet i granskningen", [
                "Före: valet ”Räknas mot högkostnadsskyddet” gick bara att ändra efter att kvittot sparats, i köpets blad.",
                "Nu: varje kvitto i granskningen (”Läs kvitto”) har valet direkt, med samma ord som köpets blad: ”Enligt typ”, ”Ja” och ”Nej”.",
                "Valet står på ”Enligt typ” tills du ändrar det, och det du väljer sparas med köpet när du trycker Spara.",
            ]),
            ReleaseGroup("PDF med flera sidor", [
                "Före: en PDF-fil med flera sidor lästes alltid som ETT kvitto.",
                "Nu står det i granskningen: ”PDF med 3 sidor — läst som ett kvitto.” (siffran är filens sidantal).",
                "Under meningen finns knappen ”Dela upp i 3 kvitton”, som gör ett kvitto per sida; de visas sedan ett i taget, ”Kvitto 1 av 3”.",
                "Inget sparas förrän du trycker Spara, så du kan pröva uppdelningen utan risk.",
            ]),
            ReleaseGroup("Typknapparna får plats", [
                "Före: i ”Kvitton för ersättning” och i ”Alla kostnader” på Kostnader gled typknapparna ut över kanten; den sista, ”Annat”, kunde hamna utanför och gick bara att nå genom att bläddra åt sidan.",
                "Nu: typknapparna bryts till en andra rad, så att alla syns på en gång och ingen bläddring åt sidan behövs.",
            ]),
            ReleaseGroup("Länkar i delens färg", [
                "Före: länken ”pollenrapporten.se” på Allergier och gemlänken ”Öppna” / ”Original” i alla delar var appens rosa.",
                "Nu: de har färgen på den del de står i, till exempel senapsbrun på Allergier och gråbrun på Kostnader.",
            ]),
            ReleaseGroup("Guiden", [
                "Bilden i ”Så fungerar det” för Kostnader är tagen på nytt: den visar nu knapparna ”Nytt apoteksköp” och ”Läs kvitto”, förut ”Nytt apoteksköp” och ”Ny kostnad”.",
                "Raden om knapparna säger nu att de två lika stora är ”Nytt apoteksköp” och ”Läs kvitto”, och att ”Ny kostnad” och ”Kvitton för ersättning” är de små under dem.",
                "”Tecken i appen” är oförändrat: inget nytt tecken och ingen ny färgbetydelse i 0.11.1.",
            ]),
            ReleaseGroup("Dataformat", [
                "Dataformatet är fortfarande 8. Köp du redan sparat är orörda, och en enhet med 0.11 kan läsa och spara som förut.",
            ]),
        ]),
        Release(version: "0.11", date: date, intro: "Kvitto: ett foto av kvittot fyller i köpet åt dig. Appen läser kvittot på enheten först, gratis och utan att något skickas, och frågar Claude bara när den är osäker. Dessutom Läs kvitto på besök och tandvård, och en PDF med kvitton för ersättning. Dataformatet är nu 8, så uppdatera BÅDA enheterna till 0.11 innan du sparar ett kvitto.", groups: [
            ReleaseGroup("Läs kvitto", [
                "Före: du skrev av beloppet från kvittot för hand. Nu: knappen ”Läs kvitto” på Kostnader fyller i dag, apotek, belopp och kvittots rader åt dig.",
                "Kostnader har nu två lika stora knappar överst: ”Nytt apoteksköp” och ”Läs kvitto”. ”Ny kostnad” finns kvar under dem.",
                "Bladet ”Nytt apoteksköp” har också ”Läs kvitto” överst, så att du kan läsa in ett kvitto på ett köp du redan börjat skriva.",
                "Inget sparas förrän du trycker Spara. Avbryt slänger det som lästs, och Escape är Avbryt på Mac.",
            ]),
            ReleaseGroup("Ta bilden", [
                "På iPhone: ”Skanna kvitto” öppnar Apples pappersskanner, som hittar kvittots kanter, rätar upp det och gör blek text skarpare.",
                "På iPhone kan du också välja en bild ur Bilder eller en fil.",
                "På Mac: släpp ett foto eller en PDF på sidan Kostnader, välj en fil, eller välj ”Ta bild med iPhone” för att fotografera med telefonen.",
                "Digitala kvitton: öppna en PDF eller bild från Mail i AMS Health Mgt. Appen frågar ”Kvitto eller dokument?”.",
                "Flera kvitton på en gång: skanna eller välj flera, och appen visar dem ett i taget, ”Kvitto 1 av 4”.",
            ]),
            ReleaseGroup("Så läses kvittot", [
                "Först läser enheten själv med Apples textläsning. Det är gratis, och inget lämnar enheten.",
                "Bara när enheten inte hittar både dag och belopp frågar appen Claude, om du har en nyckel och läsningen är påslagen. Det kostar ungefär 50 öre per kvitto.",
                "Till Claude skickas bara en kopia av fotot där personnummer är svärtade, precis som för andra papper.",
                "Varje rad på kvittot blir en rad i köpet. En rad som har samma namn som ett av dina läkemedel kopplas till det.",
                "Raderna delas i Recept och Receptfritt. Bara receptraderna räknas mot högkostnadsskyddet för läkemedel; du kan ändra valet på varje rad.",
            ]),
            ReleaseGroup("Kontrollera det som lästs", [
                "Varje värde som lästs av kvittot har det nya märket ”Från kvittot”.",
                "Ett tryck på märket visar fotot med en ruta runt platsen där värdet stod.",
                "Står apotekets egen summa mot högkostnadsskyddet på kvittot, jämför appen den med sin. Skiljer de mer än 1 kr säger en mening det; apotekets siffra är den som gäller.",
                "Finns samma köp redan (samma person, dag, belopp och apotek) står ”Det här kvittot finns redan”, med ”Hoppa över” och ”Spara ändå”.",
            ]),
            ReleaseGroup("När du sparar", [
                "Fotot sparas orört i Dokument och i din pappersmapp med ett tydligt namn, till exempel ”2026-12-01 Apotek Hjärtat 245 kr”.",
                "För varje receptrad som hör till ett läkemedel minskar ”uttag kvar” på receptet med ett. Ändrar du köpet senare dras inget uttag en gång till.",
                "Köpet räknas i Kostnader som förut; har kvittot receptfria rader står bara receptdelen i skyddets list.",
            ]),
            ReleaseGroup("Läs kvitto på besök och tandvård", [
                "I besökets ändringsblad finns ”Läs kvitto”: det fyller i Kostnad och sparar kvittot på besöket.",
                "I ”Ny åtgärd” och ”Ändra åtgärd” i Tandvård fyller ”Läs kvitto” i Pris, Referenspris och Ersättning från tandläkarens kvitto.",
                "Fält som redan är ifyllda skrivs inte över utan att du ser det, och allt som lästs har märket ”Från kvittot”.",
            ]),
            ReleaseGroup("Kvitton för ersättning", [
                "Ny knapp på Kostnader: ”Kvitton för ersättning”. Välj person, dagarna Från och Till, och vilka typer av kostnader.",
                "Listan visar varje kostnad; en kostnad utan foto av kvittot har bärnstensmärket ”Kvitto saknas”, så att du ser vad som fattas.",
                "”Skapa PDF” ger en A4-sida med alla kostnader och summan, och sedan varje kvitto på en egen sida. Du kan skriva ut eller dela den.",
                "Bra till en sjukvårdsförsäkring eller arbetsgivarens friskvårdsbidrag. Appen säger aldrig vad som ersätts.",
            ]),
            ReleaseGroup("Tecken", [
                "Nytt tecken: ”Från kvittot” (ett kvitto) för ett värde som lästs av ett kvittofoto och som du kontrollerar innan du sparar.",
                "”Räknas” betyder som förut bara att en kostnad räknas mot ett högkostnadsskydd. Bärnsten betyder fortfarande bara att något saknas.",
            ]),
            ReleaseGroup("Dataformat 8", [
                "Nytt sparat på ett köp: kvittots rader (text, belopp, Recept eller Receptfritt, läkemedel), apotekets egen summa, vem som läste kvittot, var värdena stod och vilka uttag som redan dragits.",
                "Dataformatet är nu 8. Uppdatera BÅDA enheterna till 0.11 innan du sparar ett kvitto.",
                "En enhet som ännu har 0.10 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Köp du redan sparat är orörda och räknas som förut.",
            ]),
            ReleaseGroup("Guiden", [
                "Kostnader i ”Så fungerar det” har tre nya rader: Läs kvitto, märket ”Från kvittot” och Kvitton för ersättning.",
                "”Tecken i appen” har det nya tecknet ”Från kvittot”.",
            ]),
            ReleaseGroup("Inte i 0.11", [
                "Ingen koppling till apotekens egna appar eller till 1177; kvittot kommer alltid från ett foto eller en fil.",
                "Appen läser inte receptfria köp in i Läkemedel; den kopplar bara rader till läkemedel som redan står i listan.",
                "Kvittots rader kan inte flyttas mellan två köp.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Apotekens kvitton ser olika ut. Kontrollera alltid beloppet mot kvittot innan du sparar.",
                "Termokvitton bleknar; fotografera dem gärna samma dag.",
            ]),
        ]),
        Release(version: "0.10", date: date, intro: "En ny del: Kostnader, med de två högkostnadsskydden räknade ungefär, och en läkarsida i den ordning en husläkare läser. Dessutom ”Skriv ut ärendet” i Hälsoärenden. Dataformatet är nu 7, så uppdatera BÅDA enheterna till 0.10 innan du skriver något i Kostnader.", groups: [
            ReleaseGroup("Kostnader: ny del", [
                "Ny del i gråbrunt: alla kostnader appen redan känner till, på en sida, och hur långt du har kommit mot de två högkostnadsskydden.",
                "Före: bandet Kostnader var blekt och sa ”kommer”. Nu: bandet är i full färg och öppnar en egen sida; alla tolv delar är nu byggda.",
                                "Tre rutor överst: ”kr senaste 12 månaderna”, ”kvar till frikort, vård” och ”kvar till frikort, läkemedel”; med ”Vi två” står ett block per person.",
                "Två lika stora knappar: ”Nytt apoteksköp” i full färg (på Mac också ⌘N) och ”Ny kostnad”.",
                "Det som samlas är besökens kostnader från Tidslinje, vaccindoserna och de nya köpen; appen räknar bara det som är betalt, aldrig planerade besök.",
                "En vaccindos räknas inte två gånger: har ett vaccinationsbesök samma dag redan en kostnad, används besökets belopp.",
            ]),
            ReleaseGroup("De två högkostnadsskydden, ungefär", [
                "Kortet ”Högkostnadsskydd, vård — ungefär”: 1 450 kr på 12 månader (Region Östergötland 2026). Perioden börjar vid första betalningen som räknas.",
                "Kortet ”Högkostnadsskydd, läkemedel — ungefär”: 3 800 kr på 12 månader från första köpet som räknas, med trappan 2 000, 3 190, 3 618 och 3 800 kr.",
                "Varje kort har en mening, till exempel ”Betalt 850 kr av 1 450 kr, 600 kr kvar”, en smal list i delens färg och periodens första och sista dag.",
                "När taket är nått står ”Frikort till …” med sista dagen; utan period står ”Ingen period pågår”.",
                "Bredvid varje belopp står ”ungefär” och ”Regionen räknar det som gäller”, med länk till källan. Appen lovar aldrig en återbetalning eller ett frikort.",
                "På en bred Mac står skydden i en kolumn till höger.",
            ]),
            ReleaseGroup("Vad som räknas, och brytaren per besök", [
                "Från början räknas Läkarbesök och Fysioterapi mot vårdens skydd; vaccinationer, hälsokontroller och uteblivna besök räknas aldrig.",
                "Privat vård utan avtal med regionen räknas inte, och apoteksköp räknas mot läkemedlens skydd om du inte slår av det.",
                "Nytt i besökets ändringsblad, när kostnaden är större än 0: ”Räknas mot högkostnadsskyddet” med valen Enligt typ, Ja och Nej.",
                "Samma val finns på ett köp eller en kostnad. ”Enligt typ” följer reglerna ovan; ”Ja” och ”Nej” går före dem.",
                "Ett nytt tecken, ”Räknas” (ett sigill med bock), står vid varje rad som räknas mot ett skydd, och ingen annanstans.",
                "Källorna och reglerna står under ”Så fungerar skydden” med dagen de kontrollerades, 2026-12-01.",
            ]),
            ReleaseGroup("Nytt apoteksköp och Ny kostnad", [
                "Bladet ”Nytt apoteksköp” har Dag (en kalender), Belopp i kr med decimalkomma, Vad (som det står på kvittot), Apotek och Anteckning.",
                "Du kan välja ett läkemedel ur din lista; då hör köpet till det, och papper som kvittot kan läggas till.",
                "”Ny kostnad” är samma blad för en kostnad utan besök, till exempel en hjälpmedelsavgift; typen är Annat och du väljer själv om den räknas.",
                "Avbryt och Spara finns på varje blad, och Escape är Avbryt på Mac. Spara fungerar först när dag och belopp är skrivna.",
                "Ett befintligt köp öppnas med ett tryck på raden i ”Alla kostnader”; där finns ett rött ”Ta bort köpet”, som kan ångras direkt.",
            ]),
            ReleaseGroup("År för år, Alla kostnader och Så fungerar skydden", [
                "Kortet ”År för år” har en rad per år, till exempel ”2026 · 14 kostnader · 6 420 kr”; på Mac står beloppen per typ i kolumner.",
                "Typerna är Vård, Tandvård, Kroppsvård, Sinne, Vaccin, Läkemedel och Annat, var och en med sitt ord och sin symbol.",
                "Kortet ”Alla kostnader” har kolumnerna Datum, Vad (med vem under, i grått), Typ, Räknas och Belopp, och ett gem när det finns papper.",
                "Filterchips per typ väljer vilka rader som visas.",
                "Ett tryck på ett besök öppnar besöket i Tidslinje, och ett tryck på ett köp öppnar ”Ändra apoteksköp”.",
                "Kortet ”Så fungerar skydden” har reglerna med källa och sidans datum, och en liten grå rad ”Kontrollerat 2026-12-01”.",
            ]),
            ReleaseGroup("Läkarsidan: Visa på mottagningen", [
                "Före: sidan hade fyra delar. Nu: den följer ordningen en husläkare läser, och ”Skriv ut” och ”Dela som PDF” ger samma sida på A4.",
                "Först ”Aktuella besvär”: pågående ärenden med ICD-10-kod och ”angivet av läkare” eller ”egen anteckning”.",
                "Sedan ”Läkemedel just nu”; där läkemedlet har tagits står ”Tagit 12 av 14 gånger de senaste 14 dagarna”, räknat från dina egna ”Tagit”.",
                "Därefter Överkänslighet, Blodprov (de tre senaste per test, med utvecklingen), ”Sedan förra läkarbesöket”, ”Mina frågor” och Vaccinationer.",
                "”Sedan förra läkarbesöket” samlar det som skrivits in sedan ditt senaste läkarbesök, med dag på varje rad.",
                "”Mina frågor” är de öppna frågorna i dina pågående ärenden, så att de inte glöms bort vid besöket.",
                "Varje rad har dag och varifrån uppgiften kom. Sidan bedömer ingenting och är inte en journalhandling.",
            ]),
            ReleaseGroup("Skriv ut ärendet", [
                "Ny knapp i ett Hälsoärendes mapp: ”Skriv ut ärendet”. Den ger hela mappen på A4, och på Mac också som PDF.",
                "Sidan har ärendet, besöken, frågorna, stegen, läkemedlen och dagboken, var och en med dag, i den ordning du läser mappen.",
                "Inget fylls i åt dig, och inget bedöms; sidan är inte en journalhandling.",
            ]),
            ReleaseGroup("Tecken", [
                "Nytt tecken: ”Räknas” (ett sigill med bock) för en kostnad som räknas mot ett högkostnadsskydd, ungefär så som appen räknar.",
                "Gråbrunt betyder bara Kostnader. Rött är fortfarande bara Försenad och bärnsten bara att något saknas; ett belopp är aldrig rött.",
            ]),
            ReleaseGroup("Dataformat 7", [
                "Nytt sparat: listan med köp och kostnader (dag, typ, belopp, vad, läkemedel, om det räknas, apotek, anteckning och papper), och valet ”Räknas” på ett besök.",
                "Dataformatet är nu 7. Uppdatera BÅDA enheterna till 0.10 innan du skriver något i Kostnader.",
                "En enhet som ännu har 0.9 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Det du redan skrivit är orört; kostnader du skrivit på besök och doser räknas med från start.",
                "På en Mac väljer du macOS-versionen i TestFlight, inte iPhone-versionen.",
            ]),
            ReleaseGroup("Guiden", [
                "Ny del i ”Så fungerar det”: ”Kostnader” med sex rader och en bild som görs.",
                "Ändrade rader: första skärmen (alla delar är byggda), Hälsoärenden (Skriv ut ärendet) och ”Profil och Visa på mottagningen” (läkarens ordning).",
                "”Tecken i appen” har ett nytt tecken, ”Räknas”, och Kostnader har fått sin färg bland delarnas färger.",
            ]),
            ReleaseGroup("Inte i 0.10", [
                "Ingen ersättningsansökan, inget besked om vad Regionen betalar och ingen koppling till frikortet hos Regionen.",
                "Ingen läsning av kvitton med Claude in i Kostnader; du skriver av beloppen.",
                "Tandvårdens eget stöd räknas fortfarande i Tandvård och är inte ett av de två skydden här.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Summorna är ungefärliga och bygger på det du skrivit in. Regionen räknar det som gäller, så fråga 1177 eller Regionen om ett frikort.",
                "Perioden räknas från första betalningen som räknas, inte från årsskiftet.",
            ]),
        ]),
        Release(version: "0.9", date: date, intro: "En ny del: Allergier, med ett nödkort som kan öppnas utan att låsa upp appen, en guide till Apples Medicinskt ID och en pollenprognos för Norrköping. Dataformatet är nu 6, så uppdatera BÅDA enheterna till 0.9 innan du skriver något i Allergier.", groups: [
            ReleaseGroup("Allergier: ny del", [
                "Ny del i senapsbrunt: dina överkänsligheter, adrenalinpennan, nödkortet och Medicinskt ID på en sida.",
                "Före: bandet Allergier var blekt och sa ”kommer”. Nu: bandet är i full färg och öppnar en egen sida.",
                "Bandet på första skärmen visar till exempel ”3 överkänsligheter”, och ”penna går ut snart” eller ”penna har gått ut” när det är så; utan något inskrivet står ”inget inskrivet än”.",
                "Tre rutor överst: ”överkänsligheter”, ”på nödkortet” och ”ej ifyllt på nödkortet”; den sista blir bärnsten bara när något saknas.",
                "Två lika stora knappar: ”Lägg till överkänslighet” i full färg (på Mac också ⌘N) och ”Visa nödkortet” med ram; med ”Vi två” väljer du person.",
                "Appen skriver bara ner det du själv uppger: den drar aldrig slutsatser, gör aldrig en grupp större och bedömer aldrig en reaktion.",
                "Appen jämför aldrig en överkänslighet med dina läkemedel. Fråga vården eller apoteket.",
                "Vården har sin egen uppmärksamhetssignal i journalen; det här är din egen anteckning.",
            ]),
            ReleaseGroup("Överkänsligheter, typer och visshet", [
                "Varje överkänslighet har Ämne, Grupp (läkemedel, kontrastmedel, narkos och bedövning, latex, mat, insekter, pollen, djur, hudkontakt eller annat) och Typ.",
                "Typerna hålls isär: Allergi, Annan överkänslighet, Intolerans, Biverkning och Okänt. Varje typ har ett eget kort med sin korta förklaring.",
                "Visshet är ”Bekräftad av vården” (med vem och när, om du vet) eller ”Misstänkt, egen uppgift”.",
                "Reaktion skriver du med egna ord. Du kan också skriva när du först märkte det och när den senaste reaktionen var, som år, månad eller dag.",
                "Anafylaxi är en brytare som du ställer in när vården har använt ordet. Appen avgör det aldrig, och ordet står i fet stil, aldrig rött.",
                "”Substansgrupp enligt vården” finns för läkemedel, kontrastmedel och narkos och bedövning; du skriver bara det vården har skrivit, och appen lägger aldrig till en grupp.",
                "Raderna står med anafylaxi först, sedan efter typ, grupp och ämne.",
                "”Gäller inte längre” med dag och orsak flyttar en post till kortet ”Tidigare, gäller inte längre”; den tas inte bort och står aldrig på nödkortet.",
                "En rad som lämnar en lista heter ”Ta bort” och kan ångras direkt. Anteckningen är en rik anteckning, och papper kan läggas till.",
            ]),
            ReleaseGroup("Adrenalinpenna och Läkarens plan", [
                "Kortet ”Adrenalinpenna” visas alltid; utan någon står ”Ingen adrenalinpenna inskriven.”",
                "Varje penna har namn och styrka som det står på pennan, månad och år då den går ut, antal 1–6 och var den förvaras; datumet kan vara ”Inte sagt”.",
                "Raden visar namnet och ”går ut mars 2027” intill; har datumet passerat står ”gick ut …” i rött, och saknas datumet står ”datum saknas” i bärnsten.",
                "En penna är bra till slutet av den månad som står på den. Appen ger inga råd om att förnya.",
                "På första skärmens rad Idag står pennan från 30 dagar före månaden som är tryckt på den, med ringen ”Att göra”, och i rött när datumet har passerat.",
                "”Läkarens plan” är planen för en allergisk reaktion, avskriven från pappret som en rik anteckning, med pappret som bilaga.",
                "Appen skriver aldrig en plan själv, och planens text står inte på nödkortet; där står bara ”Skriftlig åtgärdsplan finns (i appen)”.",
            ]),
            ReleaseGroup("Nödkortet", [
                "Nytt kort, ”Nödkort”, med ett färgat huvud som har ”NÖDKORT”, namnet stort och födelsedag, ålder och språk.",
                "Under huvudet står ”Överkänslighet” i den största texten; ”ANAFYLAXI” står först på en rad där du ställt in det, och därefter typ, reaktion och visshet.",
                "Har du själv valt ”Inga kända läkemedelsallergier” står den raden; annars, och när inget är skrivet, står ”Ej ifyllt”, aldrig ”Inga”.",
                "Små kort i den ordning en ambulans läser: adrenalinpenna, tillstånd och diagnoser, blodförtunnande, läkemedel, implantat, viktigt att veta, nödkontakter och sist blodgrupp.",
                "Blodförtunnande läkemedel (ATC-kod från B01A) har en egen rubrik; appen markerar ingen annan grupp.",
                "Läkemedlen kommer från delen Läkemedel, och överkänsligheterna från listan i Allergier. Nödkontakterna har namn, relation och ett nummer som går att ringa.",
                "Blodgruppen står sist och liten, ”enligt blodgivarkort”, med texten att vården alltid testar blodgruppen själv.",
                "Kortet visar bara kortets egna fält: aldrig en anteckning, ett papper, planens text, hur många pennor du har eller en adress.",
                "Längst ner står raden ”Uppgifter lämnade av personen själv · inte en journal” och knapparna ”Skriv ut”, ”Medicinskt ID …” och ”Klar”.",
                "Kortet ”Nödkort · namn” på Allergier-sidan visar de första raderna och har knapparna ”Ändra nödkortet”, ”Medicinskt ID” och ”Visa”.",
                "Bladet ”Nödkortet för …” ändrar tillstånd och diagnoser, implantat, viktigt att veta, språk, blodgrupp och nödkontakter.",
                "Blodgruppen skriver du själv med källan ”blodgivarkort”; appen läser den inte från Apple Hälsa.",
                "Personnumret står på kortet bara om du slår på ”Visa personnummer på nödkortet”.",
                "”Skriv ut” ger en A4-sida med samma kort i samma ordning, stor text för överkänsligheterna och ”Utskriven” med dagen. På Mac kan du också spara den som PDF.",
                "Ett tomt svar står som ”Ej ifyllt” överallt, och den bärnstensfärgade rutan räknar vad som saknas på kortet.",
            ]),
            ReleaseGroup("Nödkort utan upplåsning", [
                "Före: appen öppnades bara efter Face ID, Touch ID eller lösenord. Nu: kortet kan läsas från appens låssida, om du tillåter det.",
                "Det är påslaget från början: ”Nödkortet får öppnas utan att låsa upp appen” i bladet ”Nödkortet för …”, och du kan slå av det per person.",
                "Låssidan har då en knapp ”Nödkort · namn” per person som tillåter det och vars kort inte är tomt, och raden ”Nödkortet kan läsas utan att låsa upp.”",
                "Kortet från låssidan har bara knappen ”Klar”: ingen utskrift, ingen guide och ingen väg vidare in i appen.",
                "Är filen inte läst än visas ingen knapp. Kortet väntar aldrig på något och stoppar aldrig låssidan.",
                "Kortet på Allergier-sidan säger om det öppnas utan upplåsning eller bara när appen är upplåst.",
                "Det här är den enda sidan som öppnas utan lås. Appens egen låsskärm på iPhone visar inget; där syns bara Apples Medicinskt ID.",
            ]),
            ReleaseGroup("Medicinskt ID på iPhone", [
                "Appen kan inte skriva i Apples Medicinskt ID. Guiden ”Medicinskt ID …” ger i stället sex steg i Apples egna ord och texterna att skriva in.",
                "Per fält står Apples namn (Hälsotillstånd, Anteckningar, Allergier, Läkemedel, Blodgrupp, Språk, Nödkontakter), texten under och knappen ”Kopiera”, som sedan säger ”Kopierat”.",
                "Det du kopierar försvinner ur urklippet efter två minuter; från Macen kan det nå din egen iPhone genom Apples delade urklipp.",
                "Knappen ”Nödkort” på låssidan kommer först när du själv har skrivit något på kortet; läkemedelslistan ensam räcker inte.",
                "Blodgrupp, språk och nödkontakter går inte att klistra in; där står att de väljs i Hälsa-appen.",
                "Varje fält har ”Inskrivet” som du bockar av medan bladet är öppet; det sparas inte.",
                "Under ”Så ser andra det” står hur en hjälpare öppnar Medicinskt ID på en låst iPhone, och att det i Sverige inte skickas med automatiskt i ett samtal till 112.",
                "”Klart, jag har fört över” sparar dagen. Därefter säger kortet ”Förd över 2026-12-01”, ”Inte förd över än” eller ”Nödkortet har ändrats sedan …”.",
                "Raden ”Nödkortet har ändrats sedan …” står när det som kortet säger har ändrats; ålder och sparningstid räknas inte, så en synk mellan enheterna ändrar den inte.",
                "På Mac står att Medicinskt ID bara finns på iPhone, och att du kan kopiera härifrån.",
                "Ett tomt kort ger ”Nödkortet är inte ifyllt än.” och inga fält.",
            ]),
            ReleaseGroup("Pollen i Norrköping", [
                "Nytt kort ”Pollen i Norrköping” med prognosen från pollenrapporten.se.",
                "Prognosens text och nivåernas ord visas oförändrade, med källan ”Palynologiska laboratoriet, Naturhistoriska riksmuseet”.",
                "Nivåerna står som Inga halter, Låga, Låga till måttliga, Måttliga, Måttliga till höga, Höga, Höga till mycket höga och Mycket höga; en prick står alltid med nivåns ord.",
                "Utanför säsongen, när prognosen är avslutad, står det på kortet och inga nivåer visas.",
                "Det som hämtas är prognosen för Norrköping; den sparas inte bland dina uppgifter.",
                "Appen kopplar inte pollenprognosen till dina överkänsligheter och säger inte vad den betyder för dig.",
            ]),
            ReleaseGroup("Profil, Visa på mottagningen och Idag", [
                "Före: ”Överkänslighet” i Profil var en rad du skrev för hand. Nu: raden listar posterna från Allergier, och ”Inga kända läkemedelsallergier” när du valt det.",
                "Din gamla skrivna rad står kvar under som ”Egen rad från förr”; ingenting försvinner.",
                "”Visa på mottagningen” och A4-sidan har samma lista: ämne, typ och reaktion, och under varje rad visshet, ”först märkt” och varifrån uppgiften kom. Bara det som gäller står där.",
                "Ändringsloggen har nu svenska ord för alla nya fält, till exempel ”på nödkortet”, ”går ut” och ”läkarens plan”.",
                "Raden Idag får en rad för en penna som går ut inom 30 dagar, eller som har gått ut; ingenting annat från Allergier hamnar där.",
            ]),
            ReleaseGroup("Tecken", [
                "Nytt tecken: ”På nödkortet” (en väska med kors) för en uppgift som står på nödkortet.",
                "Nya tecken i ”Tecken i appen”: Ej ifyllt, Anafylaxi, Pennan går ut … och Pollenprick; ringen ”Att göra” och det röda ”Försenad” har fått en mening om pennans datum.",
                "Senapsbrunt betyder bara Allergier. Rött är fortfarande bara Försenad och bärnsten bara att något saknas; en överkänslighet är aldrig röd eller bärnsten.",
            ]),
            ReleaseGroup("Dataformat 6", [
                "Nytt sparat: en överkänslighet, en adrenalinpenna och nödkortets fält hos varje person. Dataformatet är nu 6.",
                "Uppdatera BÅDA enheterna till 0.9 innan du skriver något i Allergier. En enhet som ännu har 0.8.1 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Det du redan skrivit är orört. Din gamla rad ”Överkänslighet” i Profil finns kvar.",
                "På en Mac väljer du macOS-versionen i TestFlight, inte iPhone-versionen.",
            ]),
            ReleaseGroup("Guiden", [
                "Två nya delar i ”Så fungerar det”: ”Allergier” med nio rader och ”Nödkort och Medicinskt ID” med sju, båda med en bild som görs.",
                "Raden i ”Visa på mottagningen” och de tre raderna i ”Vad appen inte gör” är ändrade, och ”Tecken i appen” har fyra nya tecken.",
            ]),
            ReleaseGroup("Inte i 0.9", [
                "Ingen widget och inget på iPhones egen låsskärm: bara Apples Medicinskt ID syns där, och det fyller du i själv med hjälp av guiden.",
                "Claude läser inte allergipapper in i listan; du skriver av dem.",
                "Ingen kontroll av en överkänslighet mot läkemedlen, och inga varningar.",
                "Ingen FHIR-export.",
                "Appen skriver aldrig i Apples Medicinskt ID, och den hämtar inte blodgruppen från Apple Hälsa.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Pollenprognosen är inget råd och inte en uppgift om dig; nivåerna står som de är.",
                "Kostnader är fortfarande blekt och säger ”kommer”.",
            ]),
        ]),
        Release(version: "0.8.1", date: date, intro: "Anteckningar med formatering i alla delar, och Retur sparar aldrig mer: Retur ger en ny rad, och på Mac sparar du med ⌘Retur. Inget nytt fält sparas och dataformatet är fortfarande 5, men uppdatera BÅDA enheterna.", groups: [
            ReleaseGroup("Anteckningar med formatering", [
                "Före: en anteckning var vanlig text utan formatering. Nu: varje längre anteckningsruta i appen kan ha fet, kursiv, understruken och genomstruken text, rubriker, punktlistor och åtgärdsrader.",
                "Ovanför rutan står knapparna Fet, Kursiv, Understruken, Genomstruken, Rubrik, Punktlista och Åtgärd. Det du ser i rutan är det som sparas; inga tecken som ** eller # syns.",
                "På Mac finns också tangenterna ⌘B (fet), ⌘I (kursiv) och ⌘U (understruken).",
                "Rubrik gör raden till en större, fet rad. Punktlista startar en lista: Retur ger nästa punkt, och Retur på en tom punkt avslutar listan.",
                "Det här gäller i Sinne (Vad vill du skriva?, Några ord, Vad pratade vi om, Anteckning), Kroppsvård (Vad gjordes, Smärta › Anteckning, Övning › Så gör du), Tandvård (Åtgärd › Anteckning, Tand › Anteckning), Hälsoärenden (Beskrivning, Följder, Svar, Hur har det varit?, Vad sa läkaren?, Vad händer sen?), Tidslinje (Vad hände?), Läkemedel, Kontakter och Livslängd › Kallelse (Anteckning), samt Profil och Inställningar › Personer (Överkänslighet, Läkemedel just nu, Egen rad från förr).",
                "Korta rutor med en rad förblir vanliga: Steg, Fråga, Varför?, Adress, namn, rubriker och belopp.",
                "Gamla anteckningar är oförändrade och ser ut precis som förut tills du formaterar dem.",
            ]),
            ReleaseGroup("Åtgärd: lägg i PARAGON", [
                "Ny knapp Åtgärd gör en rad till en åtgärdsrad. I rutan börjar den med ☐; efter att den lagts i PARAGON börjar den med ☑.",
                "Där anteckningen visas i sin helhet har en åtgärdsrad den lilla knappen ”Lägg i PARAGON”. Den öppnar PARAGON:s inkorg med radens text.",
                "Därefter visar raden ”Lagd i PARAGON” med en fylld pappersflygare. Appen ändrar aldrig något inne i PARAGON.",
                "På ställen där anteckningen bara visas på en rad finns ingen sådan knapp.",
            ]),
            ReleaseGroup("Retur sparar aldrig mer", [
                "Före: på Mac sparade Retur i varje formulär, eftersom Spara var knappen som Retur tryckte på. Nu: Retur sparar ingenting någonstans i appen.",
                "I en anteckning ger Retur en ny rad; i en ruta med en enda rad händer ingenting. Det gäller även rutan ”tak per månad” i Inställningar › Läsning med Claude; där sparar du med knappen Spara.",
                "På Mac sparar ⌘Retur, och Esc avbryter som förut.",
                "Under varje anteckningsruta står en grå rad som säger det. På Mac: ”⌘Retur sparar · Retur ger ny rad · Esc avbryter · ⌘B fet · ⌘I kursiv · ⌘U understruken”. På iPhone: ”Retur ger ny rad. Spara med knappen Spara.”",
            ]),
            ReleaseGroup("Anteckningar på ett rent sätt", [
                "Där en anteckning står på en rad, i en tabell, i PDF-sidorna, på ”Visa på mottagningen” och i sökningen visas den som vanliga ord utan formatering; en punkt blir ”• ”.",
                "Övning › Så gör du visas nu också under övningen på sidan; förut visades den ingenstans.",
            ]),
            ReleaseGroup("Tecken", [
                "Två nya tecken i ”Tecken i appen”: Åtgärd (pappersflygare) för en rad du kan lägga i PARAGON, och Lagd i PARAGON (fylld pappersflygare) för en rad som redan lagts där.",
                "☐ och ☑ inuti en anteckningsruta betyder bara Åtgärd och Lagd i PARAGON, inte ”Vald”.",
            ]),
            ReleaseGroup("Uppdatera båda enheterna", [
                "Ingen ny sparad uppgift och dataformatet är fortfarande 5; anteckningen sparas i samma fält som förut.",
                "En enhet som ännu har 0.8 visar en formaterad anteckning med tecknen synliga (** och - [ ]). Uppdatera både iPhone och Mac till 0.8.1.",
            ]),
            ReleaseGroup("Guiden", [
                "Ny del i ”Så fungerar det”: ”Anteckningar” med sex rader och en bild som görs. ”Tecken i appen” har två nya tecken.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Inte byggt: ”Lägg i PARAGON” från ställen där anteckningen visas på en rad.",
                "När du klistrar in text behålls bara fet, kursiv, understruken och genomstruken.",
                "En tom rubrikrad blir en vanlig rad.",
                "En anteckning som kommit från Notion och börjar en rad med ”# ” eller ”- ” läses som rubrik eller punkt.",
            ]),
        ]),
        Release(version: "0.8", date: date, intro: "En ny del: Sinne, för samtal, dagbok och hur det känns, utan siffror och utan råd. Dessutom ”Skriv ut” för behandlaren och ”Öppna det första direkt” på Mac. Båda enheterna måste uppdateras, och dataformatet är nu 5.", groups: [
            ReleaseGroup("Sinne: ny del", [
                "Ny del i indigo: samtal med psykolog, kurator eller terapeut, en dagbok, hur det känns just nu och vem du kan ringa, på en sida.",
                "Före: bandet Sinne var blekt och sa ”kommer”. Nu: bandet är i full färg och öppnar en egen sida.",
                "Bandet på första skärmen visar till exempel ”2 samtal · 5 i dagboken”; utan något skrivet står ”inget skrivet än”.",
                "Tre rutor överst: ”samtal”, ”i dagboken” och ”formulärsvar”. De räknar bara det som är skrivet, aldrig dagar.",
                "Två lika stora knappar: ”Skriv i dagboken” i full färg (på Mac också ⌘N) och ”Nytt samtal” med ram.",
                "Den lilla knappen ”Inför samtalet” står i kortet ”Samtal”; med ”Vi två” finns en per person.",
                "Ni båda ser varandras Sinne; det är valt så, och det finns ingen dold del.",
                "Appen bedömer ingenting: den säger aldrig om ett ord, en rad eller en summa är bra eller dåligt, och den ger inga råd.",
            ]),
            ReleaseGroup("Hur känns det just nu?", [
                "Ett kort med fem ord: Tungt, Lite tungt, Okej, Bra och Riktigt bra. Varje ord har en väderbild: regn, moln, sol bakom moln, liten sol och stor sol.",
                "Ett tryck på ett ord sparar det med dagens dag och klockslag. Ett meddelande säger ”Sparat” med ordet och tiden, och du kan ångra direkt.",
                "Orden är aldrig siffror, och inget räknas: inga serier, ingen summa och ingen skuld. En dag utan tryck lämnar inget hål.",
                "”Senaste känslorna” visar de sju senaste tryckningarna med dag, klockslag och ord; ett tryck på en rad ändrar ordet, lägger till några ord eller tar bort den.",
                "Bladet ”Ändra känslan” har Känsla, Dag, Klockan (tt:mm) och Några ord, med Avbryt och Spara; på Mac är Escape Avbryt.",
            ]),
            ReleaseGroup("Dagbok, samtal och Inför samtalet", [
                "”Dagbok · N” visar dina egna rader, nyaste först: dag, klockslag och texten. Fem visas, och ”Visa alla N” öppnar resten.",
                "Bladet ”Ny rad i dagboken” har Dag (Apples kalender) och ”Vad vill du skriva?”; klockslaget sätts när du sparar, och en gammal rad kan ändras eller tas bort.",
                "”Samtal · N” är samma besök som i Tidslinje, med sorten samtal: inget är flyttat eller kopierat. Ett kommande samtal har märket Bokad eller Planerad.",
                "Bladet ”Nytt samtal” har Dag, Status (Klar eller Bokad), Med vem, Rubrik, Vad pratade vi om och Kostnad; gamla kontakter går att välja.",
                "”Inför samtalet” är en lugn sida med det du skrivit sedan förra samtalet: känslor och dagbok, och när nästa samtal är bokat.",
                "Finns inget tidigare samtal visas de senaste 30 dagarna; är inget skrivet står ”Inget skrivet under den tiden.”",
            ]),
            ReleaseGroup("Det som stressar, det som lugnar, sömn och HRV", [
                "”Det som stressar” och ”Det som lugnar” är två listor med korta rader som du skriver själv, ordnade efter bokstav; ”Lägg till” öppnar ett litet blad.",
                "På en bred Mac står de två listorna och ”Vem kan jag ringa?” i en kolumn till höger; i ett smalare fönster står korten under varandra.",
                "”Sömn och HRV” visar bredvid varandra sömnen, i snitt per natt de senaste 7 nätterna med antal nätter som har mätning, och HRV-meningen från Kondition och kropp.",
                "Kortet säger ”Appen säger inget om orsaker”: sömn och HRV står bara bredvid varandra. Saknas en mätning står ”ingen mätning”.",
            ]),
            ReleaseGroup("Formulär för vården", [
                "Kortet ”Formulär för vården” sparar summan av ett formulär som vården gett dig: PHQ-9, GAD-7 eller MADRS-S, eller ett annat du själv namnger.",
                "Du skriver av summan från pappret; den visas som ”7 av 27” (PHQ-9 högst 27, GAD-7 högst 21, MADRS-S högst 54), med dag och var den fylldes i.",
                "Aldrig färger, nivåer eller ord som ”lätt” eller ”svår”: appen bedömer inte summan, och den ställer inte frågorna själv.",
                "Bladet ”Nytt formulärsvar” har Formulär, Summa (en siffra, med plus och minus), Dag, Var och Anteckning; summan måste rymmas i formuläret.",
                "”Visa för vården” är en lugn sida med varje formulär och alla summor, äldst först, att visa upp; den finns när något är inskrivet.",
            ]),
            ReleaseGroup("Vem kan jag ringa?", [
                "Ett kort med sex nummer: 112, 1177, Psykiatri och beroendejouren i Norrköping, Självmordslinjen, Jourhavande medmänniska och Anhöriglinjen.",
                "Varje rad har en ringlänk med numret, öppettider där de är kontrollerade, en kort rad om vad linjen är, och en källa med dagen då den kollades, 2026-11-30.",
                "Öppettider står bara där de är kontrollerade; för två linjer hänvisar raden till deras webbplats.",
                "En rad nämner utlandet: 112 fungerar i hela EU, men de svenska linjerna går kanske inte att nå därifrån.",
                "Appen ringer inget själv; ett tryck på numret startar samtalet i telefonen.",
            ]),
            ReleaseGroup("Mac: Öppna det första direkt", [
                "Före: i Läkemedel, Blodvärden, Hälsoärenden och Livslängd stod ”Inget valt” till höger tills du klickade på en rad.",
                "Nu: det första i listan öppnas till höger direkt. Ett du själv valt ligger kvar, och är listan tom händer ingenting.",
                "Du slår av och på det i Inställningar under ”Den här enheten”, med ”Öppna det första direkt”. Det är påslaget från början och gäller bara den enheten.",
                "På iPhone finns inte inställningen, och ingenting är ändrat där.",
            ]),
            ReleaseGroup("Kroppsvård: Skriv ut", [
                "Före: ”Visa för behandlaren” kunde bara visas på skärmen. Nu: knappen ”Skriv ut” med en skrivare ger en ren A4-sida.",
                "Sidan har namnet, ”Kroppsvård — för behandlaren”, dagen den gjordes, smärtlinjen för 12 månader (0–10), de fem senaste behandlingarna och appens vanliga rad längst ner.",
                "På Mac öppnas skrivarfönstret, som också kan spara sidan som PDF. På iPhone öppnas Apples utskriftsblad.",
                "Sidan är svart och grå på vitt, och den visar bara det du redan skrivit in.",
            ]),
            ReleaseGroup("Mac-appens filnamn", [
                "Före: Mac-appen hette ”AMSHealthMgt.app” som fil. Nu heter filen ”AMS Health Mgt.app”.",
                "En uppdatering via TestFlight behåller det gamla filnamnet; bara en ny installation får det nya.",
            ]),
            ReleaseGroup("Tecken", [
                "De fem orden har varsitt väder som tecken i ”Tecken i appen”: regn (Tungt), moln (Lite tungt), sol bakom moln (Okej), liten sol (Bra) och stor sol (Riktigt bra).",
                "Alla fem betyder samma sak: hur det kändes, ett ord och aldrig en siffra. De är inte betyg och har ingen färg som säger bra eller dåligt.",
                "Skrivaren är tecknet för ”Skriv ut”. Indigo betyder bara Sinne; rött är fortfarande bara Försenad och bärnsten bara att något saknas.",
            ]),
            ReleaseGroup("Dataformat 5", [
                "Nytt sparat: en rad i Sinne (känsla, dagbok, det som stressar eller lugnar) och ett formulärsvar. Dataformatet är nu 5.",
                "Uppdatera BÅDA enheterna till 0.8 innan du skriver något i Sinne. En enhet som ännu har 0.7 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Det du redan skrivit är orört: besöken, åtgärderna och allt annat finns kvar och ändras inte.",
                "På en Mac väljer du macOS-versionen i TestFlight, inte iPhone-versionen.",
            ]),
            ReleaseGroup("Guiden", [
                "Guidens del ”Sinne” är ny med nio rader och en bild som görs; ”Kroppsvård” och ”Ni två” har en ändrad rad; ”Tecken i appen” har sex nya tecken.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Appen ställer inte formulärfrågorna själv: orden i PHQ-9, GAD-7 och MADRS-S får inte ändras, så du skriver av summan från pappret.",
                "Appen läser inte ”Sinnestillstånd” i Apple Hälsa; Sinne har bara det du själv skriver.",
                "Allergier och Kostnader är fortfarande bleka och säger ”kommer”.",
            ]),
        ]),
        Release(version: "0.7.2", date: date, intro: "Mac först: alla delar använder nu det breda fönstret på Mac, de små knapparna har en liten bild före ordet, och Kroppsvård har den nya knappen ”Visa för behandlaren”. Inget nytt sparas, dataformatet är fortfarande 4.", groups: [
            ReleaseGroup("Mac: alla delar sida vid sida", [
                "Före: bara Kroppsvård använde det breda Mac-fönstret sida vid sida; i övriga delar gick du till en ny sida och tillbaka.",
                "Nu, Läkemedel, Blodvärden och Hälsoärenden: listan står till vänster, och det du väljer öppnas till höger. Du går inte längre till en ny sida och tillbaka.",
                "Vaccin, Tandvård och Dokument: när fönstret fyller skärmen står de mindre korten (Kommande, Kostnader, Att göra klart) i en kolumn till höger. Kontakter gör likadant när något kan slås ihop. Livslängd: området du klickar på öppnas till höger. Tidslinje och Profil har kvar en kolumn – deras tabeller behöver hela bredden.",
                "Är fönstret smalt står korten som förut, under varandra.",
                "På iPhone är inget ändrat.",
            ]),
            ReleaseGroup("Små knappar med bild", [
                "Före: de små knapparna bestod bara av ett ord. Nu: varje liten knapp har en liten bild från Apple före ordet.",
                "Det gäller ”Ändra”, ”Fyll i”, ”Fyll i flera”, ”Ångra”, ”Slå ihop”, ”Lägg till fråga”, ”Vad sa läkaren?”, ”Ställd”, ”Sluta använda”, ”Börja använda igen”, ”Jämfört idag”, ”Lägg till kallelse”, ”Kryssa alla”, ”Kryssa ur” och ”Lägg till åtgärd”.",
                "Orden är kvar och betyder samma som förut; bilden är bara en hjälp.",
                "Gäller både iPhone och Mac.",
            ]),
            ReleaseGroup("Kroppsvård: Visa för behandlaren", [
                "Ny knapp ”Visa för behandlaren” på Kroppsvård: en lugn sida att visa för kiropraktorn eller fysioterapeuten.",
                "Överst står smärtlinjen för de senaste 12 månaderna, 0–10 som du själv känner det.",
                "Under linjen står de fem senaste behandlingarna: dag, sort, ställen, smärta före och efter, och hur dagen efter kändes.",
                "Sidan visar bara det du redan skrivit in. Inget går att ändra där, och appen ger inga råd.",
                "Du stänger sidan med ”Klar”.",
            ]),
            ReleaseGroup("Oförändrat", [
                "Inget nytt fält sparas, och dataformatet är fortfarande 4, så iPhone och Mac behöver inte uppdateras tillsammans.",
            ]),
        ]),
        Release(version: "0.7.1", date: date, intro: "Rättning på Mac: text skrivs nu från vänster i alla formulär. Inget nytt sparas, dataformatet är fortfarande 4.", groups: [
            ReleaseGroup("Skriva i formulär på Mac", [
                "Före: i formulären på Mac började texten vid högra kanten och växte åt vänster, till exempel i ”Anteckning” under Smärta.",
                "Nu: varje skrivfält står i en egen ruta efter sin rubrik, och texten börjar vid rutans vänstra kant, som i Apples egna program.",
                "Det gäller alla skrivfält i formulären: Kroppsvård, Tandvård, Läkemedel, Vaccin, Tidslinje, Hälsoärenden, Blodvärden, Kontakter, Profil och Inställningar.",
                "Fält som står ensamma under en rubrik, till exempel Överkänslighet i Profil, får rutan utan rubrik framför.",
                "På iPhone är inget ändrat.",
            ]),
        ]),
        Release(version: "0.7", date: date, intro: "En ny del: Kroppsvård, med kroppskarta, behandlingar, smärta över tid och hemövningar. Alla enheter måste uppdateras, och dataformatet är nu 4.", groups: [
            ReleaseGroup("Kroppsvård: ny del", [
                "Ny del i orange: kiropraktor, massage, fysioterapi och naprapat på en sida, med kroppskarta, behandlingar, smärta och hemövningar.",
                "Före: bandet Kroppsvård var blekt och sa ”kommer”. Nu: bandet är i full färg och öppnar en egen sida.",
                "Bandet på första skärmen visar till exempel ”44 behandlingar · 2 övningar”; utan övning står bara behandlingarna.",
                "Tre rutor överst: ”behandlingar”, ”övningar i gång” och ”kr senaste 12 månaderna”. Rutorna är neutrala och aldrig i bärnsten eller rött.",
                "Två lika stora knappar under rutorna: ”Lägg till behandling” i full färg (på Mac också ⌘N) och ”Skriv in smärta” med ram.",
                "På Mac står kroppskartan till vänster och det valda ställets smärta och historik bredvid till höger, så båda syns utan att rulla.",
                "Ett ställe med smärta bara en dag visar ändå en linje två månader bred, med datum under – aldrig klockslag.",
                "Formulären ryms i fönstret på Mac: Avbryt och Spara syns alltid längst ner.",
                "Utan något inskrivet står ”Lägg till din första behandling”; kroppskartan syns ändå.",
                "Med ”Vi två” får varje person sitt eget kort ”Kroppskarta · förnamn”, och förnamnet står vid raderna i övriga kort.",
                "Appen informerar och ger inga råd: den bedömer ingen behandling, ger inget smärtråd och hittar inte på något övningsprogram.",
            ]),
            ReleaseGroup("Kroppskartan", [
                "Kroppen är ritad framifrån och bakifrån bredvid varandra, uppdelad i 34 namngivna ställen, till exempel Ländrygg, Axel, höger och Knä, vänster.",
                "Framsidan visas som när någon står framför dig (personens högra sida till vänster), baksidan som när du ser ryggen (högra sidan till höger). Det står i en rad under kartan.",
                "Ett ställe som syns från båda hållen, till exempel en axel, är ett och samma ställe.",
                "Färgen är den senaste smärtan du skrivit in för stället, 0–10 som du själv känner det: ljus orange för 1–3, mellanorange för 4–6 och full orange för 7–10, om det är inom ett år.",
                "Grått, ”Har historik”, är ett ställe med behandling eller smärta inskriven där senaste värdet är 0 eller äldre än ett år. Ett ställe utan något inskrivet är vanligt, utan färg.",
                "Rubriken har till höger en rad som ”3 zoner med smärta senaste året”, ”Ingen smärta inskriven senaste året” eller ”Inget inskrivet än”.",
                "Under kartan förklarar en rad de fyra utseendena och ”Valt ställe”, och den grå raden ”Tryck på ett ställe för att se dess historik.” säger hur man öppnar ett ställe.",
                "Skärmläsaren läser upp varje ställe med namn, framsida eller baksida och vilket utseende det har.",
            ]),
            ReleaseGroup("Ett ställe", [
                "Tryck på ett ställe: det får en tjock ram, och under kartan står dess namn med en grå rad som ”12 behandlingar · senast 7 av 10 (2026-11-24)”. Ett andra tryck släpper stället.",
                "Ett diagram visar smärtan över tid, med skalan 0–10 hela tiden och en prick för varje värde. En behandlings smärta före och efter blir två prickar på samma dag.",
                "Under diagrammet står stället behandlingar (dag, rubrik och till exempel ”före 7 → efter 3” med dagen efter) och dess smärtanteckningar (dag, ”5 av 10” och anteckningen). Ett tryck öppnar behandlingen eller anteckningen.",
                "Finns inget står ”Inget inskrivet för det här stället.”",
                "Två lika stora knappar: ”Skriv in smärta här” i full färg och ”Lägg till behandling här” med ram. Stället är redan valt i bladet som öppnas.",
            ]),
            ReleaseGroup("Skriv in smärta", [
                "Bladet ”Smärta” (och ”Ändra smärta”) har Avbryt och Spara; på Mac är Escape Avbryt.",
                "Fälten: Person (bara för en ny smärta när ni är två), Ställe (en lista med alla 34 ställen), Dag (Apples kalender, i dag från början), Hur ont (0–10, som du själv känner det) och Anteckning.",
                "Smärtan måste ha ett värde för att kunna sparas. Röda ”Ta bort” finns för en gammal smärta och kan ångras.",
            ]),
            ReleaseGroup("Behandlingar", [
                "En behandling är samma besök som i Tidslinje: inget är flyttat, kopierat eller dubblerat. Ett gammalt besök hos en kiropraktor får ställen och smärta först när du lägger till dem.",
                "Bladet ”Ny behandling” (och ”Ändra behandling”) är Apples eget formulär: Typ, Dag, Status (Klar, Bokad eller Planerad), Vem behandlade, Rubrik, Ställen, Vad gjordes, Smärta, Dagen efter och Kostnad.",
                "Typ är Kiropraktor, Massage, Fysioterapi eller Naprapat. Lämnar du Rubrik tom blir den till exempel ”Kiropraktor, ländrygg”.",
                "Ställen väljer du på en liten kroppskarta i formuläret, och de valda står som ord under den, till exempel ”Ländrygg, Säte och bäcken, höger”.",
                "Smärta före och Smärta efter är var och en valfri, 0–10 som du själv känner det. En framtida dag med status Klar sägs under fältet.",
                "Kostnad skrivs i kronor; decimalkomma går bra. Röda ”Ta bort behandlingen” finns för en gammal behandling och kan ångras.",
                "Kortet ”Behandlingar · N” har kolumnerna Datum, Behandling, Ställen, Smärta, Dagen efter och Kostnad (”650 kr”). 8 rader visas, och ”Visa alla N” öppnar resten.",
                "Ett tryck öppnar besöket som i Tidslinje; högerklick eller långt tryck har ”Ändra behandling”. Under raderna står den grå raden ”Behandlingarna är samma som i Tidslinje.”",
                "Kortet ”Kommande · N” visar planerade och bokade behandlingar med tecknet för planerad och ordet Bokad eller Planerad.",
                "Kortet ”Kostnader” har en rad per år, till exempel ”2026 · 5 behandlingar · 3 245 kr”.",
                "Två nya sorters besök i Tidslinje och i alla besöksformulär: Fysioterapi och Naprapat.",
            ]),
            ReleaseGroup("Dagen efter", [
                "Efter en behandling får du under de närmaste tre dagarna frågan ”Hur kändes dagen efter?” med tre lika stora knappar: Bättre, Som innan och Sämre.",
                "Frågan står överst på Kroppsvård i ett kort i ljus orange och som en rad på Idag på första skärmen, och försvinner när du har svarat.",
                "”Inte nu” gömmer kortet till nästa gång du öppnar appen; ingenting sparas, så frågan kommer tillbaka tills de tre dagarna gått.",
                "Svaret sparas på behandlingen och står sedan i kolumnen Dagen efter och på stället. Appen säger aldrig om det betyder något.",
                "Frågan gäller bara behandlingar med status Klar som gjordes de senaste tre dagarna, aldrig dagens behandling.",
            ]),
            ReleaseGroup("Hemövningar", [
                "Kortet ”Hemövningar · N” visar övningarna som pågår: namn, mängd (till exempel ”3 × 12 · 2 gånger om dagen”), ställen och ”4 av 7 dagar senaste veckan”.",
                "Före en bock står ”Bocka av”; efter står ”Gjord idag”. Ett tryck på bocken sätter dagens bock, och ett tryck till tar bort den.",
                "Veckoraden räknar bara dagar (idag och sex dagar bakåt), utan beröm eller klander.",
                "Övningens första bild syns som en liten bild på raden; ett tryck på raden öppnar ”Ändra övning”.",
                "Bladet ”Ny övning” har Person, Namn, Så gör du, Mängd, Gånger om dagen (1–6), Ställen (en liten kroppskarta), Gavs vid (ett av personens behandlingar eller Inget besök), Gavs av, Startade, Pågår eller Slutade, och Bilder.",
                "Bilder är samma papper som i resten av appen: ett foto eller en fil läggs till och kan tas bort igen. Röda ”Ta bort övningen” finns för en gammal övning.",
                "Övningar som slutat ligger i ”Avslutade övningar · N”, hopfällda; de får ingen påminnelse och ingen bock.",
            ]),
            ReleaseGroup("Påminnelse", [
                "Knappen ”Påminnelse” i kortet Hemövningar har tiden bredvid, eller ”av”. Bladet ”Påminnelse för övningar” har en strömbrytare ”Påminn mig varje dag” och en tid.",
                "En påminnelse om dagen per person, och bara när personen har en övning i gång. Har du inga övningar kommer ingen påminnelse.",
                "Låsskärmen visar bara ”Dags för din påminnelse”: aldrig övningens namn och aldrig ett ord om kroppen.",
                "Tillåter enheten inte påminnelser än säger bladet vad de är till för först, och frågar sedan Apple, som för Läkemedel.",
                "Tiden gäller personen, och en påminnelse sätts bara på en enhet där påminnelser är påslagna.",
            ]),
            ReleaseGroup("Tecken", [
                "Fyra utseenden på kroppskartan har tecken i ”Tecken i appen”: 1–3, 4–6, 7–10 och Har historik. Ett femte, Valt ställe, är tjock ram.",
                "Tre tecken för dagen efter: Bättre (pil upp), Som innan (lika med) och Sämre (pil ner). Pilen gäller hur dagen kändes, aldrig ett värde.",
                "Bocken vid en övning är samma tecken som Klar, och cirkeln före bocken samma som Att göra; de har ingen ny betydelse.",
                "Orange betyder bara Kroppsvård. Rött är fortfarande bara Försenad och bärnsten bara att något saknas.",
                "”Har historik” betyder samma sak på tandkartan och på kroppskartan: något är inskrivet, men inget nytt. Förklaringen säger vilken karta.",
            ]),
            ReleaseGroup("Dataformat 4", [
                "Nytt sparat: Smärta, Övning, och på en behandling ställen, smärta före, smärta efter och dagen efter; på en person tiden för påminnelsen. Dataformatet är nu 4.",
                "Uppdatera ALLA enheter till 0.7 innan du ändrar något. En enhet som ännu har 0.6.1 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Det du redan skrivit är orört: besöken, åtgärderna och allt annat finns kvar och ändras inte.",
                "På en Mac väljer du macOS-versionen i TestFlight, inte iPhone-versionen.",
            ]),
            ReleaseGroup("Guiden", [
                "Guidens del ”Kroppsvård” är ny och bilden görs; ”Tecken i appen” har åtta nya tecken och en ny rad.",
            ]),
        ]),
        Release(version: "0.6.1", date: date, intro: "Rättningar i Tandvård efter första provet på riktiga enheter. Ingen ny uppgift sparas, så dataformatet är detsamma som i 0.6.", groups: [
            ReleaseGroup("Datum", [
                "Före: i den breda vyn (iPad, och iPhone-versionen på en Mac) var datumkolumnen för smal, så ”2023-03-20” stod som ”2023-03-2” med ”0” på nästa rad.",
                "Nu: ett datum står alltid på en rad, med dagen som två siffror, och kolumnen blir bredare när texten är större. Det gäller i hela appen.",
            ]),
            ReleaseGroup("iPhone-versionen på en Mac", [
                "TestFlight på en Mac erbjuder både Mac-versionen och iPhone-versionen. Kör du iPhone-versionen på en Mac säger första skärmen nu det, och att du ska välja macOS-versionen i TestFlight.",
                "Bandens namn på första skärmen bryts inte längre mitt i ordet (”Hälsoärende / n” i den breda vyn); siffran bredvid ger vika först.",
            ]),
            ReleaseGroup("Knapparna överst", [
                "Före: ”Lägg till åtgärd” var en stor knapp i full färg och ”Lägg till besök” en liten knapp med ram inne i kortet Besök.",
                "Nu: två lika stora knappar i full färg, med samma bredd och höjd, sida vid sida under de tre rutorna, på iPhone och Mac.",
                "Den lilla knappen i kortet Besök är borta. På Mac öppnar ⌘N fortfarande ”Ny åtgärd”.",
            ]),
            ReleaseGroup("Bladet Ny åtgärd", [
                "Bladet ”Ny åtgärd” och ”Ändra åtgärd” är ombyggt som Apples egna formulär. Ordningen uppifrån: Person (bara för en ny åtgärd med två personer), Vad gjordes?, Dag, Vid besök, Tänder, Ytor på tanden, Material, Från kvittot, Anteckning och ”Ta bort åtgärden”.",
                "Dag. Före: dagen skrevs som ÅÅÅÅ-MM-DD med knappen ”Idag”. Nu: dagen står som 2026-12-01, och ett tryck på den öppnar Apples kalender direkt under raden.",
                "En gammal åtgärd vars dag bara är en månad eller ett år behåller ett skrivet dagfält i stället för kalendern.",
                "Vid besök. Före: längre ner. Nu: högre upp. När du väljer ett besök sätts ”Dag” till besökets dag.",
                "Tänder. Före: du skrev tandnummer med komma. Nu: en liten tandkarta i formuläret där du trycker på de tänder arbetet gäller och trycker igen för att ta bort en.",
                "Under tandkartan står ”Gäller: Tand 36”, ”Gäller: Tänder 14, 15, 16” eller ”Gäller: Hela munnen”.",
                "Knappen ”Rensa” tar bort alla valda tänder och visas bara när en tand är vald.",
                "Raden ”19 är inget tandnummer.” finns inte längre, eftersom ett tandnummer inte längre skrivs.",
                "Från kvittot. På iPhone öppnar beloppsfälten nu sifferknappsatsen.",
            ]),
            ReleaseGroup("Besök", [
                "Före: att lägga till arbete vid ett besök var gömt bakom ett långt tryck eller högerklick (”Lägg till åtgärd vid besöket”).",
                "Nu: varje rad i kortet Besök har den lilla knappen ”Lägg till åtgärd”, i kolumnen Åtgärder på Mac och under raden på iPhone.",
                "Den öppnar ”Ny åtgärd” med besöket valt och dagen satt till besökets dag. Antalet, till exempel ”2 åtgärder”, står kvar bredvid när det finns arbete.",
                "Långt tryck och högerklick fungerar fortfarande.",
            ]),
            ReleaseGroup("Oförändrat", [
                "Samma dataformat 3 som i 0.6, inget nytt sparat fält, samma uppgifter och samma tecken. Du behöver inte uppdatera enheterna i någon ordning.",
            ]),
        ]),
        Release(version: "0.6", date: date, intro: "En ny del: Tandvård, med tandkarta, åtgärder, besök och tandvårdsstöd. Båda enheterna måste uppdateras.", groups: [
            ReleaseGroup("Tandvård: ny del", [
                "Ny del i rosa: allt om tänderna på en sida, med tandkarta, det som gjorts hos tandläkaren, besöken och det statliga stödet.",
                "Före: bandet Tandvård var blekt och sa ”kommer”. Nu: bandet är i full färg och öppnar en egen sida.",
                "Bandet på första skärmen visar till exempel ”4 besök · 12 åtgärder”; med bara besök står bara ”4 besök”.",
                "Tre rutor överst: ”besök”, ”åtgärder” och ”kr senaste 12 månaderna”. Rutorna är neutrala och aldrig i bärnsten eller rött.",
                "”kr senaste 12 månaderna” lägger ihop det tandläkarbesöken kostade, så som du skrivit kostnaden på besöket.",
                "Knappen ”Lägg till åtgärd” är i full färg; på Mac öppnas den också med ⌘N.",
                "Utan besök, åtgärder eller tandposter står ”Lägg till din första åtgärd”; tandkartan och källorna finns ändå.",
                "Med ”Vi två” får varje person sitt eget kort ”Tandkarta” med förnamnet i rubriken, och förnamnet står vid raderna i övriga kort.",
                "Appen informerar och ger inga råd: den säger aldrig om en tand eller en behandling är bra eller dålig.",
            ]),
            ReleaseGroup("Tandkartan", [
                "32 tänder i två bågar, överkäken ovanför och underkäken under, numrerade som tandläkaren gör (11–18, 21–28, 31–38 och 41–48).",
                "Kartan är ritad som tandläkaren ser dig: din högra sida står till vänster. Det står i en rad under kartan.",
                "Rubriken har till höger en rad som ”28 tänder · 7 med historik”: tänder som finns, och tänder med minst en åtgärd inskriven.",
                "Tre utseenden, förklarade i en rad under kartan: ”Har historik” är tonad, ”Finns inte” är streckad och ”Vald tand” är i full färg.",
                "En tand utan något inskrivet ritas vanlig, utan färg.",
                "Tryck på en tand för att se dess historik under kartan; ett andra tryck på samma tand släpper den.",
                "Under kartan står till exempel ”Tand 36” med ”underkäke, vänster · kindtand · 2 händelser” bredvid.",
                "Därunder står tandens läge när det inte är ”Finns”, tandens anteckning och en rad för varje åtgärd på tanden, med dag, namn och uppgifterna från kvittot.",
                "Tryck på en rad för att ändra åtgärden. Finns inget inskrivet står ”Inget inskrivet för den här tanden.”",
                "Två lika stora knappar: ”Lägg till åtgärd på tand 36” i full färg och ”Ändra tanden” med ram.",
                "”Ändra tanden” öppnar bladet ”Tand 36” med ”Läge” (Finns, Saknas, Utdragen, Ej frambruten, Implantat) och en anteckning.",
                "Utan val räknas tanden som ”Finns”. Har du lagt in en tandutdragning eller ett implantat som åtgärd visas ”Utdragen” eller ”Implantat” av sig själv; det du själv valt gäller före.",
                "Varje tand läses upp av skärmläsaren med nummer, plats, sort och antal händelser.",
                "Två nya tecken i ”Tecken i appen”: ”Har historik” och ”Finns inte”.",
            ]),
            ReleaseGroup("Åtgärder", [
                "Bladet ”Ny åtgärd” (och ”Ändra åtgärd”) har Avbryt och Spara; på Mac är Escape Avbryt. Spara kräver en riktig dag (ÅÅÅÅ-MM-DD) och belopp som går att läsa.",
                "”Vad gjordes?” har tolv sorter: Undersökning, Röntgen, Rengöring, Tandköttsmätning, Fyllning, Rotfyllning, Krona, Bro, Implantat, Tandutdragning, Bettskena och Annat.",
                "”Dag” har knappen ”Idag”. Med två personer väljer du först ”Person” (bara för en ny åtgärd).",
                "”Tänder” skrivs som nummer med komma, till exempel 36, 37. Tomt betyder hela munnen. En grå rad säger vad appen förstod, till exempel ”Gäller: Tänder 36, 37”.",
                "Ett tal som inte är en tand sägs rakt ut, till exempel ”19 är inget tandnummer.”",
                "”Ytor på tanden” (Mesial, Distal, Ocklusal, Buckal, Lingual) visas bara för sorter som görs på en tand, och ”Material” står alltid där.",
                "Avsnittet ”Från kvittot” har Åtgärdskod, Tillståndskod, ”Pris”, ”Referenspris” och ”Ersättning” — det Försäkringskassan betalat.",
                "Raden under börjar ”Skriv bara av det som står på kvittot.” Tomt fält betyder ”inte angivet”, och decimalkomma går bra.",
                "Appen slår aldrig upp en kod, räknar aldrig ut ett belopp och hittar inte på något: allt står som du skrev det.",
                "För ”Tandköttsmätning” kommer två fält: ”Fickor på 4 mm eller mer (antal, som det står)” och ”Blödning (som det står, t.ex. 8 %)”, bara efter papperet från tandhygienisten.",
                "”Vid besök” kopplar åtgärden till ett av personens tandläkarbesök, nyaste först, eller ”Inget besök”. Sist kommer ”Anteckning”.",
                "”Ta bort åtgärden” är röd och tar bort direkt; ”Åtgärden borttagen” visas med en knapp för att ångra.",
                "Kortet ”Hela munnen” samlar åtgärder utan tand, som rengöring, röntgen, tandköttsmätning och bettskena, med ikon, anteckning och uppgifter; 6 rader visas, ”Visa alla N” öppnar resten.",
                "Kortet ”Alla åtgärder” har kolumnerna datum, tänder och åtgärd med uppgifterna i grått under; 10 rader visas, ”Visa alla N” öppnar resten.",
                "Tryck på en rad för att ändra den; högerklick (Mac) eller långtryck (iPhone) ger ”Ändra” och ”Ta bort”.",
            ]),
            ReleaseGroup("Besök och kostnader", [
                "Besöken är samma tandläkarbesök som i Tidslinje. De är inte flyttade, kopierade eller ändrade: Tidslinje är som förut.",
                "Kortet ”Kommande besök” finns bara när ett besök är bokat eller planerat: dag, titel, kontakt och märket ”Bokad” eller ”Planerad”.",
                "Kortet ”Besök” har kolumnerna Datum, Besök (kontakten i grått under), Kostnad (till exempel ”Kostnad 1 150 kr”, annars —), Åtgärder (till exempel ”2 åtgärder”) och Papper (gem med antal).",
                "6 besök visas, ”Visa alla N” öppnar resten. Ett tryck öppnar besöket, som i Tidslinje.",
                "Högerklick eller långtryck på ett besök ger ”Lägg till åtgärd vid besöket”.",
                "Den lilla knappen ”Lägg till besök” öppnar besöksformuläret med sorten tandläkare vald.",
                "Under besöken står en grå rad: ”Besöken är samma som i Tidslinje.”",
                "Kortet ”Kostnader” har en rad per år, till exempel ”2026 · 2 besök · 5 600 kr”, och finns bara när ett besök har en kostnad.",
            ]),
            ReleaseGroup("Tandvårdsstöd", [
                "Kortet ”Tandvårdsstöd — ungefär” finns för varje visad person. Allt här är ungefärligt, och källorna står längst ner.",
                "”Tandvårdsbidrag i år: ungefär 300 kr” följer det år du fyller, enligt ett faktablad med belopp, källa och dag.",
                "Saknas födelsedag står ”Fyll i födelsedag i Profil för att se bidraget.” Är du 19 eller yngre står ”Tandvården är avgiftsfri till och med det år du fyller 19.”",
                "Finns inget belopp för din ålder står ”Appen har inget belopp för din ålder i år — se Försäkringskassan.”",
                "Har du skrivit in när perioden började står ”Period: <första dagen> – <sista dagen>”; annars ”Senaste tolv månaderna: … (ingen periodstart inskriven)”.",
                "Sedan kommer summor för perioden: ”Åtgärder i perioden”, ”Pris, summa”, ”Referenspris, summa” (med hur många åtgärder som har referenspris) och ”Ersättning enligt kvittona”.",
                "När minst en åtgärd har referenspris står en rad om var summan ligger mot de två gränserna, 3 000 och 15 000 kr, bara i ord och utan att räkna ut några kronor.",
                "Grå rad: ”Summorna är det du själv skrivit av från kvittona. Vad du får tillbaka räknar Försäkringskassan ut — appen gör det inte.”",
                "Den lilla knappen ”Ändra” öppnar bladet ”Mitt tandvårdsstöd”: ”Perioden började” (kan lämnas tom) och strömbrytaren ”Jag har tandvård till fast pris (Frisktandvård)”.",
                "Är strömbrytaren på står ”Du har angett tandvård till fast pris: högkostnadsskyddet gäller inte för det som ingår i avtalet.”",
                "När beloppen kontrollerades ett tidigare år än i år står ”Beloppen kontrollerades 2026-11-30. De kan ha ändrats sedan dess.”",
                "Kortet ”Så fungerar stödet” har ett stycke per fakta med länk och ”Källa: … · sidan uppdaterad … · kontrollerad 2026-11-30”.",
                "Källorna är Försäkringskassan, 1177 och TLV. Stycket om 67 år och äldre visas bara när en visad person är 67 eller äldre.",
            ]),
            ReleaseGroup("Så sparas det", [
                "Uppdatera BÅDE iPhone och Mac till 0.6 innan du ändrar något: formatet på uppgifterna är nu 3.",
                "En enhet som ännu har 0.5 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Dina uppgifter ändras inte av uppdateringen; tänder, åtgärder och periodstart är tomma tills du skriver in dem.",
                "Nytt som sparas: en tands läge och anteckning (bara för tänder du sagt något om), varje åtgärd, och per person periodens första dag och om du har tandvård till fast pris.",
                "Åtgärder och tänder ligger i samma fil i iCloud som resten, och varje ändring loggas som förut.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Ännu inte: att Claude läser tandläkarkvitton. Papper sparas som dokument, men åtgärderna skrivs in för hand.",
                "Ännu inte: att appen räknar ut vad Försäkringskassan betalar, eller slår upp en åtgärdskod.",
                "Ännu inte: fickdjup per tand. Tandköttsmätningen är de två raderna som står på papperet.",
                "Kroppsvård, Sinne, Allergier och Kostnader är fortfarande bleka och säger ”kommer”.",
                "Guidens del ”Tandvård” är ny och bilden görs; ”Tecken i appen” har två nya tecken.",
            ]),
        ]),
        Release(version: "0.5", date: "30 november 2026", intro: "Två nya delar: Hälsoärenden och Läkemedel. Första skärmen ordnas nu genom att dra banden. Båda enheterna måste uppdateras.", groups: [
            ReleaseGroup("Hälsoärenden: ny del", [
                "Ny del i blått: varje skada, sjukdom eller sak du vill följa är ett ärende med en egen mapp.",
                "Före: Hälsoärenden var en lista längst ner i Tidslinje, hämtad från de gamla anteckningarna. Nu: en egen sida; allt som togs över finns kvar.",
                "Tre rutor överst: ”pågående”, ”frågor till nästa besök” och ”nästa steg”; de räknar bara pågående ärenden.",
                "Knappen ”Nytt ärende” är i full färg; på Mac öppnas den också med ⌘N.",
                "Kortet ”Att göra nu” finns bara när något väntar: ”Inför besöket” de två dagarna före ett bokat besök, ”Vad sa läkaren?” efter ett besök och steg vars dag har kommit.",
                "Ett steg tickas av med knappen ”Markera klar” (en ring). ”Försenad” i rött visas bara när stegets dag har passerat.",
                "”Pågående” har en rad per ärende: startdag, namn, ”Angivet av läkare” eller ”Egen anteckning” och antal frågor och steg.",
                "”Avslutade” visar period, namn och status som du skrev den; ”Egenvård utan ärende” visar egenvård som inte hör till något ärende. 15 rader visas, ”Visa alla N” öppnar resten.",
                "Utan ärenden står ”Lägg till ditt första ärende”. Med ”Vi två” står förnamnet före dagen.",
                "Bandet på första skärmen visar till exempel ”1 pågående · 2 frågor”.",
                "Idag får tre nya rader: ”Inför besöket: …”, ”Vad sa läkaren? …” och ”Nästa steg: …”.",
            ]),
            ReleaseGroup("Ärendemappen", [
                "Överst står namn, typer, period (”Pågår, sedan …”), status och ”Angivet av läkare” eller ”Egen anteckning”. ICD-10 visas bara om du själv skrivit en kod från ett papper.",
                "Två lika stora knappar: ”Ändra” och ”Avsluta ärendet” (slutdag blir idag); ett avslutat ärende har ”Öppna igen”.",
                "”Nästa steg”: öppna steg med dag först; ”Lägg till steg”, knappen ”Markera klar”, och ”Visa klara” med märket ”Klar”.",
                "Valfri strömbrytare ”Lägg även i PARAGON” (av från början) skickar stegets text till din uppgiftsapp PARAGON på enheten.",
                "”Frågor till nästa besök”: skriv frågan, tryck ”Ställd” när du frågat och skriv läkarens svar; ”Visa besvarade” visar svaret och vid vilket besök.",
                "”Besök”: ”Lägg till besök” (ärendet är förkryssat) och ”Koppla ett besök” som redan finns. Ett bokat besök har märket ”Bokad”.",
                "”Läkemedel” och ”Egenvård” i mappen visar bara läsning; läkemedel ändras under Läkemedel.",
                "”Dagbok”: skriv hur det varit, med en egen siffra 0–10 om du vill. Från tre siffror kommer en mening (”Senast 3 av 10 …, förra gången 4 av 10”) och ett prickdiagram.",
                "Appen bedömer aldrig en siffra; den jämför bara med din egen förra. ”Dokument” och ”Kostnader” (”Besök med kostnad: 2 · Summa 850 kr”) visas när det finns något.",
                "Ett ärende, steg, fråga eller dagboksrad tas bort med ”Ta bort” och kan ångras direkt.",
                "Ännu inte: att ändra ett steg, en fråga eller en dagboksrad; de kan tas bort eller öppnas igen.",
            ]),
            ReleaseGroup("Inför och efter besöket", [
                "”Inför besöket” är en sida med dina öppna frågor och en lista över vad som ändrats sedan förra besöket i samma ärende.",
                "Listan kan ha: dagboksrader, läkemedel som startat eller slutat, blodvärden, dokument, steg klara och steg kvar; tomma rader utelämnas.",
                "Är inget nytt står ”Inget nytt sedan förra besöket”.",
                "”Efter besöket” öppnas med ”Vad sa läkaren?” och frågar ”Vad händer sen?”; en strömbrytare gör svaret till ett nästa steg.",
                "”Inte nu” lägger frågan åt sidan; den försvinner från Idag och du kan skriva svaret senare under besöket i ärendet.",
                "Besöksformuläret i Tidslinje har ett nytt avsnitt ”Hör till ärende” där du kryssar för ett eller flera ärenden.",
                "Ligger dagen framåt och status är ”Klar” står en grå rad: ”Dagen ligger framåt. Välj Bokad eller Planerad.”",
                "Ännu inte: att lägga ett besök i kalendern.",
            ]),
            ReleaseGroup("Läkemedel: ny del", [
                "Ny del i violett: en lista för recept, receptfria läkemedel, växtbaserade produkter och kosttillskott.",
                "Före: läkemedel var en rad text i Profil och en lista längst ner i Tidslinje. Nu: en egen sida; det som togs över från de gamla anteckningarna finns kvar.",
                "Tre rutor: ”används nu”, ”kvar att ta idag” och ”recept går ut snart” (giltig till inom 30 dagar, passerad eller 0 uttag kvar).",
                "Knappen ”Lägg till läkemedel” är i full färg; på Mac öppnas den också med ⌘N.",
                "Bandet visar till exempel ”3 används nu · 2 kvar idag”; Idag får ”2 läkemedel kvar att ta idag”.",
                "Formuläret har namn, sort, styrka, substans, form, dos, varför, vem som skrev ut, tider eller ”Vid behov”, period, recept, ATC-kod, varunummer, ärenden och anteckning.",
                "Skriv bara av ATC-kod och varunummer från förpackningen eller receptet; appen hittar inte på några.",
                "Detaljsidan visar bara fält som är ifyllda, och ”Senaste intag” för 14 dagar. ”Sök på FASS” öppnar en sökning på namnet.",
                "”Sluta använda” frågar slutdag och varför; ”Börja använda igen” tar tillbaka det. Under ”Används inte nu” står de som slutat.",
                "Läkemedel kopplas till ett ärende med ”Hör till ärende”.",
            ]),
            ReleaseGroup("Läkemedel: kortet Idag", [
                "En rad per läkemedel och tillfälle, klockslag först, sedan rutiner som ”Efter frukost”.",
                "Tre lika stora knappar: ”Tagit” (märket ”Klar” med klockslaget), ”Senare” (märket ”Senare”) och ”Hoppa över”.",
                "”Hoppa över” frågar ”Varför?” (valfritt); raden säger sedan ”Hoppade över — …”. ”Ångra” tar bort valet så knapparna kommer tillbaka.",
                "Vid behov har en knapp, ”Tagit nu”; varje tryck är ett intag, och raden säger ”Idag: 07:15 · 13:40”.",
                "Två nya märken i ”Tecken i appen”: ”Senare” och ”Hoppade över”; båda betyder en sak.",
            ]),
            ReleaseGroup("Läkemedel: recept", [
                "Appen kan inte hämta recept från 1177, för det kräver BankID. Uttag kvar och giltig till skriver du själv, från receptet.",
                "Kortet ”Recept” har en länk till 1177 och ”Jämförd med 1177 eller apoteket: …” med knappen ”Jämfört idag”.",
                "Idag nämner ett recept 30 dagar före sista dagen, efter att det gått ut och när inga uttag finns kvar.",
                "Idag säger ”Jämför läkemedelslistan inför besöket” när ett läkarbesök är inom två dagar och listan inte jämförts på över 30 dagar.",
                "Kortet ”Källor och hjälp”: FASS, Janusmed (för vårdpersonal, på eget ansvar), Giftinformationen, 1177 och att ta med listan till läkaren; varje fakta har källa och datum.",
                "Appen kontrollerar aldrig krockar mellan läkemedel och ger inga råd om att börja eller sluta; fråga läkare eller apotek.",
                "Ännu inte: recept inlästa från papper med Claude; papper sparas, men läkemedlen skrivs för hand.",
            ]),
            ReleaseGroup("Läkemedel: påminnelser", [
                "Strömbrytaren ”Påminn vid klockslaget” finns i formuläret när läkemedlet har ett klockslag.",
                "Låsskärmen visar bara ”Dags för din påminnelse”, aldrig namnet.",
                "Påminnelser följer samma val som kvällssammanfattningen: ”Visa på den här enheten”.",
                "Apple frågar om tillstånd första gången du slår på en påminnelse.",
                "Kvällssammanfattningen ”Du har N saker i morgon” räknar inte läkemedel och recept, så den inte kommer varje kväll.",
            ]),
            ReleaseGroup("Profil och Visa på mottagningen", [
                "Före: ”Läkemedel just nu” var en rad du skrev. Nu: listan över läkemedel som används, med dos, tider, varför, start och vem som skrev ut.",
                "Samma lista står i Profil under ”Frågas vid varje besök”, i ”Visa på mottagningen” och i PDF-sammanställningen.",
                "Din gamla rad står kvar under som ”Egen rad från förr”; ingenting försvinner.",
            ]),
            ReleaseGroup("Tidslinje", [
                "Före: tre listor längst ner (Hälsoärenden, Läkemedel och behandlingar, Egenvård). Nu: en grå rad som säger var de finns.",
                "Raden lyder: ”Hälsoärenden och egenvård finns nu under Hälsoärenden, läkemedel under Läkemedel.” Allt som togs över från de gamla anteckningarna finns kvar där.",
            ]),
            ReleaseGroup("Första skärmen", [
                "Före: banden låg i fast ordning. Nu: du ordnar dem genom att dra.",
                "iPhone: håll kvar på en flik och dra den upp eller ner. Mac: dra en flik upp eller ner.",
                "Stora band och små band är två grupper; ett band stannar i sin grupp.",
                "Bandet du håller över får en ram, så du ser var det landar.",
                "Hälsoärenden och Läkemedel är inte längre bleka; fem band säger ännu ”kommer”.",
            ]),
            ReleaseGroup("Färger", [
                "Före: små knappar och länkar på en del-sida hade appens rosa färg, till exempel ”Ring”, ”öppna i Kartor”, webblänkar och gemet.",
                "Nu: de tar delens egen färg.",
                "Rött betyder fortfarande bara ”Försenad”, och Läkemedel och Hälsoärenden använder inte bärnsten.",
            ]),
            ReleaseGroup("Rättat", [
                "En dag med bara månad, som ”juni 2019”, visades en månad för tidigt på en enhet inställd på en tidszon väster om Sverige.",
                "Antal dagar mellan två datum kunde bli en dag fel över en klockomställning när enheten stod på en annan tidszon.",
                "Ett saknat faktablad kan inte längre stoppa appen när Läkemedel öppnas; sidan visas då utan sina källrader.",
            ]),
            ReleaseGroup("Bra att veta", [
                "Uppdatera BÅDE iPhone och Mac till 0.5 innan du ändrar något: formatet på uppgifterna är nu 2.",
                "En enhet som ännu har 0.4 visar allt men sparar ingenting, och säger ”Uppdatera den här enheten först”.",
                "Dina uppgifter ändras inte av uppdateringen; fälten som tillkom är tomma på äldre rader.",
                "Ännu inte: Tandvård, Kroppsvård, Sinne, Allergier och Kostnader som egna delar, och SCORE2 för 70 år och äldre.",
                "Ännu inte: ett eget Apple-konto för henne.",
                "Guidens delar ”Hälsoärenden” och ”Läkemedel” är nya; ”Första skärmen”, ”Tidslinje” och ”Profil och Visa på mottagningen” är ändrade, och deras bilder görs om.",
            ]),
        ]),
        Release(version: "0.4", date: "30 november 2026", intro: "Livslängd, Kontakter och Profil har fått samma utseende som Vaccin, Tidslinje och Dokument. Under Vaccin fyller du nu i flera doser på en gång.", groups: [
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

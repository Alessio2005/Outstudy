# Marketingplan: studenten, verwijzingen en betaalde advertenties

*12 december 2026 · onderdeel van de groeiaanpak (sectie 9 en het marketingdeel van 4.5). Niets hierin is uitgevoerd, ingediend of
ingesteld. Geen Apple Ads-campagne, geen offer code, geen In-App Event en geen social-account is aangemaakt of aangepast.*

**Leeswijzer.** Elk getal heeft een label:

- **[repo]** staat in de code of docs van deze repository (met bestand).
- **[bron]** komt van een externe bron met datum (zie *Bronnen* onderaan). Dat zijn marktgemiddelden, geen cijfers van Outstudy.
- **[aanname]** is een startwaarde om mee te rekenen. Niet gemeten, niet bewezen. Vervang door echte cijfers zodra die er zijn.
- **[nog te controleren]** heb ik niet kunnen verifiëren.

Outstudy heeft **geen** eigen conversiecijfers, retentiecijfers of marketingbudget in de repo. Alles wat daarop lijkt is een rekenvoorbeeld.

---

## 1. Samenvatting

1. **Organisch en via mensen eerst, betaald daarna.** De rekensom in sectie 8.4 laat zien dat Apple Ads op alleen Plus-omzet binnen 12 maanden
   waarschijnlijk niet terugverdiend wordt bij gangbare marktgemiddelden. Apple Ads is hier een kleine test en merkbescherming,
   geen groeimotor.
2. **De uitnodigingsflow mist de basis voor verwijzing.** De deeltekst bevat geen App Store-link en de link is een eigen schema
   (`focusblok://invite/CODE`) dat alleen werkt als de app al is geïnstalleerd (sectie 7.1). Zonder dit is elke verwijzingsactie
   in de rest van dit plan zwak. Dit is een codewijziging voor de implementatiethread; dit PR raakt alleen dit document.
3. **De sterkste eerlijke verhalen zijn tastbaar op beeld:** het blokkeerscherm als je toch Instagram opent, de strikte modus
   (30 seconden wachten en een zin overtypen), de parkeerlijst en het studiegroepje van vier. Alles in de scripts bestaat in de app.
4. **Aanbevolen kern voor de eerste 90 dagen:** TikTok en Instagram Reels door de makers zelf (studenten van Saxion Deventer), 5 tot 10
   studentenambassadeurs met eigen offer code (ook de attributie, zonder tracking-SDK), een scherpe uitnodigingsflow, twee In-App Events rond de
   toetsperiodes, en pas daarna een kleine Apple Ads-test.
5. **Wat ik niet voorstel:** toegang tot contacten, automatisch berichten versturen, beloningen voor 5-sterrenreviews,
   nep-schaarste, of influencers zonder duidelijke reclamemelding.

## 2. Wat de repository al biedt (feitenbasis)

| Onderwerp | Stand | Bron in de repo |
|---|---|---|
| Kernbelofte | Telefoonvrij studieblok met één taak; apps echt op slot via Apple Schermtijd; beloning bij afronden | `README.md` |
| Filmbare momenten | Eigen blokkeerscherm met resterende tijd; elke tik telt als poging; strikte modus (30 s wachten, zin overtypen); pauzetegoed; parkeerlijst; weekring; seizoenen; Live Activity en Dynamic Island | `README.md`, `docs/widget-live-activity.md` |
| Plus | Tentamenmodus, doelen per vak, persoonlijke inzichten, trends, volledige geschiedenis. Blokkeren blijft gratis | `docs/plus.md`, `Sources/FocusApp/Plus/PlusConfig.swift` |
| Prijs | Jaar € 24,99 met 14 dagen gratis, maand € 3,99, variant B jaar € 34,99 (nog niet aangemaakt). Documentatie, geen bewezen App Store Connect-stand | `docs/plus.md` |
| Talen | 8 talen. In `Localizable.xcstrings`: 1126 sleutels (nl is de brontaal); 1122 daarvan staan in elke andere taal (zelf geteld op 2026-12-12) | `Sources/Shared/Localizable.xcstrings` |
| Vrienden | Optioneel account vanaf 16; gebruikersnaam of uitnodigingscode; ranglijst; delen staat standaard uit | `Sources/FocusApp/Social/`, `docs/samen-ontwerp.md` |
| Uitnodigingscode | 8 tekens, 7 dagen geldig, maximaal 20 keer te gebruiken, 20 nieuwe codes per dag; nieuwe code maakt de oude ongeldig | `SocialModels.swift` (`Invite`), `docs/supabase-contract.md` regel 113 |
| Studiegroepjes (Samen) | Maximaal 4 plekken, groepsdoel standaard 40 uur per week, geen plaatsnummers. Backend staat volgens de docs nog niet live | `docs/samen-ontwerp.md`, `docs/security-lanceerchecklist.md` |
| Uitnodigingsmomenten | Kaart na het derde afgeronde blok en (voorbereid) aan het einde van een seizoen, elk hooguit één keer | `SamenView.swift` (`SamenInviteCard`), `ActiveSessionView.swift` |
| Meting | Alleen lokaal op het toestel (`funnel.json`); de gebruiker kan zelf een samenvatting delen. Geen analytics van derden | `Sources/FocusApp/Domain/Funnel.swift`, `README.md` |
| Leeftijdsclassificatie | 4+, social media en chat: nee | `docs/app-store-metadata.md` |

**Tegenstrijdigheden die voor marketing tellen** (voor de auditthread, ik pas ze hier niet aan):

- `docs/app-store-metadata.md` zegt dat de app alleen Nederlands is en adviseert dat in de Engelse beschrijving te zetten. README en
  `docs/localization.md` beschrijven 8 talen. De catalogus bevestigt dat. De metadata is op dit punt verouderd, en dat bepaalt of
  Engelstalige markten kansrijk zijn.
- Geen enkele plek in de repo bevat een App Store-URL of Apple-ID. Er is dus nog niets om naar te linken in bio's, deelteksten en advertenties.
- Support en privacy-URL's staan op `alessio2005.github.io/focus-ios`, een oude naam. Voor bio-links en een landingspagina is een eigen,
  consistente naam beter (`docs/productie-fase1.md` noemt een eigen domein al als voorwaarde voor Universal Links).
- Vrienden is in een Release-build verborgen zolang de serverinstellingen ontbreken (`SocialConfig.swift`). Alle verwijzingsideeën
  hieronder gelden pas als die functie in de uitgebrachte versie aan staat. **[nog te controleren]** in de uiteindelijke build.

## 3. Doelgroep en boodschap

**Beginmarkt: Nederland, 16 jaar of ouder** (het account voor vrienden is 16+). Marktomvang **[bron]**: CBS telt voor 2025/'26 773.270
ingeschrevenen in het hoger onderwijs (hbo 440.220, wo 335.930; tabelcijfers gemarkeerd als voorlopig). Dat is de volledige populatie, niet het bereikbare deel.
Het mbo zit niet in dat cijfer; de onboarding kent MBO wel (`OnboardingFlow.swift`), dus mbo-studenten zijn een legitieme tweede groep.

**Positionering in één zin** (gebaseerd op de eigen metadata): *Studeer zonder afleiding: je afleidende apps gaan echt op slot, je blijft gewoon
bereikbaar.* Bellen en berichten van iOS blijven werken (`README.md`).

**Drie boodschappen, elk gekoppeld aan een bestaande functie:**

| Boodschap | Bewijs op beeld | Functie |
|---|---|---|
| "Mijn telefoon houdt me tegen, niet mijn wilskracht" | Je opent Instagram en ziet het Outstudy-scherm | Schermtijd-blokkade, blokkeerscherm |
| "Eén taak, één blok, klaar" | Taak kiezen, 25 minuten, Live Activity | Studieblok, Pomodoro |
| "Samen studeren zonder wedstrijd" | Groepje van 4 met één weekdoel, geen plaatsnummers | Samen (zodra live) |

**Niet beloven:** hogere cijfers, minder stress of een vast aantal uren winst. Er is geen onderzoek of eigen meting die dat onderbouwt.
Outstudy is ook geen hulpmiddel voor psychische klachten; geen medische taal in content.

## 4. TikTok

### 4.1 Opzet

- **Eén hoofdaccount `@outstudy` (naam te controleren) met de makers in beeld.** Ze zijn echte studenten (Saxion Deventer, `README.md`); dat is het
  sterkste vertrouwenssignaal en kost niets.
- **Ritme [aanname]:** 3 video's per week gedurende 8 weken, daarna beoordelen. Geen getal is bewezen; het doel is genoeg
  uitingen om te leren welk format werkt.
- **Elke video is opnieuw te gebruiken** op Instagram Reels (sectie 5). Plan het materiaal in verticaal 9:16.
- **Opname-test eerst:** controleer of een schermopname het blokkeerscherm van iOS Schermtijd vastlegt. Zo niet, film het scherm met een tweede
  toestel. Test dit vóór je scripts opneemt. **[nog te controleren]**
- **Reactiebeleid:** vragen over privacy eerlijk beantwoorden met de bestaande lijn: zonder account blijft alles op de telefoon, geen advertenties, geen tracking.

### 4.2 Formats

| Format | Wat je ziet | Bewijst |
|---|---|---|
| Poging-teller | Je tikt vijf keer op een geblokkeerde app; het scherm telt mee | Blokkade is echt |
| Strikte modus-challenge | 30 seconden wachten en een zin overtypen om te stoppen | Het kost moeite om te stoppen |
| Parkeerlijst | Gedachte tijdens blok wegzetten, na afloop afvinken | Tegen "ik moet snel iets googelen" |
| Study with me | 25 minuten blok, timer, geen telefoon in beeld | Rust, bruikbaar als achtergrond |
| Tentamenweek-plan | Tentamenmodus: aftelling en "vandaag nog 40 min" (Plus) | Plus-waarde, eerlijk als Plus benoemd |
| Groepje van vier | Vier vrienden, één weekdoel van 40 uur | Samen (zodra live) |

### 4.3 Hooks (eerste 2 seconden, Nederlands)

1. "Ik heb mezelf buitengesloten van Instagram. Dit gebeurde."
2. "Dit scherm zie ik elke keer als ik 'even' wil kijken."
3. "Om te stoppen moet ik eerst 30 seconden wachten en deze zin overtypen."
4. "Tentamen over 9 dagen en mijn telefoon wint nog steeds."
5. "Pak je telefoon na tien minuten alweer? Doe dit."  *(letterlijk uit de beschrijving in `docs/app-store-metadata.md`)*
6. "Wat ik opschrijf als ik mezelf wil afleiden, maar niet mag."  *(parkeerlijst)*
7. "25 minuten, één taak. Ga mee."
8. "Mijn studiegroepje heeft één doel: 40 uur. Niemand staat onderaan."
9. "Ik ben 3 blokken ver en dit krijg ik te zien."  *(derde-blokkaart, afhankelijk van Samen)*
10. "De app die je apps tegenhoudt, gemaakt door studenten uit Deventer."

### 4.4 Zes uitgewerkte scripts

Elke uitwerking: **hook / beelden / tekst op beeld / afsluiting**. Alle getoonde functies bestaan in de app.

**Script 1: de poging-teller (15 s)**
- Hook (0 tot 2 s): zwart scherm, tekst "Ik heb Instagram op slot gezet".
- Beelden: studieblok start, je opent Instagram, het Outstudy-blokkeerscherm met resterende tijd. Herhaal drie keer, snelle knip.
- Tekst: "Poging 1. Poging 2. Poging 3." (het scherm telt pogingen, `README.md`).
- Afsluiting: "Na het blok zie je hoe vaak je het probeerde. Link in bio."

**Script 2: strikte modus (20 s)**
- Hook: "Om te stoppen moet ik dit overtypen."
- Beelden: strikte modus aan; stop-knop; wachttijd van 30 seconden loopt; zin overtypen.
- Tekst: "30 seconden wachten. Een zin overtypen." (precies de regel uit `README.md`).
- Afsluiting: "Meestal zit ik dan al weer in mijn boek."  *(persoonlijke ervaring van de maker, geen algemene claim)*

**Script 3: parkeerlijst (20 s)**
- Hook: "Midden in mijn blok bedenk ik: wat kost die jas ook alweer?"
- Beelden: parkeerlijst openen tijdens het blok, gedachte noteren, terug naar de taak; na het blok afvinken.
- Tekst: "Opschrijven. Doorgaan. Later oppakken."
- Afsluiting: "Dat scheelt me elke keer een uur scrollen."  *(vervangen door een eerlijke eigen ervaring; geen getal noemen)*

**Script 4: study with me, Pomodoro (30 tot 60 s, herhaalbaar)**
- Hook: "25 minuten met mij. Telefoon op slot."
- Beelden: bureau, Live Activity of Dynamic Island met de timer in beeld, aan het eind de pauze.
- Tekst: "Focus 25. Pauze 5." (Pomodoro is instelbaar, `README.md`).
- Afsluiting: "Zelf een blok starten? Outstudy staat in de App Store."  *(pas gebruiken zodra de app echt live is)*

**Script 5: tentamenweek (25 s, benoem dat het Plus is)**
- Hook: "Tentamen over 9 dagen. Mijn plan voor vandaag:"
- Beelden: tentamenaftelling en "vandaag nog 40 min" (`docs/plus.md`, tentamenmodus).
- Tekst: "Tentamenmodus zit in Outstudy Plus. Blokkeren is altijd gratis."
- Afsluiting: "Probeer de gratis versie eerst."  *(consistent met de paywallregels: blokkeren blijft gratis)*

**Script 6: studiegroepje (20 s, pas na livegang van Samen)**
- Hook: "Wij studeren samen voor één doel: 40 uur."
- Beelden: ring met groepsdoel, vier leden met minuten, geen plaatsnummers.
- Tekst: "Alleen vrienden. Jij kiest wat je deelt."
- Afsluiting: "Stuur dit naar je groepje."

### 4.5 Regels voor alle content

- Geen beweringen als "100% onomzeilbaar". Iemand kan Schermtijd in iOS-instellingen aanpassen of de noodknop gebruiken
  (`README.md`: noodknop in Instellingen). Zeg wat de app doet, niet wat er onmogelijk is.
- Alleen schermen en functies tonen die in de uitgebrachte build zitten (richtlijn 2.3.1 in `docs/app-store-metadata.md`).
- Taken, vakken, namen en vrienden in beeld zijn nepgegevens. De app toont taken standaard niet in meldingen
  (`docs/privacy.md`), dus film met een demo-profiel.
- Betaalde of beloonde makers: zie sectie 11.

### 4.6 Opbrengst beoordelen

Per video: weergaven, voltooiingspercentage, opslaan, delen en klikken op de bio-link. Dat zijn cijfers die je in TikTok zelf ziet. Koppel ze aan
installs via een campagnelink (sectie 10). Geen enkel streefgetal hier is gemeten; de eerste 8 weken zijn juist bedoeld om de uitgangswaarden vast te stellen.

## 5. Instagram

| Onderdeel | Aanpak |
|---|---|
| **Reels** | Dezelfde 9:16-video's als TikTok, geen herhaling van platformwatermerken |
| **Stories** | Sjabloon "mijn week" met de weekring; alleen aantallen die de gebruiker zelf kiest te delen |
| **Carrousel** | "Tentamenweek in 5 slides": plan, blokken, parkeerlijst, pauze, rust. Zonder bewering over resultaat |
| **Samenwerking (Collab)** | Studieaccounts (#studygram) met Collab-post; altijd met reclamemelding als er iets tegenover staat (sectie 11) |
| **Bio-link** | Campagnelink naar de App Store (sectie 10); pas live zodra er een App Store-pagina is |

Waarom hier aandacht aan besteden: de makers hoeven geen nieuwe video's te maken, alleen te hergebruiken. De winst zit in bereik bij een iets ouder
publiek en in deelbare Stories van studiegroepjes. **[aanname]** Geen cijfers over bereik per platform gebruikt.

## 6. Studentencommunity's en ambassadeurs

### 6.1 Waar studenten al zijn

Beginnen waar de makers zelf zitten (Saxion Deventer), niet landelijk:

- **Studieverenigingen en opleidingsgroepen** (WhatsApp, Discord, Instagram): één oprecht bericht van een medestudent met één concreet voorbeeld.
  Vraag toestemming bij de beheerder; geen spam in groepen.
- **Introductieweken** (augustus) en **bibliotheken** als moment waarop mensen een studieplek zoeken. Kosten voor een stand of sponsoring zijn **[nog te controleren]**; ik noem geen bedrag.
- **Studieadviseurs en studentbegeleiders**: een korte mail met uitleg wat de app wel en niet doet. Positioneer het als hulpmiddel bij afleiding, nooit als behandeling.
- **Reddit en Discord-servers:** alleen deelnemen als er een echt antwoord is op een vraag. Lees per community de regels over promotie vóór je iets plaatst. **[nog te controleren]** per community.

### 6.2 Ambassadeursprogramma

Doel: 5 tot 10 studenten in de eerste 90 dagen **[aanname]**, elk met een eigen offer code. Zo meet je per persoon zonder tracking van gebruikers.

| Onderdeel | Voorstel |
|---|---|
| Wie | Studenten van 18+ (zodat betaalde samenwerking en reclameregels eenvoudig blijven); kleine accounts met echt studiecontent |
| Wat ze doen | 2 video's per maand in eigen woorden, één Story rond de toetsweek |
| Wat ze krijgen | Plus gratis zolang ze actief zijn en een eigen offer code om uit te delen. Geld alleen als Alessio dat besluit (sectie 13) |
| Attributie | Eén **custom offer code** per ambassadeur (bijvoorbeeld `NAAM`), zie 7.4 |
| Briefing | Eén A4: wat is waar (alleen echte functies), wat niet (geen resultaatbeloftes, geen gezondheidsclaims), reclamemelding verplicht |
| Stoppen | Altijd mogelijk; code uitzetten kan in App Store Connect |

Transparantie: een ambassadeur die iets ontvangt (Plus, geld of producten) is in Nederland reclame (sectie 11). Moet in elke post duidelijk zijn.

## 7. Verwijzing (referral) op basis van de bestaande vriendenfunctie

**Principe: vrijwillig.** De gebruiker kiest zelf wie en wanneer. Outstudy vraagt **geen toegang tot contacten**, stuurt zelf geen berichten en
laat geen reclame in andermans naam verschijnen. Delen gaat via het iOS-deelmenu (`ShareLink`), waar de gebruiker zelf de ontvanger kiest.

### 7.1 Wat er nu is en wat ontbreekt

**Aanwezig [repo]:** `AddFriendView.swift` maakt een code (7 dagen geldig), toont een deelknop met de tekst *"Focus je met me mee in Outstudy? Open Outstudy >
Vrienden > Vriend toevoegen en vul mijn code in: CODE. Of tik op focusblok://invite/CODE"*. `FocusApp.swift` opent die link.
`SocialValidation.inviteCode(from:)` herkent ook `https://host/i/CODE`. Maar:

| # | Gat | Gevolg |
|---|---|---|
| 1 | Deeltekst heeft **geen App Store-link** | Een vriend zonder de app weet niet waar hij hem vindt |
| 2 | `focusblok://` is een eigen schema; er is nog geen website of Universal Link (`SocialModels.swift`: "er is nog geen website") | Een niet-geïnstalleerde app kan niets met de link. Of chat-apps de link aanklikbaar tonen **[nog te controleren]** op echte toestellen |
| 3 | De code overleeft de installatie niet (geen uitgestelde link) | De ontvanger moet de code na installatie zelf intikken; het deeltekstvoorbeeld legt dat wel uit |
| 4 | Vrienden en Samen vragen een account vanaf 16 | Meer wrijving voordat de uitnodiging werkt; terecht privacyvriendelijk, maar het kost aanmeldingen |
| 5 | Uitnodigingskaart komt maar twee keer in een leven | Weinig kansen om te delen |
| 6 | Geen deelbare weekkaart | Studenten delen prestaties graag, maar er is niets deelbaars zonder gebruikersnaam of taak |

**Voor de implementatiethread (niet in dit PR):** App Store-link in de deeltekst; Universal Link op een eigen domein (en dan `https://domein/i/CODE`,
dat al wordt herkend); een deelbare weekkaart zonder taken, vakken en gebruikersnaam.

### 7.2 Ideeën, van licht naar zwaar

| # | Idee | Hoe | Kosten en risico |
|---|---|---|---|
| R1 | **Studeren-samen-uitnodiging verbeteren** | App Store-link in deeltekst, uitnodigingskaart ook na eerste weekoverzicht en bij tentamenaftelling | Klein; alleen code |
| R2 | **Toetsweek-groepje** | Voorgestelde groepsnaam en doel (bijvoorbeeld "Toetsweek, 40 uur") bij het maken van een groepje, 4 plekken | Klein; past in het bestaande ontwerp (max. 4, doel standaard 40 u) |
| R3 | **Deelbare weekkaart** | Afbeelding van de weekring en uren; geen naam, taak of vak, standaard zonder gebruikersnaam | Middel; privacycontrole nodig |
| R4 | **Wederzijdse Plus-beloning** | Beide vrienden krijgen een tijdelijke Plus-periode zodra de uitgenodigde zijn of haar eerste blok afrondt. Gratis offer code via App Store Connect | Middel tot zwaar: vraagt codes uitgeven (mogelijk via de App Store Connect API **[nog te controleren]**), misbruikbeheer, privacytekst. Alessio kiest (sectie 13) |
| R5 | **Campus- en ambassadeurscodes** | Custom offer code per groep of persoon (7.4) | Geen code in de app nodig |

**Voorwaarden voor R4 (aanbevolen eis):** beloon alleen een echte activiteit (eerste afgerond blok van de ander), maximaal een vast aantal beloningen per
persoon, nooit een beloning voor een review of 5 sterren. Apple weert manipulatie van reviews en rankings
(richtlijn 5.6.3 volgens **[bron]**, geciteerd uit een secundaire bron; lees de actuele App Review-richtlijnen). Plus-functies hebben geen invloed op blokkeren,
dus geen conflict met 4.10 (`docs/plus.md`).

### 7.3 Wat we niet doen

- Geen "vind je contacten" en geen leesrecht op het adresboek.
- Geen automatische sms of WhatsApp vanuit de app; geen vooraf ingevulde ontvangerslijst.
- Geen dark patterns: geen valse tellers, geen "nog 1 dag" zonder dat het waar is, geen uitnodiging als voorwaarde om iets basaals te gebruiken.
- Geen verwijzing die Plus-functies afneemt van niet-betalers of blokkeren beperkt.

### 7.4 Offer codes en campagnelinks (attributie zonder tracking)

Apple **[bron]** (App Store Connect Help, 2026-12-12 geraadpleegd):

- Twee soorten: eenmalige codes (batches van 500 tot 25.000, maximaal zes maanden geldig) en **custom codes** zoals `NAAM` voor massaverspreiding
  (geen verplichte einddatum; maximaal 25.000 inwisselingen tegelijk, daarna dezelfde code hergebruiken).
- Limiet: 1 miljoen codes per app per kwartaal, gedeeld over alle abonnementen; één code per klant per aanbieding; tot 10 actieve aanbiedingen per product.
- Doelgroep per aanbod: nieuwe, bestaande of verlopen abonnees; type: gratis, betalen per periode of vooraf betalen.
- Inwisselen via een link (de code achter de link zetten); wie de app niet heeft, wordt eerst naar de download geleid.
- De app moet *Ready for Sale* zijn. Een aanbod is na aanmaken niet meer te wijzigen en een uitgezet aanbod niet meer te heractiveren.

Gevolg voor Outstudy: een ambassadeur of studievereniging krijgt een eigen link naar een gratis proef. Het aantal inwisselingen per code in App Store Connect
is de meting; er komt geen tracking-SDK in de app. **[nog te controleren]**: hoe Outstudy's bestaande abonnement (14 dagen gratis jaar) zich verhoudt tot een extra gratis periode
voor een nieuwe abonnee; de eerlijke prijsregel uit `docs/plus.md` ("Gratis tot ... Daarna € 24,99") moet blijven kloppen voor wie een code gebruikt.

**Campagnelinks** (App Store Connect, App Analytics) geven per kanaal (TikTok-bio, Instagram-bio, ambassadeur) een aparte link. Alleen gebruikers die delen met
ontwikkelaars komen in die cijfers **[nog te controleren]**; verwacht dus een onderschatting.

### 7.5 Meting van verwijzing

Zonder analytics in de app zijn deze bronnen beschikbaar: het aantal ingewisselde uitnodigingscodes (server, `rpc/send_friend_request` met code), het aantal
inwisselingen per offer code, en App Store Connect. Elke nieuwe server-telling vraagt een check in `docs/privacy/` (bewaartermijnen en verwerkingsregister)
vóór invoering. Streefwaarden: geen; eerst 8 weken uitgangswaarde.

## 8. Apple Ads (voorheen Apple Search Ads)

### 8.1 Voorwaarden voordat je betaalt

1. De app staat in de App Store en de metadata is door de ASO-thread gecontroleerd (zonder goede productpagina verbrand je geld).
2. De prijs en proefperiode in App Store Connect kloppen met `docs/plus.md`.
3. Alessio bepaalt het maximale testbedrag (sectie 13). **Ik stel geen bedrag voor.**
4. Er is een manier om resultaat te zien: App Store Connect-cijfers per campagneperiode, en (voor verdere stappen) de attributie-API van Apple. Die vraagt een kleine
   aanroep in de app en een update van de privacytekst; dat hoort bij de analyticsthread.

### 8.2 Structuur (naar Apple's aanbevolen opzet)

Apple adviseert vier soorten campagnes **[bron]** (samenvatting van Apple's help-pagina via zoekresultaat; de pagina zelf was vanuit deze omgeving niet te openen):
merk, categorie (generiek), concurrent en ontdekking. Merk-, categorie- en concurrentcampagnes met exacte zoekwoorden en *Search Match* uit;
ontdekking met brede zoekwoorden en *Search Match* aan, plus negatieve zoekwoorden uit de andere drie.

| Campagne | Doel | Zoekwoorden (startlijst, eerst controleren in Apple Ads-suggesties) | Opmerking |
|---|---|---|---|
| **Merk** | Merknaam beschermen | `outstudy`, `out study` | Laag volume; voorkomt dat anderen op je naam bieden |
| **Generiek** | Mensen die nog geen app kennen | Uit `docs/app-store-metadata.md`: `studeren`, `concentratie`, `pomodoro`, `schermtijd`, `apps blokkeren`, `huiswerk`, `tentamen`, `timer` | Dit zijn ook je ASO-trefwoorden, dus pas ze eerst organisch |
| **Concurrent** | Mensen die een vergelijkbare app zoeken | Voorbeelden van focus- en blokkeer-apps; namen vooraf valideren in Apple Ads | Gewoonlijk lagere tap-rate en hogere kosten per tik **[bron]** |
| **Ontdekking** | Nieuwe zoektermen vinden | Breed + *Search Match*, met negatieven | Nieuwe goede termen overzetten naar *Generiek* |

Overige keuzes:

- **Land:** Nederland eerst; andere landen alleen in aparte campagnes met eigen budget (zo adviseert Apple bij uitbreiding **[bron]**).
- **Doelgroep:** alleen leeftijd 18+ is expliciet te targeten. Apple staat targeting van accounts onder 18 niet toe en toont aan minderjarigen geen gerichte advertenties.
  Met "alle leeftijden" kun je alsnog jongeren bereiken **[bron]** (Apple, zoals samengevat via zoekresultaat). Kies bewust: de accountfuncties zijn 16+, de app zelf 4+.
- **Custom Product Pages:** koppel per advertentiegroep een pagina met passende screenshots (apps blokkeren, tentamen, samen). Aantal en regels
  **[nog te controleren]** in App Store Connect.
- **Biedingen:** begin op de door Apple Ads voorgestelde bieding en stuur bij op werkelijke cijfers. Geen bedragen in dit plan.

### 8.3 Marktgemiddelden (extern, niet van Outstudy)

| Meting | Waarde | Bron en datum |
|---|---|---|
| Mediane kosten per tik (CPT), zoekresultaten, wereldwijd | circa $ 0,92 | AppTweak Apple Ads Benchmarks (2026-editie, via zoekresultaat) |
| Idem, Verenigde Staten | circa $ 1,91 | idem |
| Idem, Duitsland / Frankrijk / VK | circa $ 1,11 / $ 0,92 / $ 1,35 | idem |
| CPT Productiviteit / Onderwijs (VS, 2025) | $ 1,74 / $ 1,52 | AppTweak, ruim 2.800 adverteerders |
| Mediane kosten per install (CPI), zoekresultaten | circa $ 1,80 (oudere editie) | AppTweak |

Nederland staat niet in de gevonden lijst; er is **geen** NL-getal voor Productiviteit of Onderwijs. De bronpagina zelf kon ik niet openen (host geblokkeerd); de cijfers
komen uit samenvattingen van zoekresultaten. **Controleer ze op de bronpagina vóór gebruik.**

### 8.4 LTV en CAC: is betaald verantwoord?

**Netto-inkomsten per abonnee [rekening op basis van repo-prijzen, plus aannames].**

- Jaarprijs € 24,99 inclusief 21% btw → € 20,65 excl. btw. **[aanname: NL-btw van 21%; Apple draagt de btw af en rekent de commissie over de prijs excl. btw]**
- Met Apple's Small Business Program (15% commissie; vereist inschrijving en minder dan $ 1 miljoen proceeds **[bron]**) → **circa € 17,55 per jaarabonnee**.
  Met 30% commissie → circa € 14,46.
- Maand: € 3,99 → circa € 3,30 excl. btw → circa € 2,80 per maand bij 15%.

**Break-even kosten per install** (12 maanden terugverdienen) = *aandeel installs dat betaalt* × *netto per betalende klant*.

| Aandeel installs dat betaalt (**aanname**) | Break-even CPI bij € 17,55 | Bij 2 jaar, 28% verlenging (€ 22,47 per betaler) |
|---|---|---|
| 1% | € 0,18 | € 0,22 |
| 2% | € 0,35 | € 0,45 |
| 3% | € 0,53 | € 0,67 |
| 5% | € 0,88 | € 1,12 |

De verlenging van 28% komt van RevenueCat **[bron]**: 28% van de jaarabonnees van freemium-apps blijft na één jaar, 27% bij apps met harde paywall. Dat is
een gemiddelde over alle apps, niet voor studenten. Het aandeel van 2,1% download-naar-betaald op dag 35 voor freemium-apps (zelfde bron) is de enige externe
referentie die ik vond, met de kanttekening dat de bron zelf het begrip "trial-to-paid" en "download-naar-betaald" door elkaar lijkt te gebruiken.

**Vergelijk met wat een install kost** (CPI = CPT gedeeld door het aandeel tikken dat tot een install leidt; alles **[aanname]**):

| CPT (aanname) | Tik-naar-install 25% | 35% | 50% |
|---|---|---|---|
| € 0,50 | € 2,00 | € 1,43 | € 1,00 |
| € 1,00 | € 4,00 | € 2,86 | € 2,00 |
| € 1,50 | € 6,00 | € 4,29 | € 3,00 |

**Conclusie bij deze aannames.** Zelfs de goedkoopste cel (€ 1,00 per install) ligt boven de break-even bij 5% betalers (€ 0,88). Het
marktgemiddelde van circa 2% betalers geeft een break-even van circa € 0,35. Op alleen Plus-omzet is betaald werven binnen een jaar dus
**waarschijnlijk niet rendabel** tenzij de werkelijke CPI in NL veel lager uitvalt of de betaalconversie van Outstudy ver boven het gemiddelde ligt.
Dat kan alleen echte data uitwijzen; daarom is de eerste test klein.

Ook belangrijk: een gratis gebruiker heeft een waarde die hier niet is meegerekend (verwijzingen, bereik, retentie). Dat mag alleen meetellen als je het meet (sectie 10).

### 8.5 Testplan en stopregels (voorstel, aanname)

1. **Week 1 tot 4:** alleen *Merk* en een kleine *Generiek* met een door Alessio vastgesteld maximum per dag. Doel: tik-naar-install, CPT en eerste-blokaandeel zien,
   geen omzetdoel.
2. **Beoordelen op installs en eerste afgeronde blokken**, niet op omzet: bij weinig installs zijn er te weinig betalers om iets te concluderen (bij 100 installs en 2% verwacht je 2 betalers).
3. **Stopregel [aanname]:** CPI hoger dan het dubbele van de break-even CPI na 100 installs → pauzeren en herzien. Minder dan 100 installs → niet beslissen op CPI.
4. **Schalen** alleen als CPI onder de break-even ligt of als verwijzing/retentie aantoonbaar meer waarde geeft dan Plus alleen.
5. Elke wijziging (bod, zoekwoord, pagina) één tegelijk, met datum, zodat effect toe te schrijven is.

## 9. Seizoenen en In-App Events

### 9.1 Kalender (studiejaar 2026/2027) [bron]

Instellingen publiceren eigen kalenders; tentamendata verschillen. Gevonden voor 2026/2027:

| Moment | Datum | Bron |
|---|---|---|
| Introductieweken | grofweg 16 tot 25 augustus 2026 (Radboud, EUR, Windesheim) | instellingspagina's |
| Start collegejaar | 31 augustus 2026 (UvA, EUR, Windesheim); blok 1 UU 7 sept tot 15 nov 2026 | idem |
| UU blok 2 | 16 nov 2026 tot 7 feb 2027 | UU-jaarkalender |
| UvA semester 1 / 2 | 31 aug 2026 tot 29 jan 2027 / 1 feb tot 25 juni 2027 | UvA-kalender |
| UU blok 3 / 4 | 8 feb tot 25 apr / 26 apr tot 2 juli 2027 | UU-jaarkalender |

**Nog te controleren:** de kalender van Saxion Deventer, waar de makers studeren, en exacte tentamenweken. Introductieweken van 2027 zijn nog niet gevonden; neem 2026 als schatting.

**Aansluiting op de app:** seizoenen in Outstudy zijn "één onderwijsperiode (8 tot 10 weken); de laatste week is de toetsweek" (`Progression.swift`). Een seizoen-event sluit dus direct aan.

### 9.2 Apple's In-App Events [bron]

Apple beschrijft ze als "timely events within apps"; ze verschijnen als kaart op de productpagina, in zoekresultaten en (als Apple ze kiest) op Vandaag. Gebruikers kunnen een melding aanzetten bij de start.
Wie de app niet heeft, kan hem vanaf de kaart downloaden. Er geldt een maximum van 10 gelijktijdig gepubliceerde events **[bron]**.
**Nog te controleren in App Store Connect:** maximale duur, de lijst met badges, benodigde afbeeldingen en hoe ver vooruit je kunt plannen (die pagina's waren vanuit deze omgeving niet te openen en
bronnen spraken elkaar tegen).

### 9.3 Voorstel voor events (alleen op functies die er al zijn)

| Event (werktitel) | Wanneer (aanname, verifieer per instelling) | Wat de student ziet | Functie in de app |
|---|---|---|---|
| **Toetsweek-sprint** | Januari 2027 rond de eerste toetsweken | "Haal een weekdoel in de toetsweek" | Weekdoel, tentamenaftelling (Plus) |
| **Nieuw seizoen** | 1 feb 2027 (UvA sem. 2), 8 feb (UU blok 3) | "Begin het nieuwe seizoen met een plan" | Seizoenen, `SamenInviteCard(.seasonEnd)` |
| **Samen 40 uur** | Direct na het livegaan van Samen | "Maak een groepje van 4" | Studiegroepje (doel standaard 40 u) |
| **Laatste sprint** | Mei tot begin juli 2027 | "Tentamens en herkansing" | Tentamenmodus, pauzetegoed |
| **Terug naar school** | Half augustus 2027 | "Start je studiejaar zonder afleiding" | Onboarding (12 stappen), eerste blok |

Eisen: het event moet op de dag zelf werkelijk in de app te beleven zijn; "Toetsweek-sprint" mag geen nieuwe functie beloven. Een deep link vanuit het event vraagt dat de app die URL opent;
nu verwerkt `FocusApp.swift` alleen `focusblok://invite`, `today`, `session` en `repeat`. **[nog te controleren]** welk linktype Apple voor event-deep-links accepteert; zo nodig codewerk voor de implementatiethread.

### 9.4 Overige momenten

- **Nieuwjaar (1 januari):** voornemens-content in plaats van schermtijd-schaamte; geen schuldgevoel.
- **Elke zondagavond:** "plan je week" past bij de weekring.
- Nominatie voor featuring via App Store Connect: bij een grote update (nieuwe versie met Samen) overwegen. **[nog te controleren]** proces en timing.

## 10. Meten zonder gebruikers te volgen

| Wat | Bron | Beperking |
|---|---|---|
| Weergaven, tikken, installs per kanaal | App Store Connect, campagnelinks | Alleen gebruikers die delen met ontwikkelaars |
| Inwisselingen per ambassadeur | Offer code-rapportage | Geen koppeling met gedrag in de app |
| Proefstarts en betalingen | App Store Connect | Geen kanaalkoppeling zonder campagnelink of code |
| Vriendenuitnodigingen die lukten | Server-telling (zodra privacycheck klaar) | Niet te koppelen aan een persoon zonder privacyvoorbehoud |
| Eerste-bloktempo en retentie dag 1/7/30 | Lokaal `funnel.json`, door tester zelf gedeeld (`Funnel.swift`) | Alleen een testgroep, geen totaaloverzicht |

Elke uitbreiding (attributie-API, server-telling) hoort bij de analyticsthread en vraagt eerst een update van `docs/app-store-privacy.md` en `docs/privacy/`.

## 11. Randvoorwaarden

| Onderwerp | Regel |
|---|---|
| **Reclamemelding (NL)** | Reclame via social media moet herkenbaar zijn. Een "relevante relatie" ontstaat bij betaling of ander voordeel, ook gratis Plus of een product. Gebruik duidelijk "#ad" of "Reclame" (Reclamecode Social Media & Influencer Marketing, versie 2022 **[bron]**). Laat de actuele tekst controleren op reclamecode.nl |
| **TikTok** | In de EER vraagt TikTok een Branded Content-schakelaar bij reclameposts; ambassadeurs moeten hem aanzetten **[bron, 2022; controleer actuele regels]** |
| **Minderjarigen** | Accounts en uitnodigingsfuncties zijn 16+. Content mag geen gericht beroep doen op jongeren onder 16. Apple Ads richt zich expliciet op 18+ (sectie 8.2) |
| **Privacy** | Geen advertenties en geen tracking is een uitspraak in de eigen metadata (`docs/app-store-metadata.md`); marketing mag dat niet tegenspreken. Elke nieuwe meting eerst door de privacydocs |
| **App Store** | Alleen aangeven wat de build kan (richtlijn 2.3.1); geen manipulatie van reviews of rankings; geen verplichte beoordeling |
| **Prijsregel** | In reclame dezelfde eerlijke prijsweergave als de paywall: prijs, proefduur, automatische verlenging, opzeggen via Apple (`docs/plus.md`) |
| **Gezondheid** | Geen claims over concentratiestoornissen, stress of slaap; Apple Health blijft optioneel en alleen-lezen |

## 12. Plan voor de eerste 90 dagen

| Periode | Wat | Afhankelijk van |
|---|---|---|
| **Voor livegang** | Opname-test blokkeerscherm; 10 video's voorraad; ambassadeursbriefing; Saxion-kalender uitzoeken; App Store-link en landingspagina | App Store-pagina, ASO-thread |
| **Week 1 tot 2** | Lancering op TikTok en Instagram; berichten in studiegroepen waar de makers lid zijn; 2 offer codes testen met eigen toestel | Offer codes in App Store Connect (Alessio) |
| **Week 3 tot 6** | 3 video's per week; 5 ambassadeurs; eerste In-App Event "Toetsweek-sprint" of "Nieuw seizoen" naargelang de datum | Event-regels in App Store Connect |
| **Week 7 tot 8** | Beoordeel formats, kies de twee beste; kleine Apple Ads-test met *Merk* en *Generiek* | Budgetbesluit, analytics |
| **Week 9 tot 12** | Verbeterde uitnodigingsflow (R1 tot R3) in een build; Samen-event als Samen live is | Implementatiethread |

**Afhankelijkheden met andere threads:** ASO en screenshots (sectie 8.2 gebruikt de trefwoorden); paywall en prijzen (offer codes en eerlijke prijsregel);
analytics (attributie, privacy); App Store Connect-handleiding (aanmaken van codes en events); implementatie (uitnodigingsflow, deelbare weekkaart, event-deep-links).

## 13. Beslissingen voor Alessio

1. **Testbudget Apple Ads:** welk bedrag mag verloren gaan? (Dit plan noemt er geen.)
2. **Ambassadeurs:** alleen gratis Plus en een eigen code, of ook een geldelijke vergoeding?
3. **Beloning voor verwijzing (R4):** wel of niet? Aanbevolen: eerst R1 tot R3, dan met echte data over delen beslissen.
4. **Eigen domein:** voor bio-link, landingspagina en Universal Links, in plaats van de oude `focus-ios`-pagina.
5. **Eerste markt:** alleen Nederland, of ook Engelstalig? De app bevat 8 talen, maar de huidige metadata zegt Nederlands.

## Bronnen

Geraadpleegd op **2026-12-12** tenzij anders vermeld. Hosts als `ads.apple.com`, `searchads.apple.com` en `apptweak.com` waren vanuit deze omgeving niet te openen; de inhoud
daarvan komt uit samenvattingen van zoekresultaten en moet op de bronpagina worden nagelopen.

- Apple, *Set up subscription offer codes* (App Store Connect Help): https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-subscription-offer-codes (rechtstreeks gelezen)
- Apple, *Overview of In-App Events* (App Store Connect Help): https://developer.apple.com/help/app-store-connect/offer-in-app-events/overview-of-in-app-events (rechtstreeks gelezen; limieten en badges niet daar)
- Apple, *Structure campaigns* (Apple Search Ads Help): https://searchads.apple.com/help/campaigns/0056-structure-campaigns (alleen via zoeksamenvatting)
- Apple, *Modify audience settings* (leeftijdsbeperkingen): https://searchads.apple.com/help/advanced/0021-set-campaign-refinements (alleen via zoeksamenvatting)
- AppTweak, *Apple Ads benchmarks 2026*: https://www.apptweak.com/en/aso-blog/apple-ads-benchmarks (alleen via zoeksamenvatting)
- RevenueCat, *Subscription app trends and benchmarks 2026*: https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026 (via zoeksamenvatting)
- RevenueCat, *Apple Small Business Program*: https://revenuecat.com/blog/engineering/small-business-program (via zoeksamenvatting)
- CBS, *Hoger onderwijs; eerstejaarsstudenten* en *internationale studenten, onderwijskenmerken*: https://www.cbs.nl/nl-nl/cijfers/detail/85422NED (via zoeksamenvatting; voorlopige cijfers)
- Reclamecode Social Media & Influencer Marketing 2022: https://ddma.nl/download/13057 en https://ondernemersplein.overheid.nl/wetten-en-regels/reclameregels-voor-social-media-influencer-marketing/
- TikTok, *Changes to personalised ads in the EU*: https://newsroom.tiktok.com/en-eu/changes-personalised-ads-eu; Europese Commissie, TikTok-toezeggingen 2022: https://commission.europa.eu/system/files/2022-06/2022.06.15_tiktok_updated_commitments.pdf
- Academische kalenders: UvA https://www.uva.nl/binaries/content/assets/uva/nl/onderwijs/bachelor/praktische-zaken/2026-2027-academische-kalender-nl.pdf, UU https://students.uu.nl/sites/default/files/Facultaire%20Jaarkalender%202026-2027%20%28PDF%29.pdf, EUR https://www.eur.nl/essb/onderwijs/welkom/bachelor, HZ https://hz.nl/uploads/documents/1.4-Over-de-HZ/1.4.4-Jaarrooster/2026-2027/20251212-HZ-jaarrooster-2026-2027-NL.pdf
- TikTok-casestudies voor onderwijs (alleen leverancierscijfers, niet gebruikt voor getallen in dit plan): https://www.tiktok.com/business/en/inspiration/educatly-757

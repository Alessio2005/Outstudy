# App Store Connect: groei-playbook

*12 december 2026 · opgesteld door Claude op basis van de repository (commit `4549c6c`, `main`) en Apples officiële documentatie, geraadpleegd op 12 december 2026.*

**Wat dit document is, en wat niet.** Dit is een controlelijst met aanbevelingen, geen verslag van wat er in App Store Connect staat.
Claude heeft **geen toegang** tot App Store Connect gehad. Niets hieronder is daar bekeken, ingevuld of veranderd, en de kolom
"Docs nu" beschrijft wat **de repository** zegt, niet wat er live staat. 👤 = Alessio moet het zelf doen of bevestigen
(account, overeenkomsten, indienen, betalen). Geen enkel cijfer over conversie of downloads is verzonnen; er zijn er geen.

**Verwante threads.** Teksten en screenshots (ASO), paywall-ontwerp, meting en code-aanpassingen staan in andere threads.
Dit document zegt welke *instelling* waar hoort en wat je moet controleren; de precieze woorden van titels en beschrijvingen
horen bij de ASO-thread.

## 1. Eerst dit: de tien dingen die het meeste schelen

| # | Wat | Waarom het ertoe doet | Wie |
|---|---|---|---|
| 1 | **Privacylabels, privacy manifest en de Release-build met elkaar in lijn brengen** (§7). Release heeft nu een Supabase-URL en -sleutel, het manifest zegt nog "niets verzameld". | Kans op afkeuring of een onjuist label (richtlijn 5.1.1, App Privacy). Dit is de grootste blokkade. | 👤 + code-thread |
| 2 | **Eén vastgestelde set metadata** (naam, ondertitel, copyright, talen) kiezen. Er staan nu drie verschillende ondertitels in de docs (§3.2). | Wat je indient is wat je zoekterm-ranking en je conversie bepaalt. | 👤 kiest, ASO-thread levert tekst |
| 3 | **Support- en privacy-URL controleren** (§3.6). De app en docs wijzen naar `…github.io/focus-ios/…`, de repository heet `Outstudy`. | Een niet-werkende URL is een afkeuring (2.1) en de privacyverklaring is verplicht. | 👤 |
| 4 | **Overeenkomst Betaalde apps, bank, belasting, DSA-trader-status** (§5.1). | Zonder dit laadt geen enkel abonnement, ook niet in TestFlight, en kan de app in de EU verdwijnen. | 👤 |
| 5 | **Aanmelden bij het Small Business Program** (§5.1). | 85% in plaats van 70% van elke abonnementseuro vanaf dag één, volgens Apple. | 👤 |
| 6 | **Abonnementen aanmaken zoals in §5**, met een duidelijke weergavenaam per variant en zonder Family Sharing. | Eenmaal aan kan Family Sharing niet meer uit. | 👤 |
| 7 | **Billing Grace Period aanzetten, en controleren dat de app grace-gebruikers echt als Plus telt** (§5.8). | Minder onvrijwillige opzeggingen; de code lijkt dit nu te missen. | 👤 + code-thread |
| 8 | **Abonnementsinformatie in de app-beschrijving en voorwaarden** (§3.4, §5.12) zonder vaste prijs in de tekst. | Richtlijn 3.1.2(c) en 2.3.1(a); `voorwaarden.md` mist nu het abonnementsartikel. | 👤 + ASO-thread |
| 9 | **App Review-notities aanvullen** met Apple/Google-login en Plus (§8). | Voorkomt een afwijzing met "kan functie niet vinden". | 👤 |
| 10 | **Meting zonder SDK opzetten**: App Analytics, campagnelinks en Subscription-analytics (§6). | Dit is de enige meting die past bij "geen tracking" en die vanaf dag één bestaat. | 👤 |

Pas **na** het live staan van v1.0 kun je Product Page Optimization gebruiken (§4.1) en pas na de eerste echte abonnees
bestaan er gegevens over conversie en churn. Plan dus experimenten ná de lancering, niet ervoor.

## 2. Tegenstrijdigheden en verouderde punten die ik in de repository vond

Alles hieronder is zichtbaar in de bestanden zelf; niets is live gecontroleerd.

| # | Bevinding | Waar | Aanbeveling |
|---|---|---|---|
| T1 | `docs/app-store-metadata.md` zegt "De app zelf is alleen Nederlands" en stelt alleen NL en EN voor. `project.yml` (`CFBundleLocalizations`), `docs/localization.md` en `docs/app-store-compliance.md` M-6 zeggen: 8 talen. | `docs/app-store-metadata.md` §2 | Het metadata-document bijwerken: de Engelse zin "Note: the app is in Dutch" schrappen als de 8 talen kloppen. 👤 loop de app in elke taal door vóór indienen. |
| T2 | Drie verschillende ondertitels: `Studeer zonder afleiding` (metadata.md), `Telefoonvrij studeren` (compliance M-1), `Studeer meer dan je vrienden` (localization.md). Twee namen: `Outstudy` en `Outstudy: Focus vs Friends`. | drie docs | Eén set kiezen (§3.1, §3.2). |
| T3 | Copyright: `2026 Alessio [achternaam]` tegenover `2026 Alessio, Isabelle en Ties`. | metadata.md vs compliance M-1 | 👤 kies de juridische naam die het Apple-account en de DSA-verklaring gebruiken. |
| T4 | Support- en privacy-URL staan op `alessio2005.github.io/focus-ios/…` (ook in `AppLinks.swift`). De GitHub-repository heet `Outstudy`; GitHub Pages van een projectsite gebruikt de repositorynaam in het pad. Ik kon de URL's niet openen (mijn netwerk blokkeert die host), dus ik weet niet of ze werken. | `Sources/FocusApp/Domain/AppLinks.swift:8-10`, metadata.md | 👤 open de drie URL's in een privévenster. Werken ze niet: pad aanpassen in de app **en** in App Store Connect. |
| T5 | `docs/app-store-privacy.md` deel 1 zegt "Data Not Collected", en `docs/privacy/app-privacy-labels.md` zegt dat het manifest leeg moet blijven "zolang de Release-build geen server-URL heeft". `project.yml` bevat nu `FOCUSBLOK_SUPABASE_URL` en een publishable key voor alle configuraties; `FOCUSBLOK_SOCIAL_DEMO` is alleen in Debug aan. Dus Release heeft Vrienden. `Sources/Shared/PrivacyInfo.xcprivacy` zegt nog "geen verzamelde gegevens" en `docs/compliance/PrivacyInfo-met-account.xcprivacy` is niet doorgevoerd (P-1 staat op ⏳). | `project.yml`, `Sources/Shared/PrivacyInfo.xcprivacy` | Zie §7. Dit moet vóór de eerste indiening kloppen. |
| T6 | `docs/plus.md` stap 6 zegt dat de app een abonnement in respijt als actief telt. `PlusStore.refreshEntitlements()` slaat transacties over waarvan `expirationDate < Date()`. Of `Transaction.currentEntitlements` een transactie in grace period nog teruggeeft met een verstreken einddatum heb ik niet kunnen vaststellen; Apples pagina over onvrijwillige churn laadde bij mij niet. | `Sources/FocusApp/Plus/PlusStore.swift` (`refreshEntitlements`) | In de sandbox testen (§5.8) en zo nodig de abonnementsstatus (`Product.SubscriptionInfo.status`, toestand *in grace period*) gebruiken. Code-thread. |
| T7 | Er is geen `PurchaseIntent`-afhandeling in `Sources/`. Zonder die afhandeling is een gepromote in-app aankoop niet zichtbaar in de App Store als je hem aan alle gebruikers toont (Apple). | zoekopdracht in `Sources/` | Eerst code, dan pas promoten (§5.10). Code-thread. |
| T8 | `StoreKit/Outstudy.storekit` heeft alleen `nl` en `en_US` lokalisaties; `plus.md` stap 4 noemt 8 talen voor App Store Connect. Dat is geen fout (het bestand is voor lokaal testen), maar test de overige talen dus niet lokaal. | `StoreKit/Outstudy.storekit` | Alleen ter informatie. |
| T9 | `docs/voorwaarden.md` bevat geen artikel over het abonnement (zoekopdracht op "Plus" en "abonnement" gaf niets). `plus.md` stap 9 vraagt dat vóór indienen. | `docs/voorwaarden.md` | Toevoegen; dit hoort bij 3.1.2. 👤 laat juridisch nalezen. |
| T10 | De beschrijvingen in `app-store-metadata.md` noemen Plus, Apple Health, widgets en Live Activities niet. `docs/review-notes.md` ("Controle vóór indienen") eist dat de beschrijving de Apple Health-koppeling en de medische disclaimer noemt. | metadata.md, review-notes.md | Toevoegen (§3.4). |
| T11 | `docs/review-notes.md` noemt inloggen met Apple/Google niet, terwijl `docs/social-login.md` ("App Store Connect") dat vraagt. De menupaden in de notitie ("Beloningen > Vrienden") kunnen na de recente designwijzigingen (#41, #42) verouderd zijn. | review-notes.md | Zie §8. |
| T12 | Leeftijdsclassificatie: `app-store-metadata.md` zegt "4+ blijft juist"; `app-store-compliance.md` L zegt dat *Health or Wellness Topics* met Apple Health opnieuw bekeken moet worden. Beide staan er; de laatste is nog open. | beide docs | Zie §3.5. |
| T13 | De screenshotjob in `.github/workflows/ios-build.yml` kiest de eerste beschikbare iPhone-simulator (`name.start_with?("iPhone")`). De pixelmaat van de uitvoer is dus niet vastgelegd, en de job maakt alleen sets in `nl`, `nl` donker, `en`, `de` en een pseudo-taal; `fr`, `es`, `it`, `pt-BR` en `tr` ontbreken. De job draait alleen bij handmatige start. | `.github/workflows/ios-build.yml` (job `screenshots`) | Zie §3.7. |
| T14 | `docs/app-store-compliance.md` G-2 noemt "Account (e-mail, gebruikersnaam, wachtwoordhash)", terwijl de privacylabels en `social-login.md` zeggen dat er geen e-mail wordt gevraagd. | compliance.md G-2 | Eén waarheid: kloppen de bewaartermijnen met de huidige backend? Dit raakt de privacyverklaring. |
| T15 | Support-contact is een Saxion-studentenadres (`docs/support.md`). | `docs/support.md` | Studentenadressen verlopen vaak na afstuderen. Kies een adres dat blijft werken; Apple eist dat de support-URL naar echte contactgegevens leidt (§3.6). 👤 |
| T16 | `docs/plus.md` noemt een A/B-test met een tweede jaarproduct (€ 34,99, `…yearly.b`) met dezelfde weergavenaam en beschrijving als het A-product (ook in `Outstudy.storekit`). | `plus.md`, `Outstudy.storekit` | Risico bij App Review en geen goede meetmethode; zie §5.11. |

## 3. App-informatie en productpagina

Per instelling: **Waar** · **Docs nu** (repository) · **Aanbeveling** · **Waarom** · **Wie** · **Controle**.

### 3.1 Naam
- **Waar:** App Store Connect → je app → App Store → *Distribution* (versiepagina) → *App Information*; naam per lokalisatie.
- **Docs nu:** `Outstudy` (metadata.md); `Outstudy: Focus vs Friends` als voorbeeld in localization.md (T2).
- **Aanbeveling:** houd de merknaam kort en uniek (`Outstudy`) en zet beschrijvende woorden in de ondertitel. Alleen een toevoeging aan de naam als de ASO-thread aantoont dat dat zoekverkeer oplevert. Maximaal 30 tekens; niet vullen met populaire app-namen, merknamen of prijzen (richtlijn 2.3.7).
- **Waarom:** in ASO-praktijk telt de naam zwaar mee voor zoeken (Apple publiceert geen weging, dus dit is ervaring, geen feit uit Apples docs). "Focus vs Friends" legt de nadruk op de optionele leaderboard-functie, terwijl de hoofdwaarde het blokkeren is.
- **Wie:** 👤 kiest.
- **Controle:** naam in elke taal ≤ 30 tekens; geen woord uit de naam in de trefwoorden herhalen.

### 3.2 Ondertitel
- **Waar:** zelfde pagina, per lokalisatie, maximaal 30 tekens (de limiet staat in `app-store-metadata.md` en `localization.md`; de Apple-pagina die ik las noemt hem niet, richtlijn 2.3.7 noemt wel de regels voor ondertitels).
- **Docs nu:** drie verschillende voorstellen (T2).
- **Aanbeveling:** kies één lijn voor alle 8 talen. Mijn oordeel: een ondertitel die het **voordeel** noemt ("Studeer zonder afleiding") converteert beter dan een die alleen de leaderboard noemt, omdat het leaderboard een optionele functie is. Laat de ASO-thread dit toetsen met zoekwoorddata; ik heb die niet.
- **Waarom:** de ondertitel staat in zoekresultaten naast de naam en telt mee voor ranking. Geen prijzen, geen vergelijkingen met andere apps en geen onbewijsbare claims (2.3.7).
- **Wie:** 👤 kiest; ASO-thread levert.
- **Controle:** ≤ 30 tekens per taal; lees ze in de simulator voor in het zoekresultaat.

### 3.3 Promotietekst
- **Waar:** versiepagina → *Promotional Text*, per lokalisatie, max 170 tekens.
- **Docs nu:** NL 163 tekens, EN 162 tekens.
- **Aanbeveling:** gebruik hem als wisselend veld voor seizoensboodschappen (tentamenperiode, terug-naar-school) in plaats van een vast herhalen van de beschrijving.
- **Waarom:** Apple zegt dat de promotietekst zonder nieuwe versie aan te passen is, dus het is het goedkoopste veld om te variëren. Of hij meetelt voor zoekranking heb ik niet kunnen vaststellen; behandel hem als conversietekst.
- **Wie:** 👤 voert in.
- **Controle:** na opslaan in de App Store-app zien (kan enige tijd duren).

### 3.4 Beschrijving
- **Waar:** versiepagina → *Description*, per lokalisatie, max 4000 tekens, alleen platte tekst.
- **Docs nu:** NL en EN concepten. Noemen géén Plus, Apple Health, widgets of Live Activities (T10). `plus.md` stap 8 wil onderaan een prijsregel: "€ 24,99 per jaar (14 dagen gratis) of € 3,99 per maand".
- **Aanbeveling:**
  1. Voeg een kort blok toe over Outstudy Plus: wat het geeft, dat blokkeren gratis blijft, dat het een automatisch verlengend abonnement is, en links naar voorwaarden en privacy.
  2. **Zet geen vast bedrag in de beschrijving.** De prijs verschilt per land en valuta, de beschrijving geldt overal, en een onjuiste prijs is volgens richtlijn 2.3.1(a) een reden voor verwijdering. Laat de paywall en Apples aankoopscherm het bedrag tonen.
  3. Noem Apple Health (optioneel, alleen lezen, blijft op het toestel) en de medische disclaimer (zie `review-notes.md`, richtlijn 2.5.1/5.1.3).
  4. Noem dat Schermtijd-toestemming nodig is om te blokkeren (compliance M-1).
- **Waarom:** Apple eist dat je vóór het vragen om een abonnement helder beschrijft wat de gebruiker krijgt (3.1.2(c)) en de beschrijving mag niet beloven wat de app niet doet (2.3.1).
- **Wie:** 👤 voert in na akkoord op de tekst; ASO-thread schrijft.
- **Controle:** elke zin tegen de build leggen (compliance M-5).

### 3.5 Categorie en leeftijdsclassificatie
- **Waar:** *App Information* → *Category* en *Age Rating*.
- **Docs nu:** primair *Productiviteit*, secundair *Onderwijs*; leeftijd 4+ met UGC ja en Contests af en toe (metadata.md §1, door mij niet opnieuw gecontroleerd; bron Apple "Age ratings values and definitions").
- **Aanbeveling:** houd Productiviteit + Onderwijs. Productiviteit past bij focus- en timerapps; Onderwijs bij studenten. Ik heb de concurrentie per categorie niet bekeken; laat de ASO-thread dat toetsen. Ga niet naar *Health & Fitness*: de app is geen gezondheidsapp. Beantwoord de vraag over Gezondheids- en welzijnsonderwerpen opnieuw nu er een Apple Health-koppeling en energiewoord zijn (T12), en bekijk daarna welk getal Apple toont.
- **Waarom:** categorie en leeftijd zijn zichtbaar bij het kiezen en bepalen in welke lijsten je staat. Een te lage classificatie kan bij review tot afkeuring leiden.
- **Wie:** 👤 beantwoordt de vragenlijst; Claude kan dit niet.
- **Controle:** de uitkomst (4+ of hoger) noteren in `docs/app-store-metadata.md`; **herhaal** als er chat, feed of openbare ranglijst bijkomt.

### 3.6 Support-URL, privacybeleid-URL, marketing-URL
- **Waar:** *App Information* (privacybeleid) en versiepagina (support, marketing).
- **Docs nu:** zie T4 en T15. De ondersteuningspagina staat in `docs/support.md`.
- **Aanbeveling:** controleer de drie URL's in `AppLinks.swift`; laat de App Store Connect-velden **exact** dezelfde URL gebruiken als de app. Een eigen domein (bijvoorbeeld `outstudy.app`) is op termijn beter dan een GitHub-pagina: je kunt er een echte productpagina, een universal link en deep links onder zetten, en het blijft werken als de repository verhuist. Dat is een keuze voor later, geen blokkade.
- **Waarom:** Apple eist dat de support-URL echte contactinformatie toont (adres, e-mail of telefoon) en dat het privacybeleid in App Store Connect én in de app staat. Een niet-werkende URL is een afwijzing (2.1).
- **Wie:** 👤.
- **Controle:** alle URL's in een privévenster en op een telefoon zonder wifi van thuis; alle talen.

### 3.7 Screenshots (en app-preview)
- **Waar:** versiepagina → *Previews and Screenshots*, per lokalisatie.
- **Docs nu:** compliance M-4 zegt "6,9-inch set, 3 tot 10 stuks"; metadata.md zegt "6,9"/6,5" verplicht". De CI-job maakt ze (T13).
- **Apple nu:** minimaal 1 en maximaal 10 screenshots per apparaatmaat; PNG of JPEG zonder transparantie; Apple schaalt de hoogste vereiste maat naar kleinere schermen als je ontwerp consistent is. De pagina noemt **minstens één** screenshot voor "iPhone met Dynamic Island, medium (1179×2556 of 1206×2622)" als vereist; 1320×2868 en 1290×2796 horen bij de grote Dynamic Island-categorie. Het werkelijke formulier in App Store Connect bepaalt wat je moet aanleveren.
- **Aanbeveling:**
  1. Lever de 6,9-inch set (1320×2868) aan en kijk in het uploadscherm welke maten Apple daarnaast verplicht stelt.
  2. Zorg dat de CI-job een vaste simulator gebruikt zodat de pixelmaat altijd klopt (code-thread; dit raakt `ios-build.yml`).
  3. Maak eerst alleen **NL en EN** goed. Voor de overige 6 talen mag de primaire taal als terugval dienen (compliance M-6); lokaliseer screenshots pas als een taal verkeer oplevert.
  4. Eerste drie screenshots bepalen het meeste; gebruik de 5-secondenregel: één boodschap per scherm (ASO-thread).
  5. Geen prijzen, "gratis" of kortingen in afbeeldingen en geen onbewijsbare claims (2.3.7, en 2.3.14 voor creatieve assets); laat de screenshots de app in gebruik zien (2.3.3). Leaderboard-screenshots met verzonnen namen.
- **Waarom:** screenshots zijn de grootste hefboom op de conversie van productpagina naar download en zijn testbaar met PPO.
- **Wie:** 👤 uploadt (of via de API later).
- **Controle:** upload, daarna in de ingebouwde voorbeeldweergave; check afknippen van langere talen met de pseudo-taalset.

### 3.8 Trefwoorden
- **Waar:** versiepagina → *Keywords*, per lokalisatie, **100 bytes** (let op: bytes, niet tekens; Turks en andere talen met accenten gebruiken meer bytes).
- **Docs nu:** NL 99 tekens, EN 93; plus tabel in `localization.md` voor de 6 andere talen.
- **Apple nu:** elk trefwoord moet langer dan twee tekens zijn; herhaal niet de naam van de app of het bedrijf, en gebruik geen namen van andere apps of bedrijven.
- **Aanbeveling:** niets dubbel invullen wat al in naam of ondertitel staat; meervoud en enkelvoud hoeven niet beide. De ASO-thread moet de woorden toetsen met echte zoekdata; ik heb die niet.
- **Waarom:** het veld is onzichtbaar voor gebruikers en bedoeld voor zoeken; elke verspilde byte is een gemiste zoekterm.
- **Wie:** 👤 voert in.
- **Controle:** bytes tellen met een teller die UTF-8 gebruikt, vooral voor `tr`, `de`, `fr`.

### 3.9 Wat is nieuw
- **Waar:** versiepagina → *What's New*, niet beschikbaar voor v1.0, verplicht voor elke volgende versie, max 4000 tekens.
- **Docs nu:** een korte NL/EN-tekst over vrienden.
- **Aanbeveling:** schrijf per versie één voordeel voor de gebruiker, geen changelog. Voor v1.0 niet nodig.
- **Wie:** 👤.

### 3.10 Header-afbeelding en creatieve assets (nieuw, optioneel)
- **Apple (WWDC26, sessie 205):** een nieuwe plek op de productpagina voor afbeelding of video boven het icoon en de screenshots (iOS 27/iPadOS 27), een **Asset Library** waar goedgekeurde assets zonder nieuwe versie kunnen worden ingewisseld, en dezelfde assets voor zoekresultaten en advertenties.
- **Aanbeveling:** **niet** nu doen. Het geeft pas iets op iOS 27 en je hebt nog geen basis. Zet het op de lijst voor ná de lancering; richtlijn 2.3.14 sluit prijzen en kortingen uit creatieve assets uit.

## 4. Experimenten op de productpagina

### 4.1 Product Page Optimization (PPO)
- **Waar:** App Store Connect → je app → *Product Page Optimization* (zijbalk). Rol: Account Holder, Admin, App Manager of Marketing.
- **Apple nu:** de app moet *Ready for Distribution* en live zijn; tot drie varianten per test, één test tegelijk, maximaal 90 dagen; je kiest het verkeersaandeel en welke lokalisaties meedoen; resultaten verschijnen pas na ten minste vijf eerste downloads aan de test en tonen *beter/slechter* alleen bij ≥ 90% zekerheid; de statistiek is Bayesiaans en bijgewerkt per dag. Alternatieve iconen moeten **al in de binary van de live versie** zitten.
- **Docs nu:** plus.md noemt tests voor paywall en prijs, maar geen PPO. Er is dus nog geen testplan voor de productpagina.
- **Aanbeveling:**
  1. Eerste test pas na de lancering en na een paar weken verkeer; zonder verkeer duurt een test 90 dagen en blijft hij "inconclusief".
  2. Test **één ding per keer**: de volgorde en boodschap van de eerste drie screenshots. Daarna het icoon (vereist dat het alternatieve icoon in een eerdere live versie zit; dit is werk voor de code-thread).
  3. Test alleen in de taal met het meeste verkeer (waarschijnlijk NL). Meer lokalisaties verdelen het verkeer en verlengen de test.
  4. Stop een test niet na een paar dagen; Apple raadt dat af.
  5. Schrijf vooraf op wat je verwacht en wanneer je stopt.
- **Waarom:** het is de enige gratis, door Apple gemeten manier om conversie van productpagina naar download te verbeteren zonder meet-SDK.
- **Wie:** 👤 maakt de test aan en past de winnaar toe (kan niet ongedaan worden gemaakt).
- **Controle:** de kaart *Test Performance* na 7 dagen; noteer de resultaten in een nieuw document.

### 4.2 Custom product pages (CPP)
- **Waar:** *Custom Product Pages* in de zijbalk.
- **Apple nu:** tot **70** pagina's per app (de oudere Tech Talks noemen 35; de actuele helppagina zegt 70). Elke pagina heeft eigen screenshots, previews, promotietekst en optioneel zoektermen; elke pagina krijgt een eigen URL en eigen analytics; ze gelden niet als wijziging van de standaardpagina en hebben geen einddatum. Zoektermen toewijzen kan zonder nieuwe versie, maar de pagina is pas zoekbaar als hij is goedgekeurd en zichtbaar staat. Voor advertenties op het Today-tabblad zijn minstens vier staande assets nodig.
- **Aanbeveling:** maak er **drie** aan, niet meer, en alleen wanneer je er verkeer naartoe stuurt:
  1. **Tentamenperiode** (studenten die binnenkort een toets hebben; past bij Plus-functie "Tentamenmodus").
  2. **Vrienden/ranglijst** (voor uitnodigingslinks en groepsverkeer).
  3. **Zonder afleiding** (de standaardboodschap voor sociale media).
  Gebruik per kanaal een eigen link zodat je verschillen in conversie ziet.
- **Waarom:** CPP's meten de waarde van een boodschap per bron en passen bij de marketingplannen van de andere threads.
- **Wie:** 👤 maakt aan en dient in.
- **Controle:** de analytics per pagina (§6); wacht op minstens vijf eerste downloads.

## 5. Abonnementen en in-app aankopen

### 5.1 Overeenkomsten, belasting, programma's
- **Waar:** App Store Connect → *Business* (Agreements, Tax, and Banking); *Business → Compliance → Digital Services Act*.
- **Docs nu:** `plus.md` stap 1 zegt: Overeenkomst Betaalde apps ondertekenen en bank- en belastinggegevens invullen. De docs noemen DSA en Small Business Program niet.
- **Aanbeveling:**
  1. 👤 Onderteken de **Paid Apps**-overeenkomst en vul bank en belasting in. Zonder actieve overeenkomst laden producten niet.
  2. 👤 **DSA-trader-status** invullen. Apple: voor elke app in de EU moet een traderstatus worden opgegeven, anders kan de app uit de EU-App Store verdwijnen; jij moet zelf beoordelen of je trader bent (een app met in-app aankopen is volgens Apple een factor). Een trader's contactgegevens worden op de productpagina getoond. Reken op wachttijd bij verificatie. Dit geeft een privacyaspect: gebruik **zakelijke** gegevens als die er zijn, niet je privéadres.
  3. 👤 **App Store Small Business Program**: aanmelden. Apple: ≤ 1 miljoen USD aan proceeds in het voorgaande kalenderjaar en dit jaar; 15% commissie in plaats van 30%; goedkeuring binnen 15 dagen na het einde van de maand. Voor abonnementen is dat 85% vanaf dag één in plaats van 70% in het eerste jaar.
- **Wie:** 👤, alleen jij kunt dit doen.
- **Controle:** status *Active* in *Agreements*; in *Compliance* de status per app.

### 5.2 Abonnementsgroep
- **Waar:** je app → *Monetization → Subscriptions*.
- **Docs nu:** één groep `Outstudy Plus`, weergavenaam per taal "Outstudy Plus" (plus.md stap 2); lokaal ook in `Outstudy.storekit`.
- **Aanbeveling:** laat het bij **één groep** met de drie producten. Apple: één groep is de beste werkwijze voor de meeste apps, en gebruikers kunnen één abonnement per groep hebben; meerdere groepen betekenen dat iemand dubbel kan betalen.
- **Wie:** 👤.
- **Controle:** de groepsnaam in `PlusConfig.subscriptionGroupName` is exact `Outstudy Plus`.

### 5.3 Producten, niveaus en looptijd
- **Docs nu:** `nl.focusapp.focus.plus.yearly` (P1Y, € 24,99), `…monthly` (P1M, € 3,99), `…yearly.b` (€ 34,99, later), alle op niveau 1.
- **Apple nu:** niveaus bepalen up-, down- en crossgrade; abonnementen met dezelfde inhoud maar andere looptijd mogen hetzelfde niveau hebben. Looptijden: 1 week, 1, 2, 3, 6 maanden of 1 jaar. Het eerste abonnement en de groep moeten met een nieuwe appversie worden ingediend; latere kunnen zonder.
- **Aanbeveling:** twee producten voor v1.0 (jaar en maand), niveau 1 voor beide. Maak `…yearly.b` **niet** aan voor v1.0 (zie §5.11). Controleer dat de product-ID's letterlijk overeenkomen met `PlusConfig.swift`; een verschil geeft stil "geen aanbod" in de app.
- **Waarom:** het jaarproduct is de kern van de waarde (zie ook de paywall-thread voor de verhouding en voorselectie).
- **Wie:** 👤.
- **Controle:** in Xcode met de StoreKit-configuratie lokaal en daarna in TestFlight met een sandbox-account; check dat `Product.products(for:)` beide producten teruggeeft.

### 5.4 Prijzen en landen
- **Apple nu:** je kiest een startprijs; App Store Connect geeft daarna "vergelijkbare prijzen voor alle 175 landen en regio's, rekening houdend met belasting en wisselkoers", die je per land kunt overschrijven. Per valuta zijn er tot 800 prijspunten.
- **Docs nu:** "Laat Apple de andere landen automatisch omrekenen, of kies zelf ronde prijzen per land" (plus.md stap 3).
- **Aanbeveling:** laat Apple omrekenen, maar **kijk** vóór indienen naar de lijst voor de landen waarin je lokaliseerde: VK, VS, Duitsland, Frankrijk, Spanje, Italië, Brazilië en Turkije. Controleer of een jaarprijs daar redelijk is voor een student en of het prijsverschil tussen jaar en maand er hetzelfde ongeveer 48% voordeel geeft als in Nederland. Ik heb de uitkomsten niet gezien en geef daarom geen getallen.
- **Waarom:** de paywall toont "48% voordeliger" voor NL; een afwijkende verhouding in een ander land maakt die claim onjuist, en in sommige landen kan de automatische prijs te hoog of te laag uitpakken.
- **Wie:** 👤 beoordeelt.
- **Controle:** *All Prices and Currencies* per product; test de tekstberekening in `PaywallText` met een andere storefront.

### 5.5 Beschikbaarheid per land
- **Waar:** *Pricing and Availability* van de app.
- **Docs nu:** niet beschreven. In compliance staat een verwijzing naar Apples nieuws over leeftijdsvereisten in Brazilië, Australië, Singapore, Utah en Louisiana met de opmerking "niet van toepassing op NL".
- **Aanbeveling:** de app is in het Braziliaans-Portugees gelokaliseerd, dus lees die Apple-mededeling (bron in `app-store-compliance.md`, "Bronnen") vóór je Brazilië aanzet; ik heb die niet opnieuw gelezen. Begin desnoods met EU, VK, VS en Turkije en voeg landen toe.
- **Wie:** 👤.
- **Controle:** per land in *Availability*.

### 5.6 Introductie-aanbod (gratis proef)
- **Docs nu:** jaarproduct: gratis, 2 weken, nieuwe abonnees, alle landen (plus.md stap 3). In `Outstudy.storekit`: `paymentMode: free`, `P2W`. Maandproduct: geen aanbod.
- **Apple nu:** gratis proef kan 3 dagen, 1 of 2 weken, 1, 2, 3, 6 maanden of 1 jaar duren. Iedere klant kan **één** introductie-aanbod per groep gebruiken. Per product één huidig en één toekomstig aanbod per land. Een aanbod kan **niet** worden aangepast; verwijder en maak opnieuw. Overlappende data: de laatste actie wint.
- **Aanbeveling:** houd 14 dagen op het jaarproduct. Een proef testen (7 dagen tegen 14, test 4 in `plus.md`) kan **niet** gelijktijdig op één product: er is één actief aanbod per land. Doe dat dus als vóór/ná-vergelijking in een rustige periode, en noteer de datum. De app leest de proefduur zelf uit, dus er hoeft geen code te veranderen.
- **Waarom:** een proef is voor studenten de belangrijkste drempelverlager, en de paywall belooft een herinnering twee dagen voor het einde.
- **Wie:** 👤 maakt het aanbod aan met begindatum in het verleden of vandaag.
- **Controle:** in TestFlight/sandbox start je een proef en zie je de datum van de eerste afschrijving in de paywall en de herinneringsmelding.

### 5.7 Promotionele aanbiedingen, offer codes en win-back
- **Apple nu:**
  - *Offer codes:* uniek (batches van 500 tot 25.000, max zes maanden geldig) of aangepast (bijvoorbeeld "TENTAMEN", tot 64 tekens, optionele limiet), 1 miljoen codes per kwartaal per app, in te wisselen via een URL of in de app (iOS 14+), voor nieuwe, bestaande of verlopen abonnees; je kiest of het introductie-aanbod ook mag. Aanbiedingen zijn niet aanpasbaar.
  - *Promotionele aanbiedingen:* tot 10 per abonnement; vragen een abonnementssleutel (en een ondertekening die normaal op een server gebeurt, wat ik hier niet apart heb nagelezen); ze staan niet op de productpagina.
  - *Win-back:* alleen voor verlopen abonnees; het abonnement moet eerst door App Review zijn goedgekeurd; eligibility op basis van betaalde duur en tijd sinds opzegging; max 5 per land per product tegelijk.
- **Code nu:** `PaywallView` ondersteunt het inwisselen van codes (`offerCodeRedemption`); er is geen server voor handtekeningen.
- **Aanbeveling:**
  1. **Offer codes: ja, nu**, voor partnerships (studievereniging, docent, ambassadeurs, TikTok-acties). Het vraagt geen server en je kunt per kanaal een eigen code maken en meten. Maak er één of twee aan zodra v1.0 is goedgekeurd.
  2. **Promotionele aanbiedingen: nu niet**, want ze vragen een server voor de handtekening.
  3. **Win-back: pas na enkele maanden**, wanneer er verlopen abonnees zijn. Apple's win-back-eligibiliteitsrapport telt churned abonnementen en toont rijen pas bij ≥ 5.
- **Waarom:** offer codes zijn de goedkoopste, privacyvriendelijke manier om marketing te koppelen aan abonnementen, zonder dat je gebruikers volgt.
- **Wie:** 👤.
- **Controle:** testen met een Xcode-transactiebeheer of TestFlight.

### 5.8 Billing Grace Period
- **Waar:** je app → *Subscriptions → Billing Grace Period*.
- **Docs nu:** "aanzetten, 16 dagen" (plus.md stap 6).
- **Apple nu:** je kiest **3, 16 of 28 dagen**, per app. Voor weekabonnementen is de duur maximaal 6 dagen. Je kiest ook welke verlengingen meetellen (alle of alleen betaald-naar-betaald) en de omgeving (alleen sandbox, of ook productie). Wijzigingen kunnen tot 24 uur duren en gelden voor volgende verlengingen. De app moet zelf controleren of een abonnement in grace period zit en toegang blijven geven.
- **Aanbeveling:** **16 dagen**, voor **alle verlengingen** (zodat ook de overgang van de gratis proef naar betaald gedekt is), eerst alleen sandbox testen, daarna ook productie. 28 dagen is ook geldig; ik zie geen bewijs dat langer beter is, en een lange grace maakt dat gebruikers lang gratis blijven.
- **Waarom:** het voorkomt dat een mislukte betaling (bijvoorbeeld een lege rekening of een verlopen kaart) meteen een opzegging wordt.
- **Wie:** 👤 aanzetten; code-thread voor de controle van T6.
- **Controle:** in sandbox een mislukte verlenging simuleren en kijken of Plus aan blijft. Zonder die test is dit **niet** geverifieerd.

### 5.9 Family Sharing
- **Docs nu:** uit laten (plus.md stap 5); `familyShareable: false` in de StoreKit-configuratie.
- **Apple nu:** als je het in App Store Connect aanzet, kan het niet meer uit.
- **Aanbeveling:** **uit laten** voor v1.0. Het levert gezinnen een gratis abonnement op ten koste van omzet van de studenten zelf, en je kunt het later nog aanzetten; terug kan niet.
- **Wie:** 👤.
- **Controle:** de sectie *Family Sharing* van elk product toont *Off*.

### 5.10 Aankopen promoten op de productpagina
- **Waar:** product → *App Store Promotion*; of de API.
- **Apple nu:** tot **20** gepromote items tegelijk; een afbeelding van **1024×1024** is verplicht; de app moet de **PurchaseIntent**-API ondersteunen (`PurchaseIntent.intents`, iOS 16.4+); als je de promotie aan alle gebruikers toont zonder PurchaseIntent, is de aankoop niet zichtbaar; je kunt de zichtbaarheid per toestel regelen met `Product.PromotionInfo`; wijzigingen kunnen tot 24 uur duren; de aankoop moet door App Review zijn goedgekeurd.
- **Code nu:** er is geen afhandeling (T7). `project.yml` heeft deployment target iOS 16.0, dus de code moet een controle op 16.4 gebruiken.
- **Aanbeveling:** promoot **alleen het jaarabonnement**, nadat de app de intent afhandelt (een intent opent de paywall met de proefregel, dus niet direct de aankoop). Toon het alleen aan gebruikers die Plus nog niet hebben. De afbeelding laat het voordeel zien, **geen prijs of "gratis"** (naar analogie van 2.3.14, die ik voor IAP-afbeeldingen niet apart heb gecontroleerd).
- **Waarom:** het zet Plus op de productpagina, zonder dat iemand de app opent. Het werkt alleen als de code de aankoop correct afhandelt, anders is het verloren verkeer.
- **Wie:** 👤 zet het aan nadat de code is uitgebracht.
- **Controle:** Xcode 15.2+ kan intents rechtstreeks naar de app sturen om het te testen; daarna op een echt toestel met TestFlight. Een ontwikkelaarsmelding in het Apple-forum zegt dat intents bij terugkeren uit de achtergrond mogelijk niet aankomen; ik heb dat niet bevestigd, dus test beide gevallen.

### 5.11 Prijstest met een tweede jaarproduct (variant B)
- **Docs nu:** variant B (€ 34,99) staat op gewicht 0; het product bestaat nog niet; de weergavenaam is gelijk aan product A.
- **Apple nu:** in de documentatie die ik las staat **geen** door Apple aangeboden prijsexperiment voor abonnementen. Een ontwikkelaar meldt in het Apple-forum een afwijzing onder richtlijn 2.3.2 voor twee producten met dezelfde beschrijving en een andere prijs; ik heb geen bevestigd antwoord gevonden.
- **Aanbeveling:** **niet** testen in v1.0. Lanceer met één prijs. Kom je later op een prijstest, doe die dan met gescheiden producten die zichtbaar verschillen, leg de test uit in de review-notities, en zorg dat je de variant kunt koppelen aan conversie zonder tracking (zie §6; nu bestaat die koppeling niet, `plus.md` zegt dat zelf). Een voor/ná-vergelijking per onderwijsperiode is met weinig gebruikers betrouwbaarder.
- **Waarom:** met enkele honderden gebruikers gaat een prijstest nooit significant worden, en het risico op afwijzing is echt.
- **Wie:** 👤 beslist; paywall-thread.

### 5.12 Weergavenamen, beschrijvingen en review-informatie per product
- **Docs nu:** 8 talen met korte namen en beschrijvingen (plus.md stap 4); reviewscreenshot van de paywall en een notitie (stap 7).
- **Aanbeveling:** zet ze in zoals daar staat. Zorg dat de review-screenshot de paywall toont met prijs en voorwaarden zoals de gebruiker ze ziet, en dat de notitie zegt dat blokkeren gratis is (4.10: je mag Schermtijd-API's niet te gelde maken). Voeg in de app **en** de metadata de abonnementsinformatie toe (3.1.2(c)), en maak het abonnementsartikel in `voorwaarden.md` (T9).
- **Wie:** 👤.
- **Controle:** elk product staat op *Ready to Submit* en is aan de versie gekoppeld ("In-App Purchases and Subscriptions" bij de versie).

### 5.13 Prijswijzigingen
- **Apple nu:** een verlaging geldt voor alle bestaande abonnees, zonder optie het oude hogere bedrag te bewaren. Bij een verhoging kies je of bestaande abonnees hun prijs houden (optie A) of de nieuwe prijs krijgen (optie B); toestemming van de abonnee is nodig bij >50% en ruim 5 USD per periode (50 USD per jaar), in sommige regio's, of bij een eerdere verhoging in de afgelopen 12 maanden. Een verhoging kan niet worden teruggedraaid. Je kunt één toekomstige prijswijziging per land en betaalplan plannen.
- **Aanbeveling:** verlaag de prijs niet "om te testen"; je kunt het niet voor bestaande abonnees terugdraaien. Gebruik bij een verhoging optie A (bewaar de prijs) voor het eerste jaar.
- **Wie:** 👤.

### 5.14 Maandabonnement met 12 maanden verplichting (alleen ter info)
Apple introduceerde dit in 2026 (WWDC26, sessie 210): maandelijks betalen voor een jaarabonnement, niet in de VS en Singapore, vanaf iOS 26.4. De app ondersteunt iOS 16 en later. **Niet doen voor v1.0**; het verandert de prijslogica en de paywall en vergt aparte UX.

## 6. Meting zonder tracking

Alles hieronder is bij Apple, vraagt geen SDK en past bij "geen tracking".

- **App Analytics (App Store Connect → Analytics).** Toont onder andere impressies, productpaginaweergaven, conversie, downloads, bronnen en retentie (de PPO-pagina noemt unieke impressies en conversie, de campagnepagina noemt bronnen). De pagina met de metriekdefinities kon ik niet laden. Volgens mijn eigen kennis, niet bevestigd door een pagina die ik las, tellen gebruikers die gegevensdeling met ontwikkelaars uit hebben niet mee; lees de definities in App Store Connect na en neem de cijfers niet als volledige telling.
- **Bronnen.** Het bronnenscherm splitst productpaginaweergaven in App Store-zoeken, bladeren, verwijzende app en verwijzende website.
- **Campagnelinks.** Maak per kanaal een link in *Analytics → Campaigns*; de link bevat campagne-, media- en providertoken. Een eerste download binnen 24 uur na gebruik van de link telt als toegerekend; alleen de laatste link krijgt credit; data verschijnt pas bij **ten minste vijf** unieke eerste downloaders. Gebruik ze voor TikTok, Instagram, scholen en e-mail.
- **Custom product pages** hebben elk een eigen analytics (§4.2).
- **Abonnement-analytics.** Conversie, proef-naar-betaald, verlengingen, vrijwillige en onvrijwillige churn, terugbetalingen, billing retry, grace period en maandelijkse terugkerende omzet staan in App Store Connect Analytics, zonder dat de app iets verstuurt. Sommige metrieken (proef, grace period, aanbiedingen) verschijnen pas nadat je die functie gebruikt. Churn blijft twee jaar zichtbaar.
- **Sales and Trends en Ratings.** Gebruik ze wekelijks.
- **Wat je hiermee niet kunt:** het koppelen van een individuele gebruiker aan een paywallweergave of de koppeling van een prijsvariant aan gedrag in de app. Dat kan alleen met eigen, anonieme meting. Dat ontwerp hoort bij de analytics-thread; als er een eigen meetlaag komt, moeten privacylabels en manifest mee (§7).
- **Aanbeveling:** zet deze meetlaag klaar vóór de lancering, geef elke bron een eigen campagnelink en noteer wekelijks vijf cijfers: impressies, productpaginaweergaven, eerste downloads, proefstarts, betaalde abonnees (niet verzinnen: lees ze uit App Store Connect).
- **Wie:** 👤 (inloggen en links maken).
- **Controle:** de eerste link testen met een privé-device en kijken of er na een dag een bron zichtbaar is.

## 7. Privacylabels, manifest en wat de app echt doet

Apple: gegevens die alleen **op het toestel** worden verwerkt en niet worden verstuurd, tellen niet als *collected*; "collect" betekent gegevens verzenden zodat jij of een partner ze langer dan voor het direct afhandelen van het verzoek kunt benaderen.

| Onderdeel in de app | Verlaat het toestel? | Label (aanbevolen) | Bron in de repository |
|---|---|---|---|
| Studieblokken, taken, blokkeerlijsten, vaste tijden, inzichten, tentamens, doelen | Nee | geen | `app-store-privacy.md`, compliance C-1 |
| Schermtijd (Family Controls, DeviceActivity, ManagedSettings) | Nee; extensies doen geen netwerk | geen | review-notes.md |
| Apple Health (alleen lezen: slaap, stappen; energiewoord) | Nee; niet opgeslagen, niet gedeeld | geen (maar zie hieronder) | review-notes.md, `project.yml` (HealthKit-entitlements) |
| Account met gebruikersnaam en wachtwoord of Apple/Google | Ja, naar Supabase | **User ID** (account-ID en gebruikersnaam) | `app-privacy-labels.md` §1, `social-login.md` |
| Vriendenlijst, verzoeken, blokkades | Ja | **Contacts** (Apple noemt de "social graph") | `app-privacy-labels.md` |
| Gedeelde focusminuten, XP, streak (opt-in) | Ja | **Product Interaction** | `app-privacy-labels.md` |
| Melding over een gebruiker (reden en toelichting tot 500 tekens) | Ja | **Other User Content** | `app-privacy-labels.md`, `moderatie.md` |
| E-mailadres | Niet gevraagd (Apple/Google: geen scopes) | **niet** aanvinken | `social-login.md` |
| Aankopen (StoreKit) | Bij Apple, niet bij Outstudy | geen | `plus.md` stap 10 |
| Serverlogs met IP-adres, max 14 dagen | Ja | Controleer: zie hieronder | compliance G-2 |

Alle verzamelde typen: doel *App Functionality*, **gekoppeld aan de gebruiker**: ja, **gebruikt voor tracking**: nee.

- **Waar:** App Store Connect → je app → *App Privacy*.
- **Docs nu:** `app-store-privacy.md` deel 1 zegt *Data Not Collected*; deel 2 en `privacy/app-privacy-labels.md` zeggen *Yes* met de vier typen hierboven. De laatste noemt dat in App Store Connect **volgens projectnotities** (niet door mij gezien) vier typen staan, waaronder *Email Address*, en dat *Other User Content* ontbreekt, en dat je het label pas moet publiceren bij het indienen van de versie met account.
- **Aanbeveling:**
  1. Maak het label **gelijk aan de tabel hierboven** en publiceer het samen met de eerste versie die de Release-build met Vrienden bevat. Omdat `project.yml` nu in Release de Supabase-URL heeft, is dat de eerste indiening (T5).
  2. Voer het manifest voor de app-target door (`docs/compliance/PrivacyInfo-met-account.xcprivacy`, zie de stappen in `app-privacy-labels.md` §3) zodat het exact dezelfde typen toont, en laat de extensies leeg.
  3. Controleer het resultaat met *Product → Archive → Generate Privacy Report* en vergelijk het met de tabel.
  4. **Apple Health:** op het toestel verwerkt, dus niet op het label. Houd het wel zo en voeg **nooit** upload of delen toe zonder het label te herzien (richtlijn 5.1.3: geen gebruik voor reclame, marketing of datamining).
  5. **Serverlogs met IP:** de repository zegt dat IP-adressen niet voor locatie worden gebruikt (`app-privacy-labels.md`). Bekijk Apples definitie van *Other Data Types* en of tijdelijke IP-logs bij misbruikdetectie onder een label vallen; ik heb dat niet beoordeeld. 👤 laat het nalezen.
  6. **Inloggen met Google:** de app opent Google's OAuth in `ASWebAuthenticationSession`. Apple telt gegevens die jij of **partners** verzamelen; vraag je jurist of dit een extra label vraagt. Ik heb geen aanwijzing dat dat zo is, maar ik kan het ook niet uitsluiten.
- **Waarom:** onjuiste labels zijn een reden voor afwijzing en voor verwijdering uit de App Store; het manifest en het label moeten consistent zijn.
- **Wie:** 👤 publiceert; code-thread past het manifest en `project.yml` aan (Claude raakt dit bestand in deze PR niet aan).
- **Controle:** de App Store-productpagina toont na publicatie hetzelfde als de tabel; het archief-rapport komt overeen.

## 8. App Review-informatie

- **Waar:** versiepagina → *App Review Information*.
- **Docs nu:** `docs/review-notes.md` bevat de Engelse notitie, demo-account `review_demo` (wachtwoord nooit in de repository), en een controlelijst; Schermtijd-toestemming en Health zijn beschreven.
- **Aanbeveling:**
  1. Vul **Sign-In Information** (`review_demo` en wachtwoord) in; controleer dat het account werkt in de TestFlight-build, en dat het Supabase-project niet is gepauzeerd (Free-projecten pauzeren na 7 dagen zonder verkeer).
  2. Voeg toe: "Account creation is optional; sign-in is also available with Apple and Google" (T11).
  3. Voeg toe: een alinea over **Outstudy Plus**: wat het ontgrendelt, dat blokkeren altijd gratis blijft (4.10), waar de paywall zit (Inzicht, tentamen/doel toevoegen, Profiel) en hoe je een sandbox-aankoop test.
  4. Controleer de menupaden in de notitie met de huidige UI (T11).
  5. Zet een **echt contactadres en telefoonnummer** in; geen studentenadres dat verloopt.
  6. Dien in met **handmatige release** zodat je de lancering zelf timet (zie §9).
  7. Familiecontrols-entitlement: het Distribution-entitlement moet voor alle vier bundle-ID's goedgekeurd zijn (`nl.focusapp.focus` en `.ActivityMonitor`, `.ShieldConfiguration`, `.ShieldAction`; zie `app-store-privacy.md`). Controleer dat in het Developer-portaal; zonder dat is een TestFlight- of App Store-build niet te maken. De widget-extensie `nl.focusapp.focus.OutstudyWidget` heeft het niet nodig.
- **Waarom:** 2.1 en 2.3.1(a): functies die de reviewer niet kan vinden, leiden tot afkeuring.
- **Wie:** 👤.
- **Controle:** loop de notitie zelf door op een schoon toestel.

## 9. Lancering, versie en vrijgave

- **Release:** kies handmatige release na goedkeuring. Fasegewijze vrijgave is voor appupdates; voor v1.0 niet relevant.
- **Goedkeuringsvolgorde:** het eerste abonnement gaat mee met de eerste versie (Apple); latere producten kunnen apart. WWDC26 voegt een gecombineerde indiening van IAP, aangepaste productpagina's en PPO toe (sessie 210); controleer in de interface wat jouw account al heeft.
- **TestFlight:** test koop, herstellen, opzeggen en het aflopen van de proef in de sandbox; het Apple-sandboxproduct kan tot een uur duren voordat metadata verschijnt.
- **Beoordelingen:** er is **geen** `requestReview`-aanroep in de code. Een beoordelingsverzoek op een goed moment (na een afgerond blok en een reeks van een paar dagen) is een van de weinige gratis hefbomen op conversie. Code-thread.

## 10. Volgorde: wat wanneer

**Vóór indienen (in deze volgorde):**
1. Agreements, bank, belasting, DSA, Small Business Program (§5.1)
2. URL's, contactadres, copyright en metadata vastleggen (§2, §3)
3. Privacylabel, manifest en Release-build gelijktrekken (§7)
4. Abonnementsgroep en producten, grace period, Family Sharing uit (§5)
5. Review-notities en demo-account (§8)
6. Meting klaarzetten (§6)

**Binnen 30 dagen na de lancering:** offer codes voor partners (§5.7), eerste campagnelinks, eerste PPO op de screenshots (§4.1), eerste CPP (§4.2).
**Daarna:** promoten van het jaarabonnement (§5.10), win-back (§5.7), prijsbeslissingen met echte gegevens (§5.11).

## 11. Niet geverifieerd, en bronnen

**Niet door mij gecontroleerd:**
- Alles wat er nu live in App Store Connect staat: aanmaakstatus, prijzen, de ingevulde privacylabels (alleen overgenomen uit `docs/privacy/app-privacy-labels.md`), URL's, TestFlight-builds.
- De werking van `Transaction.currentEntitlements` tijdens een grace period (T6).
- Of de GitHub Pages-URL's werken (T4).
- De leeftijdsclassificatie-uitkomst (T12) en de IAP-afbeeldingsregels voor prijsvermelding (§5.10).
- De juridische kant van privacyverklaring en voorwaarden. Dit is geen juridisch advies.

**Apple-bronnen, geraadpleegd op 12 december 2026** (de pagina's veranderen; controleer bij uitvoering):
- [Offer auto-renewable subscriptions](https://developer.apple.com/help/app-store-connect/manage-subscriptions/offer-auto-renewable-subscriptions/) (groepen, niveaus, looptijden, eerste indiening)
- [Set up introductory offers](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-introductory-offers-for-auto-renewable-subscriptions/)
- [Set up offer codes](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-subscription-offer-codes/)
- [Set up win-back offers](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-win-back-offers/)
- [Set up promotional offers](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-promotional-offers-for-auto-renewable-subscriptions/) (alleen de samenvatting via de prijzenpagina gezien)
- [Manage pricing for auto-renewable subscriptions](https://developer.apple.com/help/app-store-connect/manage-subscriptions/manage-pricing-for-auto-renewable-subscriptions/)
- [In-app purchase and subscriptions pricing and availability](https://developer.apple.com/help/app-store-connect/reference/in-app-purchase-and-subscriptions-pricing-and-availability/)
- [Enable billing grace period](https://developer.apple.com/help/app-store-connect/manage-subscriptions/enable-billing-grace-period-for-auto-renewable-subscriptions/)
- [Turn on Family Sharing for in-app purchases](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/turn-on-family-sharing-for-in-app-purchases/) (de zoekresultaten bevestigen dat het niet meer uit kan)
- [Promote In-App Purchases](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/promote-in-app-purchases/) en [PurchaseIntent.intents](https://developer.apple.com/documentation/storekit/purchaseintent/intents)
- [Create a PPO test](https://developer.apple.com/help/app-store-connect/create-product-page-optimization-tests/create-a-test/) en [PPO-analytics](https://developer.apple.com/help/app-store-connect-analytics/acquisition/product-page-optimization/)
- [Product Page Optimization](https://developer.apple.com/app-store/product-page-optimization/) (iconen in binary) en [Custom Product Pages](https://developer.apple.com/app-store/custom-product-pages/)
- [Subscription analytics](https://developer.apple.com/help/app-store-connect-analytics/monetization/subscriptions/) en [Campaign links](https://developer.apple.com/help/app-store-connect-analytics/acquisition/campaign-links/)
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information) (limieten voor promotietekst, beschrijving, trefwoorden, What's New, support-URL)
- [App privacy details](https://developer.apple.com/app-store/app-privacy-details/)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (1.2, 2.3.1, 2.3.3, 2.3.7, 2.3.14, 3.1.2, 4.10, 5.1.1, 5.1.3)
- [DSA trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/) en [App Store Small Business Program](https://developer.apple.com/app-store/small-business-program/)
- WWDC26: [Enhance your presence on the App Store](https://developer.apple.com/videos/play/wwdc2026/205/) en [What's new in Apple In-App Purchase](https://developer.apple.com/videos/play/wwdc2026/210/)

*Bij het schrijven kon ik de pagina "Reducing involuntary subscriber churn", de pagina met metriekdefinities en `PurchaseIntent` zelf niet laden; wat ik daarover zeg komt uit zoekresultaten of uit de pagina "Enable billing grace period".*

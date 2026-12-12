# ASO-strategie en App Store-metadata

*12 december 2026 · voorstel, niets hiervan is ingevuld of ingediend in App Store Connect. 👤 = Alessio doet dit zelf.*
Dit document vervangt de metadata-voorstellen in [app-store-metadata.md](app-store-metadata.md) §2 en
[localization.md](localization.md) (tabel "App Store-teksten"), die verouderd zijn (zie §2). Teksten per taal staan in §7 en
worden gecontroleerd door `python3 scripts/aso_check.py`.

## 1. Samenvatting en beslissingen

1. **Positionering:** *de studie-app die afleiding echt blokkeert, en daar niet voor laat betalen.* Drie bewijsbare
   verschillen met de alternatieven (§4): echte blokkade via Apples Schermtijd, gebouwd rond een studieblok (één taak, parkeerlijst,
   tentamenweek) en blokkeren is gratis zonder advertenties.
2. **Naam met zoekwoorden** in plaats van alleen `Outstudy`: de naam heeft het meeste gewicht in de App Store-zoekopdracht
   en vervangt de eerdere gedachte `Outstudy: Focus vs Friends`. Vrienden zijn optioneel (16+) en niet waarom iemand zoekt.
   Per taal een eigen naam (§7), allemaal ≤ 30 tekens.
3. **Ondertitel** noemt de twee dingen die mensen zoeken en die niet in de naam staan: apps blokkeren en Pomodoro.
   De oude ondertitel "Studeer meer dan je vrienden" (localization.md) is een belofte aan een concurrentiegevoel dat we niet
   willen verkopen, en bevat geen zoekwoord.
4. **Acht talen + één extra**: nl, en, de, fr, es, it, pt-BR, tr, plus **en-GB** als extra App Store-lokalisatie (§6.4). Alle
   acht talen zijn volledig vertaald in de app (1122 van 1122 teksten per taal, §2).
5. **Eerste drie screenshots** verkopen één ding: *één taak, afleidende apps op slot, beloning* (§8). Tentamens en vrienden staan
   daarna. Plus komt nooit als hoofdboodschap vooraan.
6. **Experimenten pas na lancering en genoeg verkeer** (§10): eerst screenshots (PPO), dan Custom Product Pages per
   zoekintentie. Een icoontest kan pas als er alternatieve iconen in de app zitten; die zijn er nu niet.
7. **Geen cijfers verzonnen.** We hebben geen zoekvolumes, impressies of conversiecijfers van Outstudy. Alle "hoeveel" in dit
   document is een meetplan, geen schatting (§6.3, §10).

## 2. Wat de repository nu zegt (en waar het niet klopt)

Gecontroleerd op `main`, commit `4549c6c`.

| # | Bevinding | Bewijs | Gevolg voor de metadata |
|---|---|---|---|
| 1 | De app heeft **8 talen**, volledig vertaald: 1122 van 1122 vertaalbare teksten in elke taal en 2 van 2 `InfoPlist`-teksten. | `Sources/Shared/Localizable.xcstrings`, `Sources/FocusApp/InfoPlist.xcstrings`, `project.yml` (`CFBundleLocalizations: [nl, en, de, fr, es, it, pt-BR, tr]`) | Store-metadata voor alle 8. |
| 2 | `app-store-metadata.md` zegt "De app zelf is alleen Nederlands" en laat de Engelse beschrijving dat vermelden. Dat is **achterhaald**. | `docs/app-store-metadata.md` §2 | Die zin niet overnemen. |
| 3 | Dezelfde doc belooft **"laat je plant groeien"** en **"thema's"**. De plant is geschrapt, munten ook; er zijn geen ontgrendelbare thema's. | `Views/Components.swift:296` ("Vervangt de plant"), `Domain/Rewards.swift` (munten geschrapt), `docs/design.md` ("er is geen plant meer") | Niet noemen (richtlijn 2.3.1: geen functies die er niet zijn). |
| 4 | Dezelfde doc noemt **"houd je reeks vast"**. In de app is er geen zichtbare streak; `LegacyStreak` voedt alleen een serverveld voor de ranglijst. | `Domain/Rewards.swift` (`LegacyStreak`), `Views/ProgressScreen.swift:4` | Niet noemen. |
| 5 | Twee verschillende ondertitels en twee trefwoordenlijsten bestaan naast elkaar. | `app-store-metadata.md` vs `localization.md` | Dit document is nu de enige bron. |
| 6 | Trefwoorden in `app-store-metadata.md` zijn in *tekens* geteld ("99/100"). Apple noemt **100 bytes**; é, ü, ş en ı tellen dubbel. | [Apple: platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information) | `aso_check.py` telt trefwoorden in bytes. |
| 7 | Support-, privacy- en voorwaarden-URL's wijzen naar `alessio2005.github.io/focus-ios/…`, maar de repository heet nu `outstudy`. Een GitHub Pages-project staat onder de **repositorynaam**. De site is niet gepubliceerd (de Pages-API is vanuit deze sessie niet te bevragen). | `Sources/FocusApp/Domain/AppLinks.swift`, `docs/_config.yml` (geen `baseurl`) | 👤 Publiceer Pages en controleer de definitieve URL **vóór** je de beschrijving plakt. Verandert de URL, pas dan ook `AppLinks.swift` en de drie plakblokken (voorwaarden/privacy) aan. |
| 8 | De screenshots-job maakt `nl`, `nl` donker, `en`, `de` en een pseudo-taal. **Geen** `fr`, `es`, `it`, `pt-BR`, `tr`. | `.github/workflows/ios-build.yml` (`for lang in nl en de pseudo`, regel ~150) | Voor de overige vijf talen eerst de lijst in de workflow uitbreiden. |
| 9 | De job maakt kale schermafbeeldingen zonder bijschrift of toestelkader en het **blokkeerscherm** (Shield) is niet te screenshotten in de simulator. | `.github/workflows/ios-build.yml`, README ("Echt blokkeren werkt niet in de simulator") | Hero-screenshot 2 komt van een echte iPhone (§8). |
| 10 | Er is **één** app-icoon met donkere en getinte variant. Geen alternatieve iconen in de app. | `Assets.xcassets/AppIcon.appiconset/Contents.json` | Geen icoon-A/B-test mogelijk zonder codewijziging (§9). |
| 11 | De app is alleen iPhone (`TARGETED_DEVICE_FAMILY: "1"`), minimaal iOS 16.0. | `project.yml` | Alleen iPhone-screenshots nodig. |
| 12 | Er is **geen meting** in de app (geen analytics, geen paywall-events). | `docs/plus.md` ("er is nog geen meting in de app") | Alleen App Store Connect-analyse beschikbaar (§10). |
| 13 | In `docs/plus.md` staat bij "Slaap × focus" als plek "–", maar de code heeft het wel (`SleepFocusRow` in Inzicht). Documentatie loopt achter. | `Plus/InsightsPlusSections.swift:159` | Wel noemen, met "optioneel, alleen lezen". |
| 14 | `docs/app-store-metadata.md` zegt dat de eerste versie nog niet is ingediend. Ik ga ervan uit dat Outstudy **nog niet live** is. Dan heeft versie 1.0 geen "Wat is er nieuw"; die tekst is voor de eerste update (§7). | `app-store-metadata.md` kop | 👤 Is de app al live? Dan eerst de huidige App Store-pagina naast dit voorstel leggen. |

Niet gecontroleerd (staat niet in de repository): de actuele producten en prijzen in App Store Connect, en of er al een
App Store-record bestaat. `StoreKit/Outstudy.storekit` bevat jaar (€ 24,99, 2 weken gratis) en maand (€ 3,99), maar dat
is een testbestand, geen bewijs van wat live staat. De metadata hieronder noemt daarom **geen prijs of proefduur**.

## 3. Hoe de App Store zoekt (wat zeker is en wat niet)

**Zeker (Apple, geraadpleegd 12 dec 2026):**

- Naam max. **30** tekens, ondertitel max. **30**, promotietekst **170**, beschrijving **4000**, "Wat is er nieuw" **4000**,
  trefwoorden **100 bytes**. Trefwoorden: elk woord langer dan twee tekens; naam en bedrijfsnaam zijn al doorzoekbaar, dus niet
  herhalen; namen van andere apps of bedrijven zijn niet toegestaan.
  [Apple: app information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information),
  [Apple: platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information)
- Promotietekst is zonder nieuwe versie te wijzigen; "Wat is er nieuw" bestaat niet bij de eerste versie.
- Richtlijn 2.3.7: unieke naam, trefwoorden die de app accuraat beschrijven, **geen** merknamen van anderen, prijzen of
  "onverifieerbare productclaims" in naam, ondertitel, screenshots of previews. 2.3.3: screenshots tonen de app in gebruik.
  2.3.4: previews bestaan alleen uit schermopnames van de app. 2.3.8: metadata geschikt voor 4+.
  [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- Custom Product Pages: tot 70 extra pagina's per app, eigen screenshots, previews en promotietekst, eigen trefwoorden die in
  de organische zoekresultaten de standaardpagina vervangen; elke trefwoordcombinatie hoort bij één pagina.
  [Apple: custom product pages](https://developer.apple.com/app-store/custom-product-pages/)
- Product Page Optimization: tot 3 behandelingen van icoon, screenshots en previews tegen de standaardpagina, maximaal 90 dagen,
  alleen voor de standaardpagina; een alternatief icoon moet al in de app zitten.
  [Apple: Product Page Optimization](https://developer.apple.com/help/app-store-connect/create-product-page-optimization-tests/overview-of-product-page-optimization),
  [configureren](https://www.developer.apple.com/help/app-store-connect/create-product-page-optimization-tests/configure-test-treatments)
- Screenshots: tot 10 per toestelgrootte, jpeg of png, zonder alfakanaal; de grootste vereiste iPhone-maat is 1320 × 2868,
  1290 × 2796 of 1260 × 2736 (overige maten worden geschaald).
  [Apple: screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- App-previews: 15 tot 30 seconden, maximaal 3 per toestelgrootte en taal, 886 × 1920 portret, H.264 en max. 500 MB.
  [Apple: app preview specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications)

**Waarschijnlijk, maar niet van Apple (ASO-bureaus, eigen belang):**

- Naam en ondertitel wegen zwaarder dan het trefwoordenveld; de beschrijving telt niet mee voor ranking maar wel voor
  conversie. [AppTweak: ranking factors](https://www.apptweak.com/en/aso-blog/app-store-ranking-factors)
- Custom Product Pages tonen sinds 30 juli 2025 ook in organische zoekresultaten, en sinds 29 oktober 2025 kun je er 70 publiceren.
  [Appfigures](https://appfigures.com/resources/insights/20250718/1--custom-product-pages-are-the-app-stores-secret-weapon),
  [AppTweak: guide to CPP](https://www.apptweak.com/en/aso-blog/guide-to-custom-product-pages-cpp)
- Per land indexeert Apple naast de hoofdtaal ook een tweede lokalisatie, en **Engels (VK)** zou in vrijwel alle landen
  meetellen (één bureau noemt 172 van 175 storefronts, september 2026). Dit is **niet door Apple bevestigd** en voor
  Nederland, Turkije en Duitsland vond ik geen eigen rij; zie §6.4.
  [AppTweak: cross-localization](https://www.apptweak.com/aso-blog/how-to-benefit-from-cross-localization-on-the-app-store),
  [ASO Agency: cross-localization](https://asoagency.io/app-store-localizations)

Niet te controleren vanuit deze sessie: `apps.apple.com` en `itunes.apple.com` zijn niet bereikbaar (netwerkbeleid van deze
omgeving), dus de concurrentiegegevens in §4 komen uit zoekresultaten en artikelen, niet uit de live App Store.

## 4. Markt en concurrenten

Alleen wat ik kon onderbouwen. Prijzen komen uit artikelen van concurrerende partijen of vergelijkingssites en verschillen per
bron; **controleer ze in de live App Store (NL-storefront) voor je ze gebruikt.**

| App | Wat het is | Wat we zien | Bron |
|---|---|---|---|
| **Opal** (`Opal: Screen Time Control`) | Algemene schermtijd- en blokkeerapp voor iPhone, gebruikt Apples Schermtijd-API | Gratis met in-app-aankopen; abonnement genoemd rond $ 99,99 per jaar (bronnen verschillen: $ 79,99 tot $ 99,99); sterke analyse en "strikte" blokkade. Geen studieschema. | [App Store-listing](https://apps.apple.com/us/app/1497465230), [TechCrunch](https://techcrunch.com/2025/12/25/the-best-distraction-blockers-to-jumpstart-your-focus-in-the-new-year), [Screen Time Index](https://screentimeindex.com/posts/how-much-do-app-blockers-cost/) |
| **Freedom** | Blokkeerapp op meerdere platforms | Abonnement, genoemd rond $ 39,99 per jaar; geen gratis versie volgens één vergelijking; sessies synchroniseren over apparaten | [Freedom](https://freedom.to/blog/freedom-vs-opal-vs-blocksite-which-one-should-you-choose/), [Screen Time Index](https://screentimeindex.com/posts/how-much-do-app-blockers-cost/) |
| **Forest** (`Forest: Focus for Productivity`) | Gamified focustimer met bomen | Ondertitel in de US-storefront "Pomodoro Timer, ADHD & Study"; iOS eenmalig ongeveer $ 3,99 (bronnen verschillen). Werkt volgens vergelijkingen via gamification, niet via een harde blokkade. | [App Store-zoekresultaat](https://apps.apple.com/us/app/forest-focus-for-productivity/id866450515), [TaskGate](https://taskgate.co/whitepapers/competitive-analysis-2026) |
| **Study Bunny** (`Study Bunny: Focus Timer`) | Schattige studietimer met munten | 4+, Productiviteit, gratis met in-app-aankopen; reviews noemen advertenties | [App Store-zoekresultaat](https://apps.apple.com/us/app/study-bunny-focus-timer/id1478345385) |
| **Flipd** | Focus- en studietimer met studiekamers | Alleen de beschrijving gevonden; geen prijs gecontroleerd | [App Store-zoekresultaat](https://apps.apple.com/ly/app/flipd-focus-study-timer/id1071708905) |

Geen zoekvolumes, downloadcijfers of rankings gevonden die ik kan onderbouwen. Er is ook geen Nederlandstalige studentenapp
gevonden in de gebruikte zoekopdrachten, maar dat is **geen bewijs** dat die niet bestaat: een zoekopdracht in de NL-App Store
zelf ontbreekt (👤 zie §11, stap 1).

**Wat we eerlijk kunnen beweren (en zonder concurrenten te noemen):**

| Claim | Bewijs in de repo |
|---|---|
| Echte blokkade, ook als Outstudy dicht is | README ("Echte blokkade via Apple's Schermtijd … loopt door als Outstudy dicht is"), `ActivityMonitor/`, `ShieldConfiguration/` |
| Blokkeren is gratis, Plus voegt inzicht en planning toe | `docs/plus.md`, `Plus/PlusConfig.swift` |
| Een studieblok met één taak en optioneel een vak | `Views/StartSessionView.swift`, README |
| Parkeerlijst, pauzetegoed, strikte modus, vaste studietijden, dagelijkse limieten | README |
| Seizoenen per onderwijsperiode (8 tot 10 weken, laatste week = toetsweek) | `Domain/Progression.swift:208` |
| Geen advertenties, geen analytics van derden; zonder account blijft alles op de iPhone | README, `docs/privacy.md` |
| Vrienden, studiegroepjes en ranglijst, optioneel, vanaf 16, delen staat standaard uit | README, `Social/` |
| Widget, Live Activity, Dynamic Island, Siri-opdracht | `OutstudyWidget/`, `Intents/OutstudyShortcuts.swift` |

Niet beweren: "de beste", "#1", "bewezen hogere cijfers", "betere focus", medische of ADHD-claims, "verslavingsvrij".
Alle genoemde claims zijn verifieerbaar in de code en mogen dus in metadata staan.

## 5. Positionering en boodschap

**Doelgroep:** studenten (mbo, hbo, wo, vergelijkbaar buiten NL) die weten wat ze moeten doen en door hun telefoon worden
afgeleid. Zoekgedrag: functioneel ("app blokkeren", "pomodoro timer") of situationeel ("studeren zonder telefoon", "tentamenperiode").

**Kernbelofte (alle talen):** *Zet afleidende apps echt op slot tijdens je studieblok.* Daaronder drie bewijzen:

1. **Echt op slot** (Schermtijd, loopt door als de app dicht is).
2. **Eén taak per blok** met een parkeerlijst voor afleidende gedachten.
3. **Gratis blokkeren, zonder advertenties.** Plus is voor inzicht en tentamenplanning, niet voor het slot.

**Toon:** je/du/tu, kort, geen claims over resultaten ("je haalt hogere cijfers"). De bestaande woordenlijst in
[localization.md](localization.md) blijft leidend (studieblok, parkeerlijst, pauzetegoed, strikte modus).

**Naam in de App Store:** merk eerst, dan wat het doet. Merknaam `Outstudy` blijft de bundelweergavenaam
(`CFBundleDisplayName`); alleen het App Store-veld "Naam" krijgt het zoekwoord.

## 6. Zoekwoordstrategie

### 6.1 Intentieclusters

| Cluster | Voorbeeld (en) | Waar in de metadata |
|---|---|---|
| A. Blokkeren / schermtijd | app blocker, block apps, screen time | Naam of ondertitel (hoofdterm), rest in trefwoorden |
| B. Timers | focus timer, pomodoro, study timer | Ondertitel of naam |
| C. Student / studie | study, exam, homework, revision | Naam (study) en trefwoorden |
| D. Concentratie en afleiding | concentration, distraction | Trefwoorden |
| E. Samen studeren | study with friends, study group | Trefwoorden + Custom Product Page |

### 6.2 Regels die `aso_check.py` afdwingt

- Limieten per veld (§3); trefwoorden in bytes; geen spaties rond komma's; geen trefwoord < 3 tekens.
- Geen merknamen van anderen (Forest, Opal, Freedom, Study Bunny, Flora, Flipd e.d.), geen prijzen of prijstermen in naam,
  ondertitel of trefwoorden.
- Waarschuwing als een trefwoord al in naam of ondertitel staat (verspilde bytes) of als naam en ondertitel een woord delen.
- Alle 8 app-talen moeten aanwezig zijn.

### 6.3 Wat we **niet** weten (en hoe je het meet)

We hebben geen zoekvolume per term. De gekozen termen zijn een onderbouwde hypothese op basis van productfeiten, de
Appleterminologie in de app (Schermtijd = *Screen Time* enz.) en concurrentietitels. Meet na lancering:

1. 👤 Apple Ads (Advanced) → zoekwoordsuggesties tonen een **Search Popularity**-score per land. Controleer de 10 termen per taal;
   vervang termen met lage populariteit en vervang termen waar je niet op te winnen valt door nichetermen.
2. 👤 App Store Connect → Analytics → Acquisition: *Impressions*, *Product Page Views*, *Conversion Rate*, bronnen (App Store-zoekopdracht,
   Browse, App Referrer, Web Referrer). Wissel trefwoorden **maximaal één keer per versie**: Apple indexeert ze pas met een nieuwe versie.
3. Houd per taal een logboek bij: wat is gewijzigd, op welke datum, welke versie.

### 6.4 Extra lokalisatie Engels (VK)

Als bureaus gelijk hebben, indexeert Apple in veel landen (vermoedelijk ook NL, DE, FR, ES, IT, BR, TR) naast de hoofdtaal de
lokalisatie **Engels (VK)**. Dan is `en-GB` een gratis tweede trefwoordenveld voor die landen en kost het geen vertaalwerk
(zelfde app-teksten, Britse spelling). Daarom staat er in §7 een `en-GB`-blok met dezelfde naam, ondertitel en beschrijving, maar met
**andere** trefwoorden dan `en`.

- **Risico laag:** de extra tekst is dezelfde Engelse tekst en de app heeft Engels als terugvaltaal.
- 👤 **Verifieer** na het toevoegen in App Store Connect: zoek op een Engelse term uit het `en-GB`-veld in de NL-App Store
  (op een iPhone met NL-storefront) en kijk na twee weken of de impressies per land stijgen. Geen effect? Verwijder de
  lokalisatie; er gaat niets verloren.
- Apple bevestigt dit zelf niet; zie §3.
- Optioneel later: `es-MX` met dezelfde Spaanse tekst en andere trefwoorden; bureaus melden dat de VS-storefront Spaans (Mexico) indexeert.
  Niet in dit voorstel opgenomen, omdat de app Spaans (Spanje) levert.

## 7. Plakklare metadata per taal

Plak per taal in App Store Connect → je versie → *App Store*-lokalisatie. Koppel: nl = Nederlands (hoofdtaal), en = Engels (VS),
en-GB = Engels (VK), de = Duits, fr = Frans, es = Spaans (Spanje), it = Italiaans, pt-BR = Portugees (Brazilië), tr = Turks.

- **Telling** (gegenereerd door `scripts/aso_check.py --write-counts`; trefwoorden in bytes):

<!-- aso-counts:start -->

| taal | name | subtitle | promo | keywords | description | whats_new |
|---|---|---|---|---|---|---|
| nl | 26/30 | 26/30 | 156/170 | 99/100 | 2399/4000 | 274/4000 |
| en | 27/30 | 25/30 | 152/170 | 100/100 | 2300/4000 | 238/4000 |
| de | 24/30 | 28/30 | 167/170 | 96/100 | 2576/4000 | 287/4000 |
| fr | 27/30 | 25/30 | 162/170 | 92/100 | 2620/4000 | 307/4000 |
| es | 28/30 | 27/30 | 167/170 | 94/100 | 2516/4000 | 271/4000 |
| it | 24/30 | 28/30 | 167/170 | 99/100 | 2579/4000 | 257/4000 |
| pt-BR | 23/30 | 28/30 | 166/170 | 98/100 | 2450/4000 | 261/4000 |
| tr | 29/30 | 26/30 | 165/170 | 96/100 | 2384/4000 | 274/4000 |
| en-GB | 27/30 | 25/30 | 152/170 | 100/100 | 2300/4000 | 238/4000 |

<!-- aso-counts:end -->

- **Beschrijving** eindigt met de abonnementsregel die richtlijn 3.1.2 vraagt, zonder prijs (die staat in de app en bij Apple;
  een vaste prijs in de beschrijving loopt uit de pas zodra de storefront-prijs verandert). 👤 De twee links onderaan zijn de
  URL's uit `AppLinks.swift`; vervang ze door de echte Pages-URL's als die anders zijn (zie §2 punt 7).
- **"Wat is er nieuw"** is voor de **eerste update**, niet voor 1.0. Hij beschrijft wat er nu op `main` zit
  (Vandaag met volgende stap, onboarding in 12 stappen, inloggen met Apple of Google, energie uit Apple Gezondheid, nieuw merk en icoon).
  Pas aan op wat er in die versie werkelijk zit.
- Promotietekst mag je altijd wijzigen zonder nieuwe versie; gebruik hem voor tentamenperiodes of acties, nooit voor prijzen of
  onverifieerbare claims.
- Categorie: primair *Productiviteit*, secundair *Onderwijs* (👤, zoals in app-store-metadata.md).
- Leeftijd 4+ blijft juist (zie app-store-metadata.md §1).

### Nederlands (nl)

```aso locale=nl
[name]
Outstudy: Focus & Studeren
[subtitle]
Apps blokkeren en pomodoro
[promo]
Zet afleidende apps echt op slot tijdens je studieblok. Eén taak, Pomodoro of vrije duur, pauzetegoed en voortgang. Blokkeren is gratis, ook zonder account.
[keywords]
schermtijd,concentratie,afleiding,tentamen,huiswerk,timer,student,planner,vrienden,universiteit,hbo
[description]
Pak je telefoon na tien minuten studeren alweer? Outstudy zet de apps die jou afleiden echt op slot met Apple's Schermtijd, zodat je blijft zitten tot je studieblok klaar is.

ZO WERKT HET
Kies één taak, eventueel een vak, en een duur van 15 tot 180 minuten of een Pomodoro-ritme. Start je blok en de apps, categorieën en websites die jij koos gaan op slot. De blokkade loopt door als Outstudy dicht is. Bellen blijft werken, dus je blijft bereikbaar. Outstudy vraagt één keer toegang tot Schermtijd om te kunnen blokkeren.

BLOKKEREN IS GRATIS
Studieblokken, Pomodoro, strikte modus, pauzetegoed, vaste studietijden, dagelijkse limieten, blokkeerlijsten, vrienden en ranglijst kosten niets. Een account is niet nodig.

BLIJF OP KOERS
• Parkeerlijst: zet weg wat je te binnen schiet en pak het na je blok op.
• Pauzetegoed: verdien korte pauzes en bepaal zelf wanneer je ze neemt.
• Strikte modus: 30 seconden wachten en een zin overtypen voordat je kunt stoppen.
• Vaste studietijden: je blok start vanzelf op de dagen en tijden die jij kiest.
• Dagelijkse limieten voor apps die je te veel gebruikt.

ZIE JE VOORTGANG
Weekdoel en weekring, XP, levels en prestaties. Seizoenen lopen mee met je onderwijsperiode, tot en met de toetsweek. Zie je minuten per dag en per vak.

SAMEN STUDEREN (OPTIONEEL, VANAF 16 JAAR)
Maak een account voor studiegroepjes, vrienden en een ranglijst. Jij kiest wat je deelt en delen staat standaard uit. Melden en blokkeren kan altijd.

WIDGET, LIVE ACTIVITY EN SIRI
Een widget met je weekring, je lopende timer op het toegangsscherm en in het Dynamic Island, en een Opdracht om je laatste blok te herhalen.

OUTSTUDY PLUS (OPTIONEEL ABONNEMENT)
Tentamenmodus met aftelling en dagplan, weekdoelen per vak, persoonlijke inzichten en trends, je volledige geschiedenis en slaap tegenover focus als je Apple Gezondheid koppelt (optioneel, alleen lezen, blijft op je iPhone). De prijs en een eventuele proefperiode zie je voordat je abonneert. Betaling gaat via je Apple-account. Het abonnement verlengt automatisch, tenzij je minstens 24 uur voor het einde van de periode opzegt in de instellingen van je Apple-account.
Voorwaarden: https://alessio2005.github.io/focus-ios/voorwaarden
Privacy: https://alessio2005.github.io/focus-ios/privacy

PRIVACY
Geen advertenties en geen tracking. Zonder account blijft alles op je iPhone.

Gemaakt door studenten van Saxion Deventer.
[whats_new]
Vandaag laat nu je volgende stap zien, de onboarding bestaat uit 12 korte persoonlijke stappen en je kunt inloggen met Apple of Google voor vrienden en studiegroepjes. Nieuw: energie uit Apple Gezondheid (optioneel) en een fris merk met nieuw icoon. Blokkeren blijft gratis.
```

### English, US (en)

```aso locale=en
[name]
Outstudy: Study App Blocker
[subtitle]
Focus timer with Pomodoro
[promo]
Really lock distracting apps during your study block. One task, Pomodoro or free length, break credit and progress. Blocking is free, no account needed.
[keywords]
screen time,distraction,homework,exam,student,concentration,block apps,productivity,schedule,friends
[description]
Pick up your phone ten minutes into studying? Outstudy locks the apps that distract you with Apple's Screen Time, so you stay at your desk until your study block is done.

HOW IT WORKS
Choose one task, an optional subject and a length from 15 to 180 minutes, or a Pomodoro rhythm. Start the block and the apps, categories and websites you chose are locked. The lock keeps running when Outstudy is closed. Phone calls keep working, so you stay reachable. Outstudy asks for Screen Time access once so it can block.

BLOCKING IS FREE
Study blocks, Pomodoro, strict mode, break credit, fixed study times, daily limits, block lists, friends and the leaderboard cost nothing. No account needed.

STAY ON TRACK
• Parking list: park stray thoughts and pick them up after your block.
• Break credit: earn short breaks and decide when to take them.
• Strict mode: wait 30 seconds and retype a sentence before you can stop.
• Fixed study times: blocks start by themselves on the days and times you choose.
• Daily limits for the apps you use too much.

SEE YOUR PROGRESS
Weekly goal and week ring, XP, levels and achievements. Seasons follow your school terms, up to exam week. See your minutes per day and per subject.

STUDY TOGETHER (OPTIONAL, 16+)
Create an account for study groups, friends and a leaderboard. You choose what you share, and sharing is off by default. Reporting and blocking are always available.

WIDGET, LIVE ACTIVITY AND SIRI
A widget with your week ring, your running timer on the Lock Screen and in the Dynamic Island, and a Shortcut to repeat your last block.

OUTSTUDY PLUS (OPTIONAL SUBSCRIPTION)
Exam mode with countdown and daily plan, weekly goals per subject, personal insights and trends, your full history, and sleep versus focus if you connect Apple Health (optional, read-only, stays on your iPhone). The price and any free trial are shown before you subscribe. Payment is charged to your Apple Account. The subscription renews automatically unless you cancel at least 24 hours before the period ends, in your Apple Account settings.
Terms: https://alessio2005.github.io/focus-ios/voorwaarden
Privacy: https://alessio2005.github.io/focus-ios/privacy

PRIVACY
No ads and no tracking. Without an account everything stays on your iPhone.

Made by students from Saxion Deventer.
[whats_new]
Today now shows your next step, onboarding is 12 short personal steps, and you can sign in with Apple or Google for friends and study groups. New: energy from Apple Health (optional) and a fresh brand with a new icon. Blocking stays free.
```

### English, UK (en-GB)

Zelfde naam, ondertitel en beschrijving als `en` (Britse spelling), andere trefwoorden en promotietekst. Zie §6.4: voeg dit
alleen toe als je de extra indexering wilt testen.

```aso locale=en-GB
[name]
Outstudy: Study App Blocker
[subtitle]
Focus timer with Pomodoro
[promo]
Really lock distracting apps during your study block. One task, Pomodoro or free length, break credit and progress. Blocking is free, no account needed.
[keywords]
revision,exams,uni,screen time,distraction,homework,student,concentration,planner,friends,block apps
[description]
Pick up your phone ten minutes into studying? Outstudy locks the apps that distract you with Apple's Screen Time, so you stay at your desk until your study block is done.

HOW IT WORKS
Choose one task, an optional subject and a length from 15 to 180 minutes, or a Pomodoro rhythm. Start the block and the apps, categories and websites you chose are locked. The lock keeps running when Outstudy is closed. Phone calls keep working, so you stay reachable. Outstudy asks for Screen Time access once so it can block.

BLOCKING IS FREE
Study blocks, Pomodoro, strict mode, break credit, fixed study times, daily limits, block lists, friends and the leaderboard cost nothing. No account needed.

STAY ON TRACK
• Parking list: park stray thoughts and pick them up after your block.
• Break credit: earn short breaks and decide when to take them.
• Strict mode: wait 30 seconds and retype a sentence before you can stop.
• Fixed study times: blocks start by themselves on the days and times you choose.
• Daily limits for the apps you use too much.

SEE YOUR PROGRESS
Weekly goal and week ring, XP, levels and achievements. Seasons follow your school terms, up to exam week. See your minutes per day and per subject.

STUDY TOGETHER (OPTIONAL, 16+)
Create an account for study groups, friends and a leaderboard. You choose what you share, and sharing is off by default. Reporting and blocking are always available.

WIDGET, LIVE ACTIVITY AND SIRI
A widget with your week ring, your running timer on the Lock Screen and in the Dynamic Island, and a Shortcut to repeat your last block.

OUTSTUDY PLUS (OPTIONAL SUBSCRIPTION)
Exam mode with countdown and daily plan, weekly goals per subject, personal insights and trends, your full history, and sleep versus focus if you connect Apple Health (optional, read-only, stays on your iPhone). The price and any free trial are shown before you subscribe. Payment is charged to your Apple Account. The subscription renews automatically unless you cancel at least 24 hours before the period ends, in your Apple Account settings.
Terms: https://alessio2005.github.io/focus-ios/voorwaarden
Privacy: https://alessio2005.github.io/focus-ios/privacy

PRIVACY
No ads and no tracking. Without an account everything stays on your iPhone.

Made by students from Saxion Deventer.
[whats_new]
Today now shows your next step, onboarding is 12 short personal steps, and you can sign in with Apple or Google for friends and study groups. New: energy from Apple Health (optional) and a fresh brand with a new icon. Blocking stays free.
```

### Deutsch (de)

```aso locale=de
[name]
Outstudy: Lernen & Fokus
[subtitle]
Apps sperren, Pomodoro-Timer
[promo]
Sperre ablenkende Apps wirklich, solange dein Lernblock läuft. Eine Aufgabe, Pomodoro oder freie Dauer, Pausenguthaben, Fortschritt. Sperren ist kostenlos, ohne Konto.
[keywords]
bildschirmzeit,konzentration,ablenkung,hausaufgaben,prüfung,student,uni,lernplan,freunde,schule
[description]
Greifst du nach zehn Minuten Lernen schon wieder zum Handy? Outstudy sperrt die Apps, die dich ablenken, mit Bildschirmzeit von Apple, damit du dranbleibst, bis dein Lernblock vorbei ist.

SO FUNKTIONIERT'S
Wähle eine Aufgabe, optional ein Fach und eine Dauer von 15 bis 180 Minuten oder einen Pomodoro-Rhythmus. Starte den Block, und die Apps, Kategorien und Websites, die du gewählt hast, werden gesperrt. Die Sperre läuft weiter, auch wenn Outstudy geschlossen ist. Anrufe funktionieren weiterhin, du bleibst also erreichbar. Outstudy fragt einmal nach Zugriff auf Bildschirmzeit, um sperren zu können.

SPERREN IST KOSTENLOS
Lernblöcke, Pomodoro, strenger Modus, Pausenguthaben, feste Lernzeiten, Tageslimits, Sperrlisten, Freunde und Rangliste kosten nichts. Ein Konto brauchst du nicht.

BLEIB AM BALL
• Parkliste: Parke Gedanken, die dir einfallen, und nimm sie nach dem Block wieder auf.
• Pausenguthaben: Verdiene kurze Pausen und entscheide selbst, wann du sie nimmst.
• Strenger Modus: 30 Sekunden warten und einen Satz abtippen, bevor du abbrechen kannst.
• Feste Lernzeiten: Blöcke starten von selbst an den Tagen und Uhrzeiten, die du wählst.
• Tageslimits für Apps, die du zu viel nutzt.

SIEH DEINEN FORTSCHRITT
Wochenziel und Wochenring, XP, Level und Erfolge. Die Saisons folgen deinen Lernphasen bis zur Prüfungswoche. Sieh deine Minuten pro Tag und pro Fach.

GEMEINSAM LERNEN (OPTIONAL, AB 16)
Erstelle ein Konto für Lerngruppen, Freunde und eine Rangliste. Du entscheidest, was du teilst, und Teilen ist standardmäßig aus. Melden und Blockieren geht immer.

WIDGET, LIVE-AKTIVITÄT UND SIRI
Ein Widget mit deinem Wochenring, dein laufender Timer auf dem Sperrbildschirm und in der Dynamic Island und ein Kurzbefehl, um deinen letzten Block zu wiederholen.

OUTSTUDY PLUS (OPTIONALES ABO)
Prüfungsmodus mit Countdown und Tagesplan, Wochenziele pro Fach, persönliche Einblicke und Trends, dein kompletter Verlauf und Schlaf gegen Fokus, wenn du Health verbindest (optional, nur lesend, bleibt auf deinem iPhone). Preis und eine eventuelle kostenlose Testphase siehst du, bevor du abonnierst. Die Zahlung wird deinem Apple-Account belastet. Das Abo verlängert sich automatisch, wenn du nicht mindestens 24 Stunden vor Ablauf des Zeitraums in den Einstellungen deines Apple-Accounts kündigst.
Nutzungsbedingungen: https://alessio2005.github.io/focus-ios/voorwaarden
Datenschutz: https://alessio2005.github.io/focus-ios/privacy

DATENSCHUTZ
Keine Werbung, kein Tracking. Ohne Konto bleibt alles auf deinem iPhone.

Gemacht von Studierenden der Saxion Deventer.
[whats_new]
Heute zeigt jetzt deinen nächsten Schritt, das Onboarding besteht aus 12 kurzen persönlichen Schritten, und du kannst dich für Freunde und Lerngruppen mit Apple oder Google anmelden. Neu: Energie aus Apple Health (optional) und ein frischer Look mit neuem Icon. Sperren bleibt kostenlos.
```

### Français (fr)

```aso locale=fr
[name]
Outstudy: Révisions & Focus
[subtitle]
Bloque les apps, minuteur
[promo]
Verrouille vraiment les apps qui te distraient pendant ton bloc d'étude. Une tâche, Pomodoro ou durée libre, crédit de pause. Le blocage est gratuit, sans compte.
[keywords]
pomodoro,temps d'écran,concentration,distraction,examen,devoirs,étudiant,planning,amis,fac
[description]
Tu reprends ton téléphone après dix minutes de révision ? Outstudy verrouille les apps qui te distraient grâce à Temps d'écran d'Apple, pour que tu restes concentré jusqu'à la fin de ton bloc d'étude.

COMMENT ÇA MARCHE
Choisis une tâche, une matière si tu veux, et une durée de 15 à 180 minutes ou un rythme Pomodoro. Lance le bloc : les apps, catégories et sites que tu as choisis sont verrouillés. Le blocage continue même si Outstudy est fermée. Les appels fonctionnent toujours, tu restes joignable. Outstudy demande une seule fois l'accès à Temps d'écran pour pouvoir bloquer.

BLOQUER, C'EST GRATUIT
Blocs d'étude, Pomodoro, mode strict, crédit de pause, horaires fixes, limites quotidiennes, listes de blocage, amis et classement : tout est gratuit. Pas besoin de compte.

RESTE SUR LA BONNE VOIE
• Pense-bête : note ce qui te passe par la tête et reprends-le après ton bloc.
• Crédit de pause : gagne de courtes pauses et choisis quand les prendre.
• Mode strict : attends 30 secondes et recopie une phrase avant de pouvoir arrêter.
• Horaires fixes : les blocs démarrent seuls aux jours et heures que tu choisis.
• Limites quotidiennes pour les apps que tu utilises trop.

SUIS TES PROGRÈS
Objectif de la semaine et anneau hebdomadaire, XP, niveaux et succès. Les saisons suivent tes périodes scolaires, jusqu'à la semaine d'examens. Vois tes minutes par jour et par matière.

ÉTUDIER ENSEMBLE (OPTIONNEL, 16 ANS ET +)
Crée un compte pour les groupes d'étude, les amis et un classement. Tu choisis ce que tu partages, et le partage est désactivé par défaut. Signaler et bloquer sont toujours possibles.

WIDGET, LIVE ACTIVITY ET SIRI
Un widget avec l'anneau de ta semaine, ton minuteur en cours sur l'écran verrouillé et dans la Dynamic Island, et un raccourci pour répéter ton dernier bloc.

OUTSTUDY PLUS (ABONNEMENT OPTIONNEL)
Mode examen avec compte à rebours et plan du jour, objectifs hebdomadaires par matière, analyses et tendances personnelles, tout ton historique, et sommeil face à concentration si tu connectes Santé (optionnel, lecture seule, reste sur ton iPhone). Le prix et l'éventuel essai gratuit s'affichent avant que tu t'abonnes. Le paiement est débité sur ton compte Apple. L'abonnement se renouvelle automatiquement, sauf si tu l'annules au moins 24 heures avant la fin de la période, dans les réglages de ton compte Apple.
Conditions : https://alessio2005.github.io/focus-ios/voorwaarden
Confidentialité : https://alessio2005.github.io/focus-ios/privacy

CONFIDENTIALITÉ
Pas de publicité, pas de suivi. Sans compte, tout reste sur ton iPhone.

Créé par des étudiants de Saxion Deventer.
[whats_new]
Aujourd'hui affiche désormais ta prochaine étape, l'accueil se fait en 12 courtes étapes personnelles et tu peux te connecter avec Apple ou Google pour les amis et les groupes d'étude. Nouveau : l'énergie issue de Santé (optionnel) et une nouvelle identité avec une nouvelle icône. Le blocage reste gratuit.
```

### Español, España (es)

```aso locale=es
[name]
Outstudy: Estudiar y Enfoque
[subtitle]
Bloquea apps y usa Pomodoro
[promo]
Bloquea de verdad las apps que te distraen en tu bloque de estudio. Una tarea, Pomodoro o duración libre, saldo de descanso y progreso. Bloquear es gratis, sin cuenta.
[keywords]
temporizador,tiempo de uso,concentración,distracciones,examen,deberes,estudiante,planificador
[description]
¿Vuelves a coger el móvil a los diez minutos de estudiar? Outstudy bloquea las apps que te distraen con Tiempo de uso de Apple, para que sigas concentrado hasta que termine tu bloque de estudio.

CÓMO FUNCIONA
Elige una tarea, una asignatura si quieres y una duración de 15 a 180 minutos, o un ritmo Pomodoro. Empieza el bloque y las apps, categorías y webs que elegiste quedan bloqueadas. El bloqueo sigue activo aunque cierres Outstudy. Las llamadas siguen funcionando, así que sigues localizable. Outstudy pide acceso a Tiempo de uso una sola vez para poder bloquear.

BLOQUEAR ES GRATIS
Bloques de estudio, Pomodoro, modo estricto, saldo de descanso, horarios fijos, límites diarios, listas de bloqueo, amigos y clasificación son gratis. No necesitas cuenta.

NO PIERDAS EL RUMBO
• Para después: aparca lo que se te ocurra y retómalo al acabar el bloque.
• Saldo de descanso: gana descansos cortos y decide cuándo tomarlos.
• Modo estricto: espera 30 segundos y reescribe una frase antes de poder parar.
• Horarios fijos: los bloques empiezan solos los días y horas que elijas.
• Límites diarios para las apps que usas demasiado.

MIRA TU PROGRESO
Objetivo semanal y anillo de la semana, XP, niveles y logros. Las temporadas siguen tus periodos de clase, hasta la semana de exámenes. Consulta tus minutos por día y por asignatura.

ESTUDIAR EN COMPAÑÍA (OPCIONAL, A PARTIR DE 16 AÑOS)
Crea una cuenta para grupos de estudio, amigos y una clasificación. Tú eliges qué compartes y, por defecto, no se comparte nada. Siempre puedes denunciar y bloquear.

WIDGET, LIVE ACTIVITY Y SIRI
Un widget con tu anillo de la semana, tu temporizador en la pantalla de bloqueo y en la Dynamic Island, y un atajo para repetir tu último bloque.

OUTSTUDY PLUS (SUSCRIPCIÓN OPCIONAL)
Modo examen con cuenta atrás y plan del día, objetivos semanales por asignatura, análisis y tendencias personales, todo tu historial, y sueño frente a concentración si conectas Salud (opcional, solo lectura, se queda en tu iPhone). El precio y la posible prueba gratuita se muestran antes de suscribirte. El pago se carga a tu cuenta de Apple. La suscripción se renueva automáticamente salvo que la canceles al menos 24 horas antes de que acabe el periodo, en los ajustes de tu cuenta de Apple.
Condiciones: https://alessio2005.github.io/focus-ios/voorwaarden
Privacidad: https://alessio2005.github.io/focus-ios/privacy

PRIVACIDAD
Sin anuncios y sin seguimiento. Sin cuenta, todo se queda en tu iPhone.

Creada por estudiantes de Saxion Deventer.
[whats_new]
Hoy ahora muestra tu siguiente paso, la introducción son 12 pasos cortos y personales, y puedes iniciar sesión con Apple o Google para amigos y grupos de estudio. Novedad: energía desde Salud (opcional) y una imagen renovada con nuevo icono. Bloquear sigue siendo gratis.
```

### Italiano (it)

```aso locale=it
[name]
Outstudy: Studio e Focus
[subtitle]
Blocca le app e usa Pomodoro
[promo]
Blocca davvero le app che ti distraggono durante il blocco di studio. Un compito, Pomodoro o durata libera, credito pausa, progressi. Bloccare è gratis, senza account.
[keywords]
timer,tempo di utilizzo,concentrazione,distrazioni,esame,compiti,studente,università,pianificatore
[description]
Riprendi il telefono dopo dieci minuti di studio? Outstudy blocca le app che ti distraggono con Tempo di utilizzo di Apple, così resti concentrato finché il tuo blocco di studio non è finito.

COME FUNZIONA
Scegli un compito, una materia se vuoi e una durata da 15 a 180 minuti, oppure un ritmo Pomodoro. Avvia il blocco e le app, le categorie e i siti che hai scelto vengono bloccati. Il blocco continua anche se chiudi Outstudy. Le chiamate funzionano sempre, quindi resti raggiungibile. Outstudy chiede una sola volta l'accesso a Tempo di utilizzo per poter bloccare.

BLOCCARE È GRATIS
Blocchi di studio, Pomodoro, modalità rigorosa, credito pausa, orari fissi, limiti giornalieri, liste di blocco, amici e classifica sono gratuiti. Non serve un account.

RESTA SUL PEZZO
• Parcheggio pensieri: metti da parte ciò che ti viene in mente e riprendilo dopo il blocco.
• Credito pausa: guadagna brevi pause e decidi tu quando farle.
• Modalità rigorosa: aspetta 30 secondi e ricopia una frase prima di poter smettere.
• Orari fissi: i blocchi partono da soli nei giorni e negli orari che scegli.
• Limiti giornalieri per le app che usi troppo.

VEDI I TUOI PROGRESSI
Obiettivo settimanale e anello della settimana, XP, livelli e traguardi. Le stagioni seguono i tuoi periodi di lezione, fino alla settimana degli esami. Vedi i minuti per giorno e per materia.

STUDIARE INSIEME (FACOLTATIVO, DAI 16 ANNI)
Crea un account per gruppi di studio, amici e una classifica. Scegli tu cosa condividere e la condivisione è disattivata di default. Puoi sempre segnalare e bloccare.

WIDGET, LIVE ACTIVITY E SIRI
Un widget con l'anello della settimana, il timer in corso nella schermata di blocco e nella Dynamic Island e un comando rapido per ripetere l'ultimo blocco.

OUTSTUDY PLUS (ABBONAMENTO FACOLTATIVO)
Modalità esame con conto alla rovescia e piano del giorno, obiettivi settimanali per materia, analisi e tendenze personali, tutta la cronologia e sonno e concentrazione se colleghi Salute (facoltativo, sola lettura, resta sul tuo iPhone). Il prezzo e l'eventuale prova gratuita compaiono prima dell'abbonamento. Il pagamento viene addebitato sul tuo account Apple. L'abbonamento si rinnova automaticamente a meno che tu non lo annulli almeno 24 ore prima della fine del periodo, nelle impostazioni del tuo account Apple.
Condizioni: https://alessio2005.github.io/focus-ios/voorwaarden
Privacy: https://alessio2005.github.io/focus-ios/privacy

PRIVACY
Niente pubblicità e niente tracciamento. Senza account tutto resta sul tuo iPhone.

Creata da studenti della Saxion di Deventer.
[whats_new]
Oggi ora mostra il tuo prossimo passo, l'introduzione è fatta di 12 brevi passaggi personali e puoi accedere con Apple o Google per amici e gruppi di studio. Novità: energia da Salute (facoltativo) e un nuovo look con una nuova icona. Bloccare resta gratis.
```

### Português, Brasil (pt-BR)

```aso locale=pt-BR
[name]
Outstudy: Estudo e Foco
[subtitle]
Bloqueie apps e use Pomodoro
[promo]
Bloqueie de verdade os apps que distraem durante seu bloco de estudo. Uma tarefa, Pomodoro ou duração livre, saldo de pausa e progresso. Bloquear é grátis, sem conta.
[keywords]
timer,tempo de uso,concentração,distração,prova,lição de casa,estudante,faculdade,vestibular
[description]
Pega o celular depois de dez minutos de estudo? O Outstudy bloqueia os apps que distraem usando o Tempo de Uso da Apple, para você continuar focado até o fim do seu bloco de estudo.

COMO FUNCIONA
Escolha uma tarefa, uma matéria se quiser e uma duração de 15 a 180 minutos, ou um ritmo Pomodoro. Inicie o bloco e os apps, as categorias e os sites que você escolheu ficam bloqueados. O bloqueio continua mesmo com o Outstudy fechado. As ligações continuam funcionando, então você segue acessível. O Outstudy pede acesso ao Tempo de Uso uma única vez para poder bloquear.

BLOQUEAR É GRÁTIS
Blocos de estudo, Pomodoro, modo rigoroso, saldo de pausa, horários fixos, limites diários, listas de bloqueio, amigos e ranking são grátis. Não precisa de conta.

FIQUE NO RITMO
• Para depois: anote o que vier à cabeça e retome depois do bloco.
• Saldo de pausa: ganhe pausas curtas e decida quando usá-las.
• Modo rigoroso: espere 30 segundos e digite uma frase de novo antes de poder parar.
• Horários fixos: os blocos começam sozinhos nos dias e horários que você escolher.
• Limites diários para os apps que você usa demais.

ACOMPANHE SEU PROGRESSO
Meta semanal e anel da semana, XP, níveis e conquistas. As temporadas acompanham seus períodos letivos, até a semana de provas. Veja seus minutos por dia e por matéria.

ESTUDAR EM GRUPO (OPCIONAL, A PARTIR DE 16 ANOS)
Crie uma conta para grupos de estudo, amigos e um ranking. Você escolhe o que compartilhar, e o compartilhamento vem desativado. Denunciar e bloquear estão sempre disponíveis.

WIDGET, LIVE ACTIVITY E SIRI
Um widget com o anel da semana, seu cronômetro na tela bloqueada e na Dynamic Island, e um atalho para repetir seu último bloco.

OUTSTUDY PLUS (ASSINATURA OPCIONAL)
Modo prova com contagem regressiva e plano do dia, metas semanais por matéria, insights e tendências pessoais, todo o seu histórico, e sono versus foco se você conectar o Saúde (opcional, somente leitura, fica no seu iPhone). O preço e um eventual teste grátis aparecem antes de você assinar. A cobrança é feita na sua conta Apple. A assinatura renova automaticamente, a menos que você cancele pelo menos 24 horas antes do fim do período, nos ajustes da sua conta Apple.
Termos: https://alessio2005.github.io/focus-ios/voorwaarden
Privacidade: https://alessio2005.github.io/focus-ios/privacy

PRIVACIDADE
Sem anúncios e sem rastreamento. Sem conta, tudo fica no seu iPhone.

Feito por estudantes da Saxion Deventer.
[whats_new]
O Hoje agora mostra seu próximo passo, a introdução tem 12 passos curtos e pessoais, e você pode entrar com Apple ou Google para amigos e grupos de estudo. Novo: energia a partir do Saúde (opcional) e um visual renovado com novo ícone. Bloquear continua grátis.
```

### Türkçe (tr)

```aso locale=tr
[name]
Outstudy: Ders Çalışma & Odak
[subtitle]
Uygulama engelle, Pomodoro
[promo]
Çalışma bloğunda dikkatini dağıtan uygulamaları gerçekten kilitle. Tek görev, Pomodoro veya serbest süre, mola hakkı ve ilerleme. Engelleme ücretsiz, hesap gerekmez.
[keywords]
ekran süresi,konsantrasyon,dikkat,sınav,ödev,öğrenci,zamanlayıcı,planlayıcı,üniversite
[description]
Çalışmaya başladıktan on dakika sonra yine telefona mı sarıldın? Outstudy, dikkatini dağıtan uygulamaları Apple'ın Ekran Süresi özelliğiyle kilitler; böylece çalışma bloğun bitene kadar masandan kalkmazsın.

NASIL ÇALIŞIR
Bir görev, istersen bir ders ve 15 ile 180 dakika arasında bir süre ya da Pomodoro düzeni seç. Bloğu başlat; seçtiğin uygulamalar, kategoriler ve web siteleri kilitlenir. Outstudy kapalıyken de kilit devam eder. Aramalar çalışmaya devam eder, yani ulaşılabilir kalırsın. Outstudy, engelleyebilmek için Ekran Süresi erişimini yalnızca bir kez ister.

ENGELLEME ÜCRETSİZ
Çalışma blokları, Pomodoro, katı mod, mola hakkı, sabit çalışma saatleri, günlük sınırlar, engel listeleri, arkadaşlar ve sıralama ücretsizdir. Hesap gerekmez.

YOLDA KAL
• Sonra bakılacaklar: Aklına gelenleri kaydet, blok bitince geri dön.
• Mola hakkı: Kısa molalar kazan, ne zaman kullanacağına sen karar ver.
• Katı mod: Durdurmak için 30 saniye bekle ve bir cümleyi yeniden yaz.
• Sabit çalışma saatleri: Bloklar seçtiğin gün ve saatlerde kendiliğinden başlar.
• Çok kullandığın uygulamalar için günlük sınırlar.

İLERLEMENİ GÖR
Haftalık hedef ve hafta halkası, XP, seviyeler ve başarılar. Sezonlar okul dönemlerini sınav haftasına kadar takip eder. Günlük ve derse göre dakikalarını gör.

BİRLİKTE ÇALIŞ (İSTEĞE BAĞLI, 16+)
Çalışma grupları, arkadaşlar ve sıralama için hesap oluştur. Neyi paylaşacağına sen karar verirsin; paylaşım varsayılan olarak kapalıdır. Şikâyet etme ve engelleme her zaman mümkündür.

WIDGET, CANLI ETKİNLİK VE SIRI
Hafta halkanı gösteren bir widget, kilit ekranında ve Dynamic Island'da çalışan zamanlayıcın ve son bloğu tekrarlamak için bir Kısayol.

OUTSTUDY PLUS (İSTEĞE BAĞLI ABONELİK)
Geri sayımlı ve günlük planlı sınav modu, derse göre haftalık hedefler, kişisel içgörüler ve eğilimler, tüm geçmişin ve Sağlık'ı bağlarsan uyku ile odak karşılaştırması (isteğe bağlı, yalnızca okuma, iPhone'unda kalır). Fiyat ve varsa ücretsiz deneme, abone olmadan önce gösterilir. Ödeme Apple hesabından alınır. Dönem bitmeden en az 24 saat önce Apple hesabının ayarlarından iptal etmezsen abonelik otomatik olarak yenilenir.
Koşullar: https://alessio2005.github.io/focus-ios/voorwaarden
Gizlilik: https://alessio2005.github.io/focus-ios/privacy

GİZLİLİK
Reklam yok, izleme yok. Hesap olmadan her şey iPhone'unda kalır.

Saxion Deventer öğrencileri tarafından yapıldı.
[whats_new]
Bugün artık bir sonraki adımını gösteriyor, tanıtım 12 kısa kişisel adımdan oluşuyor ve arkadaşlar ile çalışma grupları için Apple veya Google ile giriş yapabilirsin. Yeni: Sağlık'tan enerji (isteğe bağlı) ve yeni bir simgeyle yenilenmiş görünüm. Engelleme ücretsiz kalıyor.
```

**Kwaliteitsnoot vertalingen:** de zeven niet-Nederlandse teksten zijn geschreven door Claude op basis van de woordenlijst in
[localization.md](localization.md), niet door een moedertaalspreker nagekeken. 👤 Laat vóór indienen minstens `de` en `tr`
(de risicovolste) door een moedertaalspreker lezen, en let op Apples eigen termen (*Screen Time*, *Health*, *Live Activities*) per taal.

## 8. Screenshotstoryline

**Principe:** de eerste drie screenshots zijn de enige die in zoekresultaten zichtbaar zijn en bepalen de conversie. Ze vertellen één verhaal:
*kies één taak → apps echt op slot → beloning.* Daarna volgen plannen, voortgang, samen en widget. Maximaal 10 toegestaan; wij gebruiken 8.
Bijschriften zijn kort (kop ≤ 28 tekens, regel eronder ≤ 40) en leesbaar op duimnagelgrootte.

Alleen schermen die in de code bestaan, uit de `-demoScreen`-lijst in `ios-build.yml`:

| # | Scherm (`demoScreen`) | Wat te zien | Waarom hier |
|---|---|---|---|
| 1 | `start` (`StartSessionView`) | Taak, vak, duur of Pomodoro, knop Start | Het begin van elk blok |
| 2 | Echte iPhone: **blokkeerscherm** (Shield) bij het openen van een geblokkeerde app | Outstudy-scherm met resterende tijd | Het bewijs dat het echt blokkeert; niet te maken in de simulator |
| 3 | `result` | Afgerond blok met XP en pauzetegoed | Beloning |
| 4 | `home` (`HomeView`) | Volgende stap, weekring | Dagelijks gebruik |
| 5 | `progress` | Seizoen, weekritme, level, prestaties | Voortgang |
| 6 | `exams` / `plan` | Tentamens met aftelling en dagplan (Plus) | Studentenprobleem; eerlijk gelabeld |
| 7 | `leaderboard` | Vrienden en ranglijst | Optioneel samen studeren |
| 8 | `widgets` | Widget, Live Activity, Dynamic Island | Buiten de app |

### 8.1 Teksten Nederlands en Engels (exact)

| # | NL kop | NL regel | EN kop | EN regel |
|---|---|---|---|---|
| 1 | Eén taak. Eén blok. | Jij kiest wat en hoe lang. | One task. One block. | You choose what and how long. |
| 2 | Afleidende apps op slot | Echt geblokkeerd met Schermtijd. | Distracting apps, locked | Truly blocked with Screen Time. |
| 3 | Blok af? Dat levert wat op | XP, levels en pauzetegoed. | Finish a block, earn XP | Levels and break credit too. |
| 4 | Altijd je volgende stap | Vandaag laat zien wat nu slim is. | Always know your next step | Today shows what to do now. |
| 5 | Zie je voortgang groeien | Weekdoel, levels en prestaties. | Watch your progress grow | Weekly goal, levels, achievements. |
| 6 | Plan je week en tentamens | Aftellen en dagplan met Plus. | Plan your week and exams | Countdown and daily plan with Plus. |
| 7 | Studeer met vrienden | Optioneel, vanaf 16 jaar. | Study with friends | Optional, 16+. |
| 8 | Widget en Dynamic Island | Je timer ook buiten de app. | Widget and Dynamic Island | Your timer outside the app. |

### 8.2 Voorstel overige talen (kop / regel)

Zelfde volgorde en inhoud; niet door een moedertaalspreker nagekeken (zie §7).

| # | de | fr | es | it | pt-BR | tr |
|---|---|---|---|---|---|---|
| 1 | Eine Aufgabe. Ein Block. / Du wählst, was und wie lange. | Une tâche. Un bloc. / Tu choisis quoi et combien de temps. | Una tarea. Un bloque. / Tú eliges qué y cuánto. | Un compito. Un blocco. / Scegli cosa e per quanto. | Uma tarefa. Um bloco. / Você escolhe o quê e por quanto tempo. | Tek görev. Tek blok. / Ne ve ne kadar süre, sen seç. |
| 2 | Ablenkende Apps gesperrt / Wirklich blockiert mit Bildschirmzeit. | Apps qui distraient verrouillées / Vraiment bloquées avec Temps d'écran. | Apps que distraen, bloqueadas / Bloqueo real con Tiempo de uso. | App che distraggono, bloccate / Bloccate davvero con Tempo di utilizzo. | Apps que distraem, bloqueados / Bloqueio real com Tempo de Uso. | Dikkat dağıtan uygulamalar kilitli / Ekran Süresi ile gerçekten engellenir. |
| 3 | Block fertig, XP kassiert / Dazu Level und Pausenguthaben. | Bloc fini, XP gagnés / Plus niveaux et crédit de pause. | Bloque hecho, XP ganados / Y niveles y saldo de descanso. | Blocco finito, XP guadagnati / Più livelli e credito pausa. | Bloco concluído, XP ganhos / E níveis e saldo de pausa. | Blok bitti, XP kazan / Seviyeler ve mola hakkı da var. |
| 4 | Immer dein nächster Schritt / Heute zeigt, was jetzt dran ist. | Toujours ta prochaine étape / Aujourd'hui montre quoi faire. | Siempre tu siguiente paso / Hoy te muestra qué hacer. | Sempre il tuo prossimo passo / Oggi ti mostra cosa fare. | Sempre seu próximo passo / O Hoje mostra o que fazer. | Hep bir sonraki adımın / Bugün ne yapacağını gösterir. |
| 5 | Sieh deinen Fortschritt wachsen / Wochenziel, Level, Erfolge. | Vois tes progrès grandir / Objectif, niveaux, succès. | Mira cómo crece tu progreso / Objetivo semanal, niveles, logros. | Guarda i progressi crescere / Obiettivo, livelli, traguardi. | Veja seu progresso crescer / Meta semanal, níveis, conquistas. | İlerlemenin büyümesini izle / Haftalık hedef, seviyeler, başarılar. |
| 6 | Plane Woche und Prüfungen / Countdown und Tagesplan mit Plus. | Planifie semaine et examens / Compte à rebours et plan du jour avec Plus. | Planifica semana y exámenes / Cuenta atrás y plan del día con Plus. | Pianifica settimana ed esami / Conto alla rovescia e piano con Plus. | Planeje semana e provas / Contagem e plano do dia com Plus. | Haftanı ve sınavları planla / Plus ile geri sayım ve günlük plan. |
| 7 | Lerne mit Freunden / Optional, ab 16. | Étudie avec tes amis / Optionnel, dès 16 ans. | Estudia con amigos / Opcional, desde 16 años. | Studia con gli amici / Facoltativo, dai 16 anni. | Estude com amigos / Opcional, a partir de 16 anos. | Arkadaşlarınla çalış / İsteğe bağlı, 16+. |
| 8 | Widget und Dynamic Island / Dein Timer auch außerhalb der App. | Widget et Dynamic Island / Ton minuteur hors de l'app. | Widget y Dynamic Island / Tu temporizador fuera de la app. | Widget e Dynamic Island / Il timer anche fuori dall'app. | Widget e Dynamic Island / Seu cronômetro fora do app. | Widget ve Dynamic Island / Zamanlayıcın uygulamanın dışında da. |

`en-GB` gebruikt de Engelse teksten. Kop 3 in `fr`/`de` is informeel; pas de kop aan als hij op het beeld te lang wordt.

### 8.3 Productie

- Bron: de CI-job `screenshots` (alleen `workflow_dispatch`). Voeg `fr es it pt-BR tr` toe aan `for lang in …` en `shoot …` in
  `.github/workflows/ios-build.yml` voor je ze nodig hebt (nu alleen nl, nl donker, en, de, pseudo). Niet in deze PR gedaan.
- Gebruik de statusbalk-override uit de workflow (9:41, volle batterij, volle ontvangst) en de grootste verplichte maat
  (**1320 × 2868**); Apple schaalt kleinere maten. Geen alfakanaal.
- Bijschriften en toestelkader: bouw in een ontwerptool (Figma of Canva, §11). Merkpalet: navy, indigo, mint op off-white
  (`docs/design.md`). Eén lettertype (SF Rounded voor de koppen), kop in navy op off-white of wit op navy; geen schaduw- of glans-effecten.
- Geen prijs, geen "gratis proefperiode", geen vergelijkingen met andere apps in beeld (richtlijn 2.3.7).
- Screenshot 2 komt van een echte iPhone met Schermtijd-toestemming. Laat alleen het Outstudy-blokkeerscherm zien; **geen** logo's of schermen
  van andere merken (richtlijn 2.3.7) en geen echte accounts van anderen.
- Plus-schermen (6) zijn toegestaan omdat ze tonen wat de app doet, maar labelen "met Plus" in de regel (zie boven).
- Persoonlijke gegevens: demo-data uit `ScreenshotMode`; geen echte namen of schoolgegevens.

## 9. App-preview en icoon

### 9.1 App-preview (optioneel, na de screenshots)

15 tot 30 seconden, **alleen schermopname van de app** (2.3.4), portret 886 × 1920, zonder verplichte stem. Opnemen op een echte iPhone via
Schermopname (het blokkeren werkt niet in de simulator). Geluid uit-vriendelijk: korte bijschriften in beeld.

| Tijd | Beeld | Bijschrift (EN / NL) |
|---|---|---|
| 0–4 s | Start-scherm: taak intypen, 25 minuten kiezen | "One task. One block." / "Eén taak. Eén blok." |
| 4–10 s | Start tikken; startscherm, dan een geblokkeerde app openen: blokkeerscherm van Outstudy | "Distracting apps, locked." / "Afleidende apps op slot." |
| 10–16 s | Terug in Outstudy: parkeerlijst, gedachte opslaan | "Park stray thoughts." / "Parkeer afleidende gedachten." |
| 16–22 s | Blok klaar: resultaat met XP en pauzetegoed | "Finish, earn XP." / "Klaar? XP erbij." |
| 22–28 s | Weekring en voortgang | "Watch your week fill." / "Zie je week vollopen." |

Posterframe is standaard op 5 seconden: zorg dat daar het blokkeerscherm staat. Eén preview per taal is genoeg om te beginnen; EN en NL eerst.

### 9.2 Icoon

- Nu: één icoon met donkere en getinte variant (`AppIcon-1024*.png`), merkpalet navy/indigo/mint.
- 👤 Controleer vóór indienen of het icoon op 60 × 60 pt leesbaar blijft, ook in getinte en donkere stand, en of het niets lijkt
  op een merk van een ander.
- **Icoontest (PPO):** pas mogelijk als alternatieve iconen in de app zitten (Apple: een alternatief icoon moet in de binary zitten;
  nu is er geen). Dat is een codewijziging (aparte pull request, andere thread). Hypothese om te testen: icoon met afgebeeld slot
  tegenover het huidige merkicoon. Niet doen vóór er genoeg verkeer is (§10).
- Geen icoon-wissel in dezelfde release als een naamwijziging: dan weet je niet welke de verandering veroorzaakte.

## 10. Experimenten: Product Page Optimization en Custom Product Pages

**Voorwaarden:** de app is live; er is genoeg verkeer voor een eerlijke test. Hoeveel is genoeg, is **niet bekend**: App Store Connect toont per
behandeling een betrouwbaarheidsniveau; wacht tot dat voldoende is. We stellen vooraf vast: **één variabele per test,
minimaal 14 dagen en een volledig aantal weken (studenten studeren in een weekritme), geen test tijdens een lancering,
actie of schoolvakantie, en nooit stoppen op een eenmalige piek.** Geen winnaar zonder betrouwbaarheid.

### 10.1 PPO-volgorde (standaardpagina, per taal)

| Test | Controle | Behandeling A | Behandeling B | Meetwaarde |
|---|---|---|---|---|
| 1. Eerste screenshot | #1 *Eén taak. Eén blok.* (start) | #1 = blokkeerscherm (echt blokkeren) | #1 = weekring met voortgang | Conversieratio (downloads / unieke weergaven) |
| 2. Volgorde | Storyline §8 | Samen-schermen vóór voortgang | — | Conversieratio |
| 3. Kopstijl | Functie ("Afleidende apps op slot") | Uitkomst ("Blijf zitten tot je klaar bent") | — | Conversieratio |
| 4. Icoon | Huidig | Alternatief (na codewijziging) | — | Conversieratio |

Eén test tegelijk per taal. Begin met `nl` en `en`; de andere talen volgen als daar genoeg verkeer is.
Behandelingen moeten dezelfde waarheid vertellen (geen valse claims in B).

### 10.2 Custom Product Pages (CPP): per zoekintentie en kanaal

Elke CPP heeft een eigen URL en kan trefwoorden uit het trefwoordenveld krijgen (§3). Eerst CPP's voor kanalen waar je al verkeer stuurt
(TikTok/Instagram, onderwijsinstellingen, Apple Ads); daarna organisch per trefwoord.

| CPP | Eerste screenshots | Trefwoorden (nl) | Kanaal |
|---|---|---|---|
| `cpp-blokkeren` | blokkeerscherm, start, resultaat | schermtijd, afleiding | Apple Ads, social over studeren zonder telefoon |
| `cpp-pomodoro` | Pomodoro-instelling, lopend blok, Live Activity | timer | zoekwoord "pomodoro" |
| `cpp-tentamen` | tentamens met aftelling en dagplan (Plus), voortgang | tentamen, huiswerk | tentamenperiode (promotietekst en campagne) |
| `cpp-vrienden` | ranglijst, studiegroepje | vrienden | studentenverenigingen, groepschats |
| `cpp-privacy` | privacy-scherm, "Geen advertenties" | — | ouders, onderwijsinstellingen, reviews |

Elke trefwoordcombinatie hoort bij één pagina; wijs trefwoorden toe via het veld van die taal, niet uit naam of ondertitel. Alleen CPP's
bouwen voor kanalen waar je daadwerkelijk verkeer stuurt (Apple geeft per CPP *Impressions*, *Downloads*, *Conversion Rate* en retentie).
Geen prijzen of proefperiodes in de promotietekst van een CPP.

**Meetplan per CPP vooraf:** primair conversie naar download, secundair retentie dag 1/dag 7 uit App Store Connect (Apple toont retentie per CPP);
Plus-conversie is niet te meten (geen analytics, §2 punt 12).

## 11. Checklist voor Alessio

👤 = jij; ik heb niets in App Store Connect, GitHub Pages of een ontwerptool aangepast.

1. **Controleer de markt zelf in de NL-App Store:** zoek "studeren", "app blokkeren", "pomodoro", "focus timer", "tentamen" en noteer
   de eerste 5 resultaten, hun ondertitels en screenshots. Dat kon ik niet vanuit deze sessie.
2. **GitHub Pages publiceren** en de echte URL's van voorwaarden, privacy en support vaststellen (§2 punt 7).
3. **Apple Ads → Search Popularity** voor de trefwoorden per taal (§6.3), vervang zwakke termen.
4. **Nieuw record in App Store Connect:** naam, ondertitel, trefwoorden, beschrijving in alle acht talen plakken (§7). Optioneel `en-GB`.
5. **Moedertaallezers** voor `de` en `tr` (en liefst `fr`, `es`).
6. **Screenshots** maken: breid de CI-lijst uit met de vijf ontbrekende talen, maak screenshot 2 op een iPhone, en ontwerp de bijschriften (§8).
7. **Categorie, leeftijd, privacylabels, reviewnotities:** zie [app-store-metadata.md](app-store-metadata.md), [app-store-privacy.md](app-store-privacy.md),
   [review-notes.md](review-notes.md); deze PR wijzigt die niet.
8. **Na lancering:** eerst twee weken meten, dan §10.

**Risico's:** (a) een naam met zoekwoorden kan worden afgekeurd als hij misleidend wordt gevonden; `Outstudy: Study App Blocker` beschrijft de
app, maar Apple beoordeelt dat. Val terug op `Outstudy` of `Outstudy: Focus & Study` als dat gebeurt. (b) De Engelse naam bevat "App Blocker",
dat een categorie is, geen merk. (c) "Saxion Deventer" noemt een instelling; houd dit alleen als jullie dat zo willen presenteren en laat
niet doorschemeren dat de hogeschool de app aanbiedt (richtlijn 2.3.7, "onverifieerbare claims"). (d) `vestibular` (pt-BR) is de naam
van een toelatingsexamen, geen concurrent; verwijder als je het te ver vindt.

## 12. Validatie

```bash
python3 scripts/aso_check.py                  # controleer alle talen, exitcode 1 bij fouten
python3 scripts/aso_check.py --write-counts   # ververs de telling-tabel in §7
```

Wat het controleert staat in §6.2. Het script leest de codeblokken in §7 van dit document en is de enige bron van waarheid voor de tellingen.

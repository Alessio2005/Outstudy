# Outstudy growth-audit (fase 1) en prioritering

*Stand van de repository: `main` op commit `4549c6c` (11 december 2026), app-versie 1.0.0 (build 1). Audit gedaan op 12 december 2026.*
*Alleen docs: deze audit verandert geen code, geen App Store Connect en geen Supabase.*

Dit is deliverable A van de growth-aanpak: de volledige repository-audit (opdracht sectie 3) en de prioritering in P0, P1 en
P2 met ICE (sectie 13). De andere threads schrijven `aso-strategy`, `plus-growth-strategy`, `growth-measurement` en
`app-store-connect-growth`; waar een bevinding daar thuishoort, staat dat erbij.

## 0. Samenvatting

**Waar Outstudy nu staat.** Een goed doordachte, privacyvriendelijke app die nog niet is uitgebracht: de docs zeggen zelf dat
niets is ingediend (`docs/app-store-metadata.md:4`), versie is 1.0.0 build 1 (`project.yml`), en er is geen enkele gemeten
conversie, retentie of download. **Alle prioriteiten hieronder zijn daarom gebaseerd op de code, niet op data.** Waar een
getal ontbreekt staat dat expliciet (sectie 12).

**Wat al sterk is** (niet kapotmaken):
- Eerlijke paywall: exacte prijs en datum eerste afschrijving boven de knop, sluitknop altijd zichtbaar, geen nep-schaarste
  (`PaywallView.swift`, `PaywallText.swift`). Dit verlaagt het risico op terugbetalingen en op afkeuring bij App Review.
- Blokkeren blijft gratis; geen betaalmuur in de onboarding. Past bij App Review 4.10 en bij het vertrouwen van studenten.
- De onboarding past de app echt aan (blokduur, weekdoel, blokkeerlijst, ranglijst, tentamenhulp) in plaats van alleen vragen
  te stellen (`OnboardingFlow.swift:124-148`).
- Een lokale, privacyvriendelijke funnel-meting bestaat al (`Domain/Funnel.swift`, scherm *Eerste stappen*).
- 8 talen volledig in de catalogus: 1126 sleutels, geen enkele ontbrekende of lege vertaling (sectie 7).

**De tien belangrijkste bevindingen** (details en bewijs in de secties erna):

| # | Bevinding | Ernst | Sectie |
| --- | --- | --- | --- |
| 1 | De in-app links naar Voorwaarden, Privacy en Support wijzen naar `…github.io/focus-ios/…`, maar de repository heet *Outstudy* en GitHub meldt als homepage `…github.io/Outstudy/`. De paywall en App Review (3.1.2, 5.1.1) vragen werkende links. Ik kon de URL's niet openen (netwerk geblokkeerd), dus **eerst controleren**. | Hoog | 4.5 |
| 2 | `docs/voorwaarden.md` heeft geen artikel over het abonnement, terwijl `docs/plus.md:114` dat vóór indienen eist en de paywall ernaar linkt. | Hoog | 4.5 |
| 3 | Er is geen meting van paywall → proef → aankoop. De funnel kent alleen onboarding en blokken; een prijstest (variant B) is daarom niet te lezen. | Hoog | 5 |
| 4 | Het eerste blok in de onboarding is zo lang als de gekozen standaardduur (tot 90 minuten), behalve bij "Beginnen is lastig" (15 min). Activatie ("eerste blok afgerond") hangt af van dit blok. | Hoog | 3.3 |
| 5 | Het proactieve Plus-moment (eerste weekoverzicht) komt na 3 blokken, maar de persoonlijke inzichten die het belooft hebben 10 blokken over 5 dagen nodig. De belofte kan niet worden ingelost op het moment van aanbieden. | Hoog | 4.2 |
| 6 | De herinnering voor het einde van de proef wordt gewist als de producten niet laden (bijv. offline start). De paywall belooft die herinnering. | Middel | 4.3 |
| 7 | Als Schermtijd-toestemming wordt geweigerd, toont de app een rauwe systeemfout en geen weg naar Instellingen; "Meldingen toestaan" doet niets meer na een weigering. | Middel | 3.2, 3.5 |
| 8 | De App Store-metadata in de docs zegt dat de app alleen Nederlands is (is 8 talen) en belooft plant, reeks en thema's (bestaan niet meer). Risico op afkeuring (2.3.1) en gemiste ASO in 8 talen. | Hoog | 6 |
| 9 | `docs/review-notes.md` beschrijft een test met een blok van 1 minuut (minimum is 15), verouderde navigatie en noemt Plus niet. | Middel | 8 |
| 10 | Plus is vooral "analyse achteraf". De waarde komt laat (inzichten na 10 blokken, trends na 2 weken, geschiedenislimiet na 28 dagen), terwijl de proef 14 dagen duurt. De enige direct voelbare Plus-waarde (tentamenplan) heeft geen natuurlijke ingang vanuit het gratis tentamenscherm. | Middel | 4.4 |

## 1. Methode en beperkingen

Gelezen: README, `docs/` (alle bestanden die in de opdracht staan plus `privacy`, `support`, `localization`, `design`,
`review-notes`, `productie-fase1`), `project.yml`, `StoreKit/Outstudy.storekit`, `.github/workflows/`, `Sources/FocusApp/Plus`,
`Views`, `Domain`, `Store`, `Social` (alleen waar relevant), `Sources/Shared`, de drie extensies en de tests. De
String Catalog is met een script doorgerekend.

Niet gedaan of niet mogelijk:
- **Geen build of test uitgevoerd.** Er is geen macOS/Xcode in deze omgeving; alles komt uit code lezen. Waar gedrag van iOS of
  StoreKit uitmaakt, staat "te verifiëren op een toestel of in Sandbox".
- **Geen toegang tot App Store Connect**, dus de echte producten, prijzen, proef en prijzen per land zijn niet gecontroleerd.
  De repository documenteert €24,99 per jaar met 14 dagen proef, €3,99 per maand en €34,99 als testvariant; of die in
  App Store Connect zo staan, is onbekend.
- **GitHub Pages en de URL's niet opgehaald** (hosts niet toegestaan in deze sessie).
- Vertalingen zijn op volledigheid gecontroleerd, niet op taalkwaliteit.

Verwijzingen staan als `bestand:regel` (regelnummers van de commit hierboven).

## 2. Product en verdienmodel in één blik

- iOS 16+, alleen iPhone (`project.yml`: `deploymentTarget iOS 16.0`, `TARGETED_DEVICE_FAMILY 1`), SwiftUI, vier tabs
  (*Vandaag, Plannen, Voortgang, Samen*) en een profielknop (`Views/RootView.swift:123-139`).
- Vier extensies/targets met Family Controls (app, ActivityMonitor, ShieldConfiguration, ShieldAction); widget zonder.
  Het Family Controls *Distribution*-entitlement moet voor die bundle-ID's goedgekeurd zijn (README:115-117,
  `docs/app-store-privacy.md`). **Of dat nu zo is, staat nergens in de repository**; zonder dat kan de app niet in de
  App Store (open vraag, sectie 12).
- Plus: één abonnementsgroep, producten `…plus.yearly` (14 dagen gratis), `…plus.yearly.b` (weight 0) en `…plus.monthly`
  (`Plus/PlusConfig.swift:31-40`, `StoreKit/Outstudy.storekit`).
- Er is geen server voor Plus; aankopen worden alleen via StoreKit 2 op het toestel afgehandeld.

## 3. Onboarding, Schermtijd en het eerste studieblok

### 3.1 Onboarding: stappen en afhaakrisico (opdracht 1, 2, 3)

De onboarding heeft **12 schermen** (`OnboardingFlow.swift:8-9`): welkom, 8 vragen (niveau, afleiding, wat is lastig, wanneer,
blokduur, weekdoel, tentamen, alleen of samen), jouw plan, Schermtijd en apps, eerste blok. Alle vragen zijn overslaanbaar
("Sla over", `OnboardingView.swift:149`); "Ga door" is pas actief na een antwoord (regel 148).

Aantal tikken tot het systeemscherm voor Schermtijd verschijnt: welkom (1) + 8 vragen (8, ook bij overslaan) + plan (1) = **10
tikken**, dan nog de knop "Geef toegang tot Schermtijd" (11e). De waarde ("Jouw studieplan", `OnboardingView.swift:287-314`) staat
dus vóór de toestemming, wat goed is, maar de gebruiker heeft dan nog niets gedaan met wat Outstudy belooft.

Waar gebruikers waarschijnlijk afhaken (hypotheses, niet gemeten):
1. **Lengte van de vragenreeks.** De onboarding is net herschreven naar 12 persoonlijke stappen (commit `03ca95b`, PR #42) en dat is
   niet gemeten. De welkomsttekst stelt "Acht korte vragen" (`OnboardingView.swift:214`), wat de verwachting zet, maar ook het
   aantal als drempel laat zien.
2. **De Schermtijd-prompt.** iOS toont hier zijn eigen systeemscherm, dat de app niet kan aanpassen. De eigen
   uitleg ervóór is goed (regel 335-336: "Outstudy ziet niet welke apps je kiest, en alles blijft op je iPhone").
3. **Apps kiezen** met Apple's `familyActivityPicker`: niet aan te passen, kan lang duren. Er is een tip per afleidingstype
   (`pickerTip`, regel 356).

Wat ontbreekt om dit te beoordelen: de funnel (`FunnelLog.Step`, `Domain/Funnel.swift:12-22`) legt alleen vast of een stap
bereikt is (`questionsAnswered`, `screenTimeGranted`, `appsChosen`, `onboardingFinished`), niet **bij welk scherm** iemand
stopt. Zie voorstel M-1 in sectie 11.

### 3.2 Schermtijd-toestemming (opdracht 4)

- Het verzoek staat in onboarding (`OnboardingView.swift:157-162`), op Vandaag als eerste volgende stap (`NextStep.allowBlocking`,
  `Domain/NextStep.swift:35`), in het startscherm (`StartSessionView.swift:213-217`), in Blokkeren
  (`BlockingView.swift:147`) en in Profiel > Instellingen (`MoreView.swift:159`). Dat is goed: nooit een doodlopende weg.
- Het is `.individual` autorisatie (`ScreenTimeManager.swift:56`), dus de gebruiker beslist zelf.
- **Probleem 1, foutafhandeling:** bij een geweigerde of mislukte toestemming zet de app `lastError = "Toestemming mislukt:
  \(error.localizedDescription)"` (`ScreenTimeManager.swift:59`). Dat is een rauwe systeemtekst, in de onboarding zonder
  vervolgstap behalve "Later". Er is geen knop naar iOS-instellingen (de enige `openSettingsURLString` staat bij de taalkeuze,
  `MoreView.swift:178`).
- **Probleem 2, eerste blok zonder toestemming:** zonder toestemming of apps start er geen blok
  (`AppStore.swift:start`, melding "Studieblok niet gestart…"). Bewust (review-eis), maar het betekent dat wie "Later" kiest
  pas na een extra rondje de kernwaarde ziet. De volgende-stapkaart op Vandaag vangt dit op, wat goed is.
- Te verifiëren op een toestel: wat iOS doet bij een tweede `requestAuthorization` na een weigering.

### 3.3 Eerste studieblok starten en afronden (opdracht 5, 6)

- Start in de onboarding: `finish(startBlock: true)` (`OnboardingView.swift:510-521`) start een blok `single(draft.firstBlockMinutes)`
  met de taak of "Eerste studieblok".
- **Bevinding:** `firstBlockMinutes` is `min(default, 15)` alleen bij `challenge == .starting`; anders de standaardduur uit de
  vraag "Hoe lang kun je meestal gefocust blijven?" (opties 25, 45, 60, 90 min; `OnboardingFlow.swift:129-131`, `117-120`). Wie 90 kiest
  krijgt een eerste blok van 90 minuten. De funnel noemt zelf "eerste blok afgerond binnen 24 uur" als activatie
  (`Funnel.swift:101-105`). Een lang eerste blok verhoogt de kans dat het niet wordt afgemaakt; de kans op een eerste
  succeservaring is belangrijker dan de gewenste duur. **Dit is een hypothese**, geschikt voor een lokale A/B-vergelijking
  of een eenvoudige limiet (voorstel A-1).
- Home-kaart "Begin met één klein blok" zegt hard "25 minuten is genoeg" (`HomeView.swift:184`) ongeacht de voorkeur van de gebruiker.
- Minimale blokduur is 15 minuten (`StartSessionView.swift:130`, `144`). `docs/review-notes.md:34` zegt dat de reviewer
  "1 minute" kan instellen. Dat klopt niet.
- Afronden: resultaatscherm met XP, weekritme, seizoen, parkeerlijst, prestaties en **"Plan volgend blok"** als hoofdactie
  (`ActiveSessionView.swift:411-436`). Dit is de belangrijkste retentiehaak en hij is al aanwezig. Na precies het derde blok
  volgt een uitnodiging voor Samen (`SamenInviteMoment`, `Social/SamenModels.swift`); Apple Health wordt na het eerste afgeronde blok
  aangeboden (`EnergyStore.takeConnectionOffer`).
- Er is **geen** verzoek om een beoordeling (`requestReview` komt nergens voor) en geen deelactie van een prestatie of weekdoel.
  Uitnodigingen delen een `focusblok://`-link (`Social/SocialModels.swift:80`, `AddFriendView.swift:60`) die bij iemand zonder app niets
  doet; er is geen App Store-link in de tekst. Pas relevant zodra de app live is.

### 3.4 Hoe de app waarde laat zien (opdracht 7)

Vandaag: volgende stap, weekring, energie, volgend blok, tentamen, rang. Voortgang: seizoen, weekritme, level, prestaties; Inzicht met
grafieken. De eerste echte waarde is het voltooide blok plus het weekritme. Plus-waarde (inzichten) vergt weken data, zie 4.4.
De Live Activity en widget (`docs/widget-live-activity.md`) houden de timer zichtbaar en zijn retentiehulp; ze staan niet in de
store-metadata (sectie 6).

### 3.5 Meldingen (opdracht 16)

| Melding | Wanneer | Bron | Opmerking |
| --- | --- | --- | --- |
| Pauze, weer focussen, studieblok klaar | Tijdens een blok | `AppStore.swift:scheduleNotifications` | Taak staat standaard niet in de tekst (privacy, `PrivacyText`) |
| Tijd voor je studieblok | Op het door de gebruiker gekozen tijdstip | `AppStore.planNextBlock` | Eén melding, zonder taak |
| Je proefperiode van Plus eindigt bijna | 2 dagen voor einde proef | `PlusStore.scheduleTrialReminder` | Beloofd op de paywall |

Observaties:
- De toestemming voor meldingen wordt zonder uitleg gevraagd op het moment dat het eerste blok start
  (`OnboardingView.swift:514`, `StartSessionView.swift:258`, `ActiveSessionView.swift:522`). iOS vraagt maar één keer; een
  eigen korte uitleg ervóór kost niets en kan de toestemmingsgraad beïnvloeden (niet gemeten).
- `AppStore.requestNotificationPermission()` (`AppStore.swift:281`) doet na een weigering niets meer. De knop "Meldingen toestaan"
  in Instellingen (`MoreView.swift:161`) lijkt dan stuk. Beter: bij `.denied` naar Instellingen verwijzen.
- De onboardingvraag "Wanneer studeer je meestal?" (`studyMoment`) wordt alleen gebruikt om een datum voor te stellen. Er bestaat
  geen opt-in herinnering op dat moment, terwijl de gebruiker dat net heeft verteld. Er zijn ook geen meldingen voor
  teruggekeerde of weggevallen gebruikers. Dat past bij de privacy-aanpak, maar het is een gemiste retentiehaak (voorstel P2).
  Elke herinnering moet opt-in zijn, makkelijk uit te zetten en nooit schuld of angst gebruiken.

## 4. Outstudy Plus: paywall, StoreKit 2 en pricing

### 4.1 Paywallmomenten (opdracht 8, 9)

Er zijn **4 momenten** (`PaywallMoment`, `PlusConfig.swift:122-133`) en één paywall-view (`PaywallView.swift`):

| Moment | Trigger | Soort | Code |
| --- | --- | --- | --- |
| `weeklyOverview` | Kaart "Je eerste week zit erop" bovenaan Inzicht, na ≥7 dagen sinds het eerste blok en ≥3 afgeronde blokken; wegklikken = nooit meer | Proactief, 1x | `InsightsPlusSections.swift:63-90`, `PersonalInsights.firstWeekReached` |
| `lockedInsight` | Tik op vervaagd inzicht, trends of "N oudere blokken" | Door gebruiker | `InsightsPlusSections.swift:19`, `InsightsView.swift:123` |
| `addExam` | Tentamen of doel toevoegen of bewerken in *Profiel > Tentamens en doelen* | Door gebruiker | `ExamViews.swift:37,69,115,132` |
| `settings` | Profiel > Outstudy Plus | Door gebruiker | `PlusMoreSection.swift:38` |

Er is geen paywall in de onboarding en niet na een afgerond blok. Wie Plus heeft ziet nooit een aanbod (`PlusStore.offer`, regel 253).

**Kanttekening bij het proactieve moment:** de kaart zit in Voortgang > Inzicht (twee navigatiestappen diep, `InsightsView.swift:43`).
Een gebruiker die dat scherm niet opent, ziet het proactieve aanbod nooit. Zonder meting weten we niet hoeveel gebruikers daar komen.

### 4.2 Waarde vs. moment, een mismatch in de configuratie

`PlusConfig.swift:64-70`: het weekoverzicht verschijnt na 3 afgeronde blokken, maar persoonlijke inzichten ("beste dagdeel, sterkste dag")
hebben `insightMinCompleted = 10` blokken verspreid over `insightMinDays = 5` dagen nodig. De kaart zegt: "Met Plus zie je
wanneer jij het best studeert." Op dat moment toont het inzicht zelf nog "Nog N blokken, dan ziet Outstudy wanneer jij het best
studeert" (`PersonalInsightsCard`, `InsightsPlusSections.swift:99-110`). `docs/plus.md:61-62` noemt dit zelf als A/B-test 5 ("na 10 blokken").

Risico: een aankoop op basis van een belofte die pas weken later zichtbaar wordt → slechte trial-to-paid en meer terugbetalingen.
Opties: (a) zet de drempel op de inzichtdrempel, (b) verander de tekst naar wat dan wel direct bestaat (tentamenplan, doelen per vak),
(c) test beide met meting. Aanbeveling: (b) nu, (c) zodra meting bestaat.

### 4.3 Aankoopflow, proef, herstel, status, opzeggen (opdracht 10-15)

Alles staat in `Plus/PlusStore.swift` (StoreKit 2, geen eigen server).

| Onderdeel | Hoe het werkt | Bewijs | Oordeel |
| --- | --- | --- | --- |
| Producten laden | `Product.products(for:)` voor de gekozen variant en de terugval (variant A) | regel 85-110 | Goed: onbestaand B-product valt terug op A |
| Kopen | `product.purchase()`, alleen `.verified`, `transaction.finish()`, dan `refreshEntitlements()` | regel 119-155 | Goed; `pending` en `userCancelled` afgehandeld |
| Proef | Alleen als `isEligibleForIntroOffer` en `paymentMode == .freeTrial`; datum eerste afschrijving uit looptijd | regel 106, `PaywallText.swift:49-58, 93-103` | Goed |
| Herinnering einde proef | Lokale melding 2 dagen ervoor, na toestemming gevraagd direct na de aankoop | regel 136-139, 223-245 | **Bug-risico, zie hieronder** |
| Herstel | `AppStore.sync()` dan `refreshEntitlements()`; knop op paywall en in Profiel | regel 158-172 | Goed |
| Status | `Transaction.currentEntitlements`, `revocationDate == nil`, `expirationDate` niet verstreken; cache in `UserDefaults` voor snelle start | regel 176-215 | Zie grace period |
| Verlenging/opzeggen | `willAutoRenew` uit `renewalInfo`; Profiel toont "Verlengt op…" of "Loopt af op… Je hebt opgezegd"; `manageSubscriptionsSheet` | `PlusMoreSection.swift` | Goed, eerlijk |
| Code inwisselen | `offerCodeRedemption` | `PaywallView.swift:84, 248` | Goed, bruikbaar voor studentenacties |
| Updates | `Transaction.updates` luistert vanaf `init` | regel 47-54 | Goed |

Bevindingen:
1. **Herinnering wordt gewist als producten niet laden.** `scheduleTrialReminder()` verwijdert eerst de bestaande melding
   (`PlusStore.swift:225`) en stopt dan als `products` leeg is (`guard … product = activeTransaction.flatMap { products… }`,
   regel 226-228). Bij een start zonder internet kan `loadProducts()` mislukken (`FocusApp.swift:47`), `refreshEntitlements()` draait
   daarna toch (regel 48) en de bestaande herinnering verdwijnt. De paywall belooft de herinnering expliciet
   (`PaywallText.finePrint`). Oplossing: pas wissen als er een nieuwe wordt gepland, en het product desnoods zelf ophalen zoals
   `refreshEntitlements` al doet voor `willAutoRenew` (regel 196-199).
2. **Billing grace period.** `docs/plus.md:105-106` zegt "De app telt een abonnement in respijt als actief." De code slaat een
   transactie over als `expirationDate < Date()` (`PlusStore.swift:182`). Bij een betalingsprobleem kan de verlooptijd van de
   laatste transactie in het verleden liggen terwijl de respijt loopt. Apple's documentatie zegt dat de app tijdens de respijtperiode volledige service moet blijven bieden; in een
   [Apple Developer Forums-draad](https://developer.apple.com/forums/thread/697369) blijft onduidelijk of
   `Transaction.currentEntitlements` zulke abonnementen nog geeft, en de aanbeveling is de abonnementsstatus
   (`Product.SubscriptionInfo.Status`, `.inGracePeriod`) te controleren in plaats van alleen de datum. Dit is dus **te verifiëren in
   Sandbox** voordat de code wordt aangepast.
3. **Volgorde bij het opstarten.** `FocusApp.swift:46-49` wacht op `loadProducts()` (netwerk) voordat `refreshEntitlements()`
   (lokaal) draait. Gevolg: een opgezegd of terugbetaald abonnement wordt trager verwerkt als het netwerk traag is. De gecachte
   `isPlus` vangt de start op, dus alleen een vertraging. Dit kan pas veilig worden omgedraaid als bevinding 1 is opgelost
   (de herinnering heeft de producten nodig).
4. `trialEligible` wordt bij het laden eenmalig bepaald (`regel 106`) en `loadProducts` slaat opnieuw laden over als alles geladen is
   (regel 91). Wie in dezelfde sessie een proef start en opnieuw de paywall opent, ziet nog het oude aanbod. Zeldzaam; laag.
5. Offline-cache `plus.active` is een boolean zonder einddatum (`regel 42, 193`). Prima zolang `refreshEntitlements` bij elke start
   draait, wat zo is.

### 4.4 Is Plus aantrekkelijk genoeg? (opdracht 19)

Eerlijk oordeel per functie, **zonder data** (aannames zijn hypotheses):

| Plus-functie | Directe waarde? | Zichtbaar voor een nieuwe gebruiker vanaf | Oordeel |
| --- | --- | --- | --- |
| Tentamenmodus (aftelling, uren-doel, plan per vak, kaart op Vandaag) | Ja, meteen | Direct na een tentamen toevoegen | Waarschijnlijk de sterkste kaart (hypothese): sluit aan op een concreet studentenmoment |
| Doelen per vak per week | Ja | Direct | Goed, maar gebruikt het veld *vak*, dat optioneel is bij Meer opties |
| Persoonlijke inzichten (beste dagdeel, sterkste dag) | Nee, vergt data | 10 blokken over 5 dagen | Mooi maar laat; twee dagdelen met ≥3 blokken nodig |
| Trends (12 weken) | Nee | Minstens 2 weken | Laat |
| Volledige geschiedenis | Nee, pas na 28 dagen | Week 5+ | Zwakke koop-trigger voor nieuwe gebruikers |
| Slaap × focus (Health) | Nee | Health koppelen en veel data | Nichefunctie; niet in de paywallbullets |

Kritische kanttekeningen:
- **"Analyse achteraf" als betaalde laag is een zwakker koopmotief dan "help me nu".** Dit is een product-hypothese, geen feit; de
  eerste 4 weken met echte gebruikers moeten het laten zien (sectie 12).
- **De proef is 14 dagen, maar het meeste Plus-waarde-moment komt later.** Wie in de proef geen 10 blokken haalt, ziet vrijwel
  niets van Plus behalve de tentamenmodus. Zie ook 4.6 (experimenten).
- **De paywallkop is voor 3 van de 4 momenten gelijk** ("Haal meer uit je studie-uren"; alleen `addExam` verschilt,
  `PaywallView.swift:93-101`). Eén kop voor "ik tikte op een vervaagd inzicht", "mijn eerste week" en "instellingen" is een gemiste
  kans op relevantie.
- **Paradox rond tentamens.** Op Vandaag verwijst de app na de onboarding naar *Plannen* ("Tentamen op komst", `HomeView.swift:85-92`),
  waar tentamens gratis zijn toe te voegen (`PlanView.swift:36-46`, `PlanExamEditor`). Het Plus-moment `addExam` zit alleen in
  *Profiel > Tentamens en doelen*. Dus de gebruiker die net een tentamen toevoegde, is precies op het moment van grootste
  behoefte, maar krijgt geen route naar het tentamenplan. `docs/plus.md:27` beweert het tegenovergestelde ("Tentamen of doel
  toevoegen zonder Plus" geeft de paywall). Eén rustige, wegklikbare kaart na het toevoegen van een tentamen in Plannen ("Maak een
  plan per vak met Plus") is relevanter dan het weekoverzicht. Ethisch: gebruiker-geïnitieerd en eerlijk.

### 4.5 Pricing, varianten en wat ontbreekt (opdracht 13, 20)

- **Variant toewijzing:** een willekeurig getal per installatie in `UserDefaults` (`PlusConfig.swift:98-107`), variant A gewicht 100,
  B gewicht 0. Dit is privacyvriendelijk, maar: (a) bij herinstalleren wordt opnieuw geloot, dus dezelfde persoon kan twee prijzen zien;
  (b) **de gekozen variant wordt nergens vastgelegd of gemeten**; (c) het B-product bestaat nog niet in App Store Connect
  (volgens `docs/plus.md:92` nog "later"); (d) met weinig gebruikers is een gelijktijdige A/B-test statistisch zwak.
  Geloofwaardig alternatief: prijs per cohort of per onderwijsperiode wisselen en vergelijken (zoals `docs/plus.md:65` zelf noemt).
  Een sample-size berekening hoort bij de measurement-thread; hier alleen: reken die vooraf uit met de eerste echte
  conversie als basis.
- **Prijsanker:** jaar 48% voordeliger dan 12 × maand, bij variant B (€34,99 jaar) slechts 27%
  (berekening uit `PaywallText.savingsPercent`: 1 − 34,99/47,88). De paywall verbergt het percentage onder 5%
  (`PaywallView.swift:296-300`), dus B toont het wel. Geen probleem, wel een argument om bij B ook het maandbedrag te testen.
- **Ontbreekt:** geen introductieaanbod voor maand, geen winback-aanbod (`winbackOffers: []` in het StoreKit-bestand), geen
  seizoens- of semesterproduct, geen lifetime (bewust later, `PlusConfig.swift:110`), Family Sharing uit (bewust). Een semester- of
  tentamenperiodepas is een product-idee voor de plus-growth-thread, niet nu bouwen.
- **Links in de paywall:** `Link("Voorwaarden", destination: AppLinks.terms)` en privacy
  (`PaywallView.swift:250-252`, `Domain/AppLinks.swift:8-10`) wijzen naar `https://alessio2005.github.io/focus-ios/…`.
  GitHub zegt dat de repository `Alessio2005/Outstudy` heet en als homepage `https://alessio2005.github.io/Outstudy/` heeft. Dezelfde `focus-ios`-URL staat in
  `docs/plus.md:112`, `docs/app-store-metadata.md:138-139`, `docs/app-store-compliance.md:292,297`, `docs/privacy/app-privacy-labels.md:36`
  en `docs/app-store-privacy.md:36`. GitHub Pages-URL's volgen de repositorynaam; na een hernoeming werkt het oude pad
  doorgaans niet meer. Eerst controleren, dan **in één keer** overal rechtzetten. Zonder werkende privacy- en voorwaardenlink
  is dit een afkeurrisico (3.1.2 en 5.1.1).
- **Voorwaarden:** `docs/voorwaarden.md` bevat geen woord over abonnement, proef, verlenging of terugbetaling (grep op
  *abonnement/proef/Plus*: geen treffers). `docs/plus.md:114-115` zet dat zelf als te-doen vóór indienen.
- **StoreKit-testbestand** heeft alleen nl en en_US als lokalisatie (`StoreKit/Outstudy.storekit`); `docs/plus.md:95-103` noemt 8 talen voor
  App Store Connect. Dat is voor lokaal testen prima, maar de 8 talen moeten in App Store Connect nog worden ingevoerd (thread 5).
- **Review-informatie:** `docs/review-notes.md` noemt Plus, de paywall of de producten niet. Apple beoordeelt de eerste
  abonnementen samen met de app-versie; de notitie uit `docs/plus.md:107-109` moet erin, en een screenshot van de paywall voor de review
  (de CI maakt die: scherm `paywall` in `ios-build.yml`). Let op: een paywall-screenshot met prijs mag **niet** als store-screenshot
  (`docs/app-store-compliance.md:285`, 2.3.14).

### 4.6 Is de bestaande paywallstrategie optimaal? (kritisch)

Sterk: geen betaalmuur in onboarding, eerlijke prijsregel, geen dark patterns, jaar voorgeselecteerd met echte vergelijking.
Onzeker, met voorgestelde experimenten (alleen mogelijk na meting, sectie 5):

| Vraag | Huidig | Experiment (hypothese, niet bewezen) |
| --- | --- | --- |
| Is "na het eerste weekoverzicht" het beste proactieve moment? | 3 blokken + 7 dagen, in Inzicht | Vergelijk met "na 10 blokken" (A/B-test 5 staat al in `docs/plus.md`) en met een moment na het eerste tentamen |
| Is 14 dagen proef de juiste lengte? | 14 dagen, in App Store Connect per product | 7 vs 14 (A/B-test 4); koppel aan de datum waarop inzichten pas beschikbaar worden |
| Is jaar voorgeselecteerd het beste? | Ja | Jaar versus maand-eerst bij studenten die later in het semester komen |
| Is de paywallkop relevant? | 1 kop voor 3 momenten | Moment-specifieke kop en volgorde van voordelen (nu alleen bij `addExam`) |
| Prijsniveau | €24,99 / €3,99, B €34,99 | Cohortvergelijking, niet eerder dan na de eerste conversiecijfers |

## 5. Meting en data (opdracht 17 deels, 20)

- Er bestaat een **lokale funnel** (`Domain/Funnel.swift`, scherm *Eerste stappen*, deelbare anonieme JSON). `docs/plus.md:65` zegt
  "er is nog geen meting in de app": dat is verouderd voor onboarding/blokken, maar **wel waar voor paywall en abonnement**.
- Mist: `paywallShown(moment)`, `paywallDismissed`, `trialStarted`, `purchased(plan)`, `restored`, `variantId`, het verste
  onboardingscherm, en D30 in het scherm (de samenvatting heeft `returnedDay30`, `Funnel.swift:116, 133`; `FunnelView` toont alleen D1 en D7).
- Deelmechanisme is handmatig (ShareLink van JSON, `FunnelView.swift:47`): geschikt voor de testgroep van ~100 studenten uit de
  strategie, niet voor schaal.
- Zonder SDK's blijft het privacylabel *Data Not Collected* (`docs/app-store-privacy.md`). Elke vorm van server-analytics
  verandert labels en toestemming; dat is een beslissing voor Alessio (thread 4), niet voor deze audit.
- App Store Connect levert zonder code wel zichtbaarheid (impressies, productpaginaweergaven, downloads, abonnementsrapporten).
  Die data bestaat pas ná publicatie en is nu er niet.

## 6. Screenshots en App Store-metadata (opdracht 17, 18)

**Screenshots genereren (`ios-build.yml`, job `screenshots`)**
- Alleen bij handmatig starten; start `-demoScreen <naam>` voor 15 schermen op **één** gekozen iPhone-simulator, in 5 sets
  (`nl` licht, `nl` donker, `en`, `de`, `pseudo`), zes seconden wachten, `simctl io screenshot` (`ios-build.yml:98-191`). Resultaat gaat naar de branch `design-screenshots`.
- Bedoeld voor ontwerpcontrole, **niet voor de store**: geen bijschriften, geen kaders, geen gegarandeerde verplichte
  schermformaten, geen fr/es/it/pt-BR/tr, en het blokkeerscherm (de kern van het product) en Dynamic Island zijn niet te
  fotograferen met `simctl` (de Schermtijd-extensie draait niet in de simulator; README:127). De widget en Live Activity hebben
  alleen een nagebootst scherm (`WidgetPreviewScreen`).
- De `paywall`-opname bevat prijzen; goed voor App Review, niet voor de store (2.3.14).
- Marketingscreenshots en volgorde horen bij thread 2.

**Metadata (`docs/app-store-metadata.md`, `docs/localization.md`)**
- Zegt dat de app alleen Nederlands is en adviseert in de Engelse beschrijving "Note: the app is in Dutch" (regel 37, 98). De app heeft
  `CFBundleLocalizations: [nl, en, de, fr, es, it, pt-BR, tr]` (`project.yml`) en volledige vertalingen. Dit advies zou Engelstalige
  gebruikers wegjagen en 7 storefront-talen onbenut laten.
- Beschrijving belooft "laat je plant groeien", "houd je reeks vast" en "thema's vrijspelen" (regel 66, 113, 145). In de code zijn
  planten en munten geschrapt (commits `18fc56e`, `f5bb695`, `ProgressScreen.swift:4`) en er is één vast thema (`AppStore.swift:98`). Een
  streak bestaat nog als ranglijstwaarde. Dit raakt App Review 2.3.1 en het doc zelf zegt "noem niets wat er niet in zit" (regel 145).
- Dezelfde twee docs spreken elkaar tegen: subtitel *Studeer zonder afleiding* (metadata) tegenover *Studeer meer dan je vrienden*
  (`localization.md:92`), trefwoorden verschillen, en naam `Outstudy` tegenover `Outstudy: Focus vs Friends` (`localization.md:87`).
  Welke positionering geldt (focus of ranglijst) is een productbeslissing, zie sectie 12.
- Niet genoemd in de teksten: Plus en de in-app-aankoopinformatie (`docs/plus.md:110-112`), tentamens, Samen-groepjes, widget, Live Activity,
  Siri-opdracht, Apple Health. De "Nieuw in deze versie" gaat nog over "vrienden en ranglijst".
- Geen volledige beschrijvingen voor de 7 andere talen, alleen één openingsregel per taal (`localization.md:101-110`).

## 7. Lokalisatie (opdracht van sectie 3: "controleer of alles volledig gelokaliseerd is")

Gemeten met een script over `Sources/Shared/Localizable.xcstrings` en `Sources/FocusApp/InfoPlist.xcstrings`:

| Controle | Resultaat |
| --- | --- |
| Bronsleutels (nl) | 1126 in `Localizable.xcstrings`, 2 in `InfoPlist.xcstrings` |
| Talen per sleutel (nl, en, de, fr, es, it, pt-BR, tr) | **Geen** ontbrekende of lege vertalingen, geen sleutels met status anders dan *translated*, geen *stale* |
| Meervoudsvormen | 19 sleutels met plural-variaties |
| Gelijk aan de Nederlandse sleutel (>12 tekens) | Alleen merk- en eigennamen (`Outstudy Plus`, `Saxion Deventer, Design Challenge`, `Level %lld: %@`, `Focus: %lld min`) |
| Siri-zinnen | 8 `AppShortcuts.strings` aanwezig |
| Schermafdrukken | Alleen nl, en, de (+ pseudo) in CI |
| App Store-teksten | Alleen ondertitel en trefwoorden voor 8 talen in `docs/localization.md:90-99`; volledige beschrijvingen ontbreken |

Kanttekeningen:
- **Kwaliteit niet beoordeeld.** Voor conversiekritische tekst (onboarding, paywall, store) is een controle door een moedertaalspreker
  aan te raden. Voorbeeld ter beoordeling: de Engelse knop `Try %lld Days Free` (Title Case) naast zinnen in sentence case.
- De waarschuwing in het doc ("iOS-systeemschermen blijven in de iPhone-taal") geldt ook voor de Schermtijd-prompt, de belangrijkste
  conversiestap in de onboarding.
- Een nieuwe tekst eist 8 vertalingen, anders falen `LocalizationTests`; elke voorgestelde tekstwijziging hieronder kost dus 8 regels
  (script `scripts/l10n_add.py` en JSON in `scripts/l10n/` bestaan daarvoor).
- Ik kon `LocalizationTests` niet draaien (geen macOS).

## 8. Documentatie tegenover code (opdracht: tegenstrijdigheden)

| # | Document | Zegt | Code/werkelijkheid | Gevolg |
| --- | --- | --- | --- | --- |
| 1 | `docs/plus.md:65` | "Er is nog geen meting in de app" | `Domain/Funnel.swift`, `FunnelView` bestaan; paywall/aankoop wordt wel niet gemeten | Verouderd, verwarrend |
| 2 | `docs/plus.md:27` | Tentamen toevoegen zonder Plus geeft de paywall | In *Plannen* gratis (`PlanView.swift:44-46`); paywall alleen in Profiel > Tentamens (`ExamViews.swift`) | Product- en docsonduidelijkheid, zie 4.4 |
| 3 | `docs/plus.md:105-106` | App telt respijtperiode als actief | `PlusStore.swift:182` slaat verlopen datum over | Mogelijk fout, te verifiëren |
| 4 | `docs/plus.md:112`, `AppLinks.swift` | URL-pad `…/focus-ios/…` | Repository heet `Outstudy`, homepage `…/Outstudy/` | Mogelijk kapotte links |
| 5 | `docs/plus.md:114-115` | Voorwaarden krijgen een abonnementsartikel | `docs/voorwaarden.md` heeft dat niet | Afkeurrisico 3.1.2 |
| 6 | `docs/review-notes.md:34` | Blok van 1 minuut instelbaar | Minimum 15 minuten (`StartSessionView.swift:130`) | Reviewer kan niet snel testen |
| 7 | `docs/review-notes.md:40` | "Beloningen > Vrienden" of "Meer > Vrienden en ranglijst" | Vier tabs; vrienden zitten in tab *Samen* (`RootView.swift:134`) | Reviewer vindt de functie niet |
| 8 | `docs/review-notes.md` | Geen woord over Plus | Abonnement bestaat | Review van IAP mist context |
| 9 | `docs/review-notes.md:79`, `docs/productie-fase1.md:36` | Release verbergt vrienden als `FOCUSBLOK_API_BASE_URL` leeg is | Variabele heet nu `FOCUSBLOK_SUPABASE_URL` en is in `project.yml` ingevuld; Samen is dus live in Release | Verouderd, en bevestigt dat de backend moet draaien tijdens review |
| 10 | `docs/app-store-metadata.md:37` | App is alleen Nederlands | 8 talen | Zie 6 |
| 11 | `docs/app-store-metadata.md:66,113,145` | Plant, reeks, thema's | Geschrapt | 2.3.1 |
| 12 | `docs/app-store-metadata.md` vs `docs/localization.md` | Andere subtitel, naam en trefwoorden | | Eén bron kiezen |
| 13 | `README.md:122-123`, `docs/app-store-privacy.md:1-4` | Privacy-doc beschrijft nog "geen account, geen netwerkverkeer" (README erkent dit zelf) | Accounts en Supabase staan in Release aan | Moet vóór release opnieuw; Part 2 verwijst naar `docs/privacy/` |
| 14 | `docs/design.md` | Profiel noemt "Beloningen" als item | Het scherm is *Voortgang* | Klein |
| 15 | `HomeView.swift:184` | "25 minuten is genoeg" vast | Voorkeur kan 15 tot 90 zijn | Klein |

`DocsTests.swift` bewaakt README en design (vier tabs, geen "Meer >"), niet metadata, review-notes of plus.md; uitbreiden met enkele
zekerheden (bijv. `focus-ios` mag niet in `AppLinks`) is goedkoop.

## 9. Overige technische beperkingen die conversie raken (opdracht 20)

- **Alleen werkend op een echt toestel** voor de kernfunctie (Schermtijd werkt niet in de simulator, README:127). Dat maakt
  demovideo's en screenshots van het blokkeerscherm handwerk.
- **Family Controls-entitlement** (Distribution) voor alle bundle-ID's moet goedgekeurd zijn voor de eerste indiening (open).
- **Samen eist een account** vanaf 16 jaar en draait op Supabase; Free-projecten pauzeren na 7 dagen zonder verkeer
  (`docs/review-notes.md:20`). Voor de review en na lancering de backend actief houden.
- **iOS 16 als minimum** (`project.yml`). Prima voor bereik; geen actie.
- **StoreKit-tests in CI ontbreken** (`SKTestSession` werkt niet op de runners, `docs/plus.md:74-76`). Kopen, herstellen en grace period
  moeten handmatig in Sandbox. Daarom is elke aanpassing aan `PlusStore` extra riskant; houd wijzigingen klein en test in TestFlight.
- **Build voor TestFlight** loopt via `ios-iphone.yml` met `CURRENT_PROJECT_VERSION = run_number`; `MARKETING_VERSION` blijft handmatig.

## 10. Wat het proces goed doet, ter waarschuwing (niet "optimaliseren" zonder reden)

- Pauzetegoed en rustdagen die meetellen, zonder streak-straf. Dit lijkt een bewuste, gezonde keuze (`Rewards.swift`, README).
- XP stopt boven 6 uur per dag. Gedragsdoel: geen overstudeer-gedrag aanmoedigen.
- Taak niet in meldingen en op het blokkeerscherm, standaard.
Dit zijn onderscheidende kwaliteiten voor studenten en ouders; groei-ideeën die dit ondergraven (schuldgevoel, streak-angst, nep-schaarste) zijn
uitgesloten.

## 11. Prioritering (sectie 13)

**Methode.** Er zijn geen conversiecijfers, dus **RICE kan nog niet** (Reach en Impact zijn niet te onderbouwen). Ik gebruik ICE
(Impact, Confidence, Ease, elk 1 tot 10; score = I × C × E / 10 afgerond) met als expliciete aanname dat I en C **schattingen van
dit team zijn, geen metingen**. Herbereken met RICE zodra de eerste 4 weken data bestaan. P0 = vóór indienen of blokkeert meting/risico;
P1 = eerste groeiversie; P2 = daarna of vereist een productbeslissing.

| ID | Maatregel | Type | I | C | E | ICE | Prio | Bewijs |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| L-1 | In-app en docs-URL's (Voorwaarden, Privacy, Support) controleren en rechtzetten; publiceren via GitHub Pages | Code (één bestand) + Alessio | 9 | 8 | 9 | 65 | **P0** | 4.5 |
| L-2 | Abonnementsartikel in `docs/voorwaarden.md` (prijs, proef, verlenging, opzeggen, terugbetaling via Apple) | Docs | 8 | 9 | 9 | 65 | **P0** | 4.5 |
| L-3 | Review-notes herschrijven: 15 min i.p.v. 1 min, tab *Samen*, Plus/IAP-notitie en paywall-screenshot | Docs | 8 | 9 | 9 | 65 | **P0** | 8 |
| L-4 | Store-metadata rechtzetten: 8 talen, geen plant/reeks/thema's, Plus-disclosure, één subtitel | Docs (thread 2) | 9 | 9 | 7 | 57 | **P0** | 6 |
| M-1 | Lokale funnel uitbreiden: paywallShown(moment, variant), trialStarted, purchased, restored, verste onboardingscherm, D30 in het scherm; samenvatting schema 2 | Code + tests | 9 | 8 | 6 | 43 | **P0** | 5 |
| B-1 | Herinnering einde proef niet wissen als producten niet laden; product zelf ophalen | Code | 6 | 9 | 7 | 38 | **P0** | 4.3.1 |
| A-1 | Eerste onboardingblok maximaal 25 minuten (of experimenteel 15) voor iedereen; kaartteksten op Vandaag volgen de echte duur | Code + 8 talen | 8 | 6 | 8 | 38 | **P1** | 3.3 |
| P-1 | Weekoverzichtkaart: belofte afstemmen op wat er is (tentamenplan/doelen) of drempel naar 10 blokken | Config/tekst | 7 | 7 | 8 | 39 | **P1** | 4.2 |
| N-1 | Weigering van Schermtijd en meldingen: mensentaal en knop naar iOS-instellingen; meldingenuitleg vóór het systeemverzoek | Code + 8 talen | 7 | 7 | 8 | 39 | **P1** | 3.2, 3.5 |
| P-2 | Moment-specifieke paywallkop en voordeelvolgorde voor `weeklyOverview`, `lockedInsight`, `settings` | Code + 8 talen | 6 | 6 | 8 | 29 | **P1** | 4.4 |
| B-2 | Grace period: status controleren (`.inGracePeriod`) naast datum, alleen na Sandbox-test | Code | 5 | 5 | 6 | 15 | **P1** | 4.3.2 |
| R-1 | `requestReview` na een positief moment (bijv. eerste weekdoel gehaald), systeemlimiet respecteren | Code | 6 | 7 | 8 | 34 | **P1** | 3.3 |
| T-1 | Tests voor `AppLinks` (geen `focus-ios`), docs-claims uitbreiden in `DocsTests` | Tests | 4 | 8 | 9 | 29 | **P1** | 8 |
| X-1 | Kaart "Maak een plan met Plus" na het toevoegen van een tentamen in Plannen (wegklikbaar, 1x) | Code + 8 talen | 7 | 5 | 6 | 21 | **P2** | 4.4 |
| X-2 | Opt-in dagelijkse studieherinnering op `studyMoment`, makkelijk uit | Code + privacytekst | 6 | 5 | 5 | 15 | **P2** | 3.5 |
| X-3 | Uitnodiging via universele link of App Store-link voor mensen zonder app | Code + domein (post-launch) | 7 | 5 | 3 | 11 | **P2** | 3.3 |
| X-4 | Semester- of tentamenperiodepas als product | Product (thread 3) | 6 | 3 | 4 | 7 | **P2** | 4.5 |
| X-5 | Prijstest (variant B) pas na meting; cohortvergelijking | Experiment (thread 3, 4) | 6 | 4 | 5 | 12 | **P2** | 4.5 |

Wat ik bewust **niet** adviseer: schaarste of aftelklokken op de paywall, een betaalmuur in de onboarding, een dagelijkse
streak-herinnering met schuldtaal, of server-analytics zonder toestemming en labelwijziging.

### Aanbevolen volgorde voor de implementatie-thread (veilig, klein, per PR)

Alles in één branch per onderwerp, nooit direct naar `main`. Elke tekstwijziging eist 8 vertalingen en groene `LocalizationTests`.

1. **URL's rechtzetten** (L-1) pas nadat Alessio de juiste GitHub Pages-URL bevestigt; alleen `AppLinks.swift` en de docs met de oude URL. Plus een test.
2. **Funnel uitbreiden** (M-1) in `Domain/Funnel.swift`, `Views/FunnelView.swift`, `PlusStore`/`PaywallView` (alleen `markShown`-punten en `purchase`), met tests in `FocusTests`. Alles lokaal; geen netwerk; privacylabel blijft gelijk.
3. **Herinnering einde proef** (B-1): `scheduleTrialReminder` pas wissen wanneer een nieuwe wordt gepland of wanneer geen proef meer loopt; product ophalen als `products` leeg is. Splits de beslislogica in een pure functie zodat die testbaar is (kopen zelf is niet te testen in CI).
4. **Eerste blok** (A-1) en bijbehorende tekst (`OnboardingFlow.firstBlockMinutes`, `HomeView:184`) met tests in `OnboardingTests`.
5. **Foutafhandeling Schermtijd en meldingen** (N-1): `ScreenTimeManager.requestAuthorization`, `MoreView`, uitlegtekst; handmatig testen op toestel.
6. **Paywall-kop per moment** (P-2) en **belofte weekoverzicht** (P-1).
7. **Grace period** (B-2) pas na Sandbox-test; **review prompt** (R-1) vlak voor/na de eerste release.

Docs-wijzigingen (L-2, L-3, L-4 en de rest van sectie 8) horen bij de threads die die bestanden bezitten (ASO, Plus, ASC) of in een aparte docs-PR.

## 12. Ontbrekende data en open vragen voor Alessio

**Cijfers die ontbreken (geen enkele is verzonnen):** impressies, productpaginaweergaven, downloads, conversie pagina → download,
onboarding-afhaak per scherm, activatie (eerste blok binnen 24 uur), D1/D7/D30, paywallweergaven per moment, proefstarts,
trial-to-paid, maand versus jaar, terugbetalingen, opzegredenen, churn. Er is ook geen vergelijkingsmarkt (concurrenten, prijzen) in
de repository; die hoort bij thread 2 en 3.

**Vragen** (de eerste vier blokkeren een correcte indiening):
1. Is de GitHub Pages-site gepubliceerd en op welk pad? Staat `https://alessio2005.github.io/Outstudy/privacy` live (en het `focus-ios`-pad niet)?
2. Is het Family Controls *Distribution*-entitlement goedgekeurd voor `nl.focusapp.focus` en de drie extensies?
3. Bestaan de abonnementsproducten en de groep al in App Store Connect, met welke prijs, proef en prijzen per land? Is de overeenkomst *Betaalde apps* actief?
4. Welke positionering geldt in de store: *focus zonder afleiding* of *studeer meer dan je vrienden*? De docs noemen beide.
5. Mag de eerste onboardingblokduur worden begrensd (A-1), of wil je dat eerst als experiment?
6. Is een kleine, opt-in, anonieme server-analytics voor paywall en aankoop bespreekbaar, of blijft alles op het toestel?
7. Wie beoordeelt de vertalingen in taalkwaliteit (conversiekritische schermen)?

## Bijlage: gelezen bestanden (kern)

`README.md`, `docs/plus.md`, `docs/app-store-metadata.md`, `docs/localization.md`, `docs/app-store-privacy.md`,
`docs/app-store-compliance.md` (relevante delen), `docs/review-notes.md`, `docs/design.md`, `docs/voorwaarden.md`, `docs/productie-fase1.md`,
`project.yml`, `StoreKit/Outstudy.storekit`, `.github/workflows/ios-build.yml`, `ios-iphone.yml`,
`Sources/FocusApp/Plus/*`, `Views/OnboardingView.swift`, `RootView.swift`, `HomeView.swift`, `StartSessionView.swift`,
`ActiveSessionView.swift`, `BlockingView.swift`, `MoreView.swift`, `PlanView.swift`, `InsightsView.swift`, `Domain/OnboardingFlow.swift`,
`NextStep.swift`, `Funnel.swift`, `AppLinks.swift`, `Store/AppStore.swift`, `ScreenTimeManager.swift`, `Sources/Shared/Localizable.xcstrings`,
`Sources/ShieldConfiguration/*`, `Tests/FocusTests/PlusTests.swift`, `DocsTests.swift`.

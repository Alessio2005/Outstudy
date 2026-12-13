# Outstudy Plus

*Nagelopen tegen de code op `main` op 12 december 2026. Dit document beschrijft de **bedoelde** regels en wat de **code** nu doet. Het bewijst niet wat er in App Store
Connect (ASC) staat.*

Abonnement dat draait om inzicht en planning (strategie § 10, 11 en fase 3). **Blokkeren blijft altijd gratis**
(App Review 4.10): focusblokken, blokkade, strikte modus, pauzetegoed, parkeerlijst, blokkeerlijsten, vaste tijden,
limieten, weekoverzicht van 7 dagen, vrienden en ranglijst. Niets daarvan vraagt Plus.

## Wat Plus geeft

| Functie | Gratis | Plus | Waar in de app |
| --- | --- | --- | --- |
| Tentamen toevoegen en wijzigen (vak en datum, aftelling, weekraster) | ✓ | ✓ | Plannen; Profiel > Tentamens en doelen |
| Eigen uren-doel per tentamen (standaard 20 uur) | – | ✓ | Profiel > Tentamens en doelen |
| Kaart "Tentamens" op Vandaag met wat vandaag nog moet | – | ✓ | Vandaag |
| Doelen per vak per week (toevoegen en wijzigen) | – | ✓ | Profiel > Tentamens en doelen; Inzicht |
| Persoonlijke inzichten: beste dagdeel, sterkste dag | vervaagd (eigen data) | ✓ | Inzicht |
| Trends: minuten per week (12 weken), verschil met de 4 weken ervoor | vervaagd (eigen data) | ✓ | Inzicht |
| Geschiedenis | laatste 28 dagen | alles, per maand | Inzicht > Alle blokken |
| Slaap × focus | – | ✓ (alleen als Apple Health is gekoppeld; op het toestel berekend, niet bewaard) | – |

Oudere blokken, tentamens en doelen blijven altijd bewaard en zitten altijd in de export, ook zonder Plus. Verloopt
Plus, dan blijft alles staan en zichtbaar; verwijderen kan altijd. Alleen een eigen uren-doel kiezen, doelen per vak
toevoegen of wijzigen en de kaart op Vandaag vragen weer Plus.

### Eén bron voor gratis versus Plus

`Sources/FocusApp/Plus/PlusAccess.swift` (`PlusFeature`, `PlusAccess.allows`) is de enige tabel. Schermen en opslag
vragen er allebei naar: `StudyPlanStore.save(_:hasPlus:)` dwingt de regel ook af als een scherm hem vergeet. Zonder Plus
krijgt een nieuw tentamen het standaarddoel (20 uur), houdt een bestaand tentamen zijn doel, en doet een doel per vak
niets (`.requiresPlus`). De tabel staat in `PlusAccessTests`, het gedrag van de opslag in `StudyPlanGatingTests`.

Productkeuze (verifieer dit in App Store Connect-teksten en screenshots): een tentamen met aftelling is gratis, omdat
Plannen dat al zo toonde en de code het standaarddoel "tentamenmodus (Plus)" noemt. Wil je ook het toevoegen achter Plus,
zet dan `.examCountdown` op `requiresPlus` in `PlusAccess.swift` en laat `PlanView` de betaalmuur openen.

### Eén bron voor "heeft deze gebruiker Plus?"

`PlusStore.isPlus`, gevoed door `Transaction.currentEntitlements` (alleen door Apple geverifieerd, alleen onze
product-id's, niet ingetrokken). Een verlopen transactie telt alleen mee in de respijtperiode
(`PlusEntitlement.grants`). Bij het starten worden eerst de rechten gelezen en daarna pas de prijzen, zodat Plus niet op
het netwerk wacht. `Transaction.updates` (verlenging, opzegging, terugbetaling) ververst de stand direct.

## Wanneer de betaalmuur verschijnt

Nooit in de onboarding. Alleen op deze momenten (strategie § 11):

1. **Eerste weekoverzicht**: na 7 dagen sinds het eerste blok en 3 afgeronde blokken staat bovenaan Inzicht één rustige
   kaart "Je eerste week zit erop" met een knop naar Plus. Wegklikken = verdwijnt voorgoed (één keer per moment).
2. **Eigen uren-doel of doel per vak** kiezen zonder Plus (een tentamen toevoegen is gratis).
3. **Tikken op een vervaagd inzicht**, vervaagde trends of "oudere blokken".
4. Zelf via **Profiel > Outstudy Plus**.

Wie al Plus heeft, krijgt de betaalmuur nooit te zien (HIG: geen nieuw abonnement aanbieden aan een abonnee).

## Ontwerp van de betaalmuur

Volgorde (van boven naar beneden): echte vervaagde grafiek uit de eigen blokken, kop, drie voordelen, twee opties
(Jaar voorgeselecteerd, Maand), kleine tekst, knop, links.

Vertrouwensregels in de code, deels in tests (`PaywallTextTests` in `PlusTests.swift`):

- De **exacte prijs en de datum van de eerste afschrijving** staan in gewone tekst **direct boven de knop**:
  "Gratis tot 24 december 2026. Daarna € 24,99 per jaar, tot je opzegt."
- Prijzen komen altijd uit de App Store (`displayPrice`), nooit uit de code. Zonder geladen prijs geen knop.
- Prijsanker is een echte vergelijking: "€ 2,08 per maand" en "48% voordeliger" (t.o.v. 12 x € 3,99 = € 47,88).
  Geen doorgestreepte "van"-prijs, geen nep-aftelling, geen "nog maar 2 plekken".
- Sluitknop (xmark, VoiceOver "Sluit") altijd linksboven; vegen naar beneden sluit ook.
- Herinnering 2 dagen voor het einde van de proef (lokale melding, 10:00 die dag). De betaalmuur belooft alleen een
  herinnering als meldingen echt aan staan (`TrialReminder.promise`): toegestaan, voorlopig of tijdelijk = belofte;
  nog niet gekozen = "na het starten vragen we of we je een herinnering mogen sturen" (geen belofte, en alleen na een
  aankoop met proef vragen we toestemming); geweigerd = niets. De melding wordt alleen ingepland als iOS hem mag tonen,
  opnieuw gepland bij het starten en als de app weer actief wordt (bijvoorbeeld nadat je meldingen aanzet) en geschrapt
  als je opzegt, het abonnement eindigt of terugbetaald wordt.
- "Opzeggen kan altijd in je Apple-account, ook tijdens de proefperiode." en "Blokkeren blijft altijd gratis."
- Herstel aankopen, Code inwisselen, Voorwaarden en Privacy op het scherm; Apple's eigen bevestigscherm.
- Kopen uitgeschakeld (bijv. Schermtijd-beperking)? Dan een uitleg in plaats van een knop.
- Grootste tekstgroottes: prijsregel en knop staan in de scroll in plaats van zwevend, zodat niets wordt afgedekt.

## Prijzen en A/B-tests

Alles staat in `Sources/FocusApp/Plus/PlusConfig.swift`:

- `variants`: per variant een jaar- en maandproduct met een gewicht. Variant A (24,99 / 3,99) staat op 100,
  variant B (34,99 per jaar, test 7) op 0 tot het product in App Store Connect bestaat.
- Bestaat het product van een variant niet, dan valt de app terug op variant A.
- De variant wordt één keer per installatie gekozen met een willekeurig getal dat alleen op de iPhone staat.
- Momenten en drempels (`weeklyOverviewMinDays`, `weeklyOverviewMinCompleted`, `insightMinCompleted`,
  `freeHistoryDays`) staan er ook, voor test 5 ("na 10 blokken" tegen "eerste weekoverzicht").
- Proefduur (test 4: 7 of 14 dagen) stel je in App Store Connect in bij het product; de app leest die zelf uit.

Meting: de app telt lokaal (`funnel.json`, alleen op de iPhone) hoe vaak een betaalmuur openging per moment,
welk plan werd gekozen en wat de aankoop- en herstelpoging opleverde (zie `docs/meetplan.md`). Dat zijn tellers;
er gaat niets automatisch naar een server. Wat lokaal niet te meten is (terugkerende betalingen, opzeggen,
refunds) lees je in App Store Connect. Een prijsvariant vergelijken kan pas als je weet hoeveel gebruikers de
betaalmuur zagen en wat ze daarna deden; met weinig gebruikers is een voor/na-vergelijking per onderwijsperiode
betrouwbaarder dan een A/B-test.

Wat ASC zelf kan tonen (buiten de app): proefstarts, conversies en verlengingen per product in *App Analytics* en
*Subscriptions*. Dat zijn geaggregeerde cijfers van Apple. Komt er meting naar buiten, dan alleen opt-in, en pas na een
aanpassing van [privacy.md](privacy.md) en het label ([app-store-privacy.md](app-store-privacy.md)). Variant B
(€ 34,99, gewicht 0) blijft uit tot er genoeg gebruikers zijn om te vergelijken.

## Lokaal testen

- `StoreKit/Outstudy.storekit` bevat de drie producten (jaar A met 14 dagen gratis, jaar B, maand) in de
  Nederlandse storefront. Het Xcode-schema gebruikt dit bestand bij Run; je kunt dan kopen zonder App Store Connect.
- In Xcode: Debug > StoreKit > Manage Transactions om aankopen te wissen, proef te laten aflopen of te verlengen.
- `-plusDemo YES` (Debug) doet alsof Plus aan staat; `-plusVariant b` forceert variant B.
- Tests: `PlusTests.swift` (teksten, planner, inzichten, opslag, Plus-regels, herinnering en rechten). Kopen zelf is niet in CI te testen:
  `SKTestSession` werkt niet op de simulators van GitHub Actions (SKInternalErrorDomain Code=3). Test kopen,
  herstellen, opzeggen en het aflopen van de proef dus handmatig in Xcode en daarna in TestFlight (Sandbox).

## Handmatig testen (kan niet in CI)

Met `StoreKit/Outstudy.storekit` in Xcode (Debug > StoreKit > Manage Transactions) en daarna TestFlight met een Sandbox-account:

1. Kopen met proef, kopen zonder proef (maand), annuleren in het Apple-scherm, "Vraag om te kopen" (in behandeling).
2. Herstellen op een tweede toestel of na verwijderen van de app; herstellen zonder abonnement (melding "Geen Plus-abonnement").
3. Proef laten aflopen, opzeggen tijdens de proef (herinnering verdwijnt), terugbetalen/intrekken (Plus gaat uit).
4. Respijtperiode: betaling laten mislukken met Billing Grace Period aan; Plus moet blijven, de datum in Profiel > Outstudy Plus
   toont dan geen "verlengt op" in het verleden.
5. Meldingen per status: toegestaan (belofte staat op de betaalmuur, melding staat in de lijst), nog niet gekozen (tekst
   "na het starten vragen we"), geweigerd (geen herinneringsregel, geen melding). Zet na een proefaankoop meldingen aan in
   iOS-instellingen en open de app: de herinnering wordt dan alsnog gepland.
6. Plus laten aflopen met bestaande tentamens en doelen: alles blijft zichtbaar en zit in de export; een eigen uren-doel
   en doelen per vak wijzigen vragen weer Plus; verwijderen kan altijd; tentamen toevoegen op Plannen blijft gratis.
7. Actieve abonnee: nergens een verkoop-betaalmuur; "Abonnement beheren" werkt.

## Voor Alessio: aanmaken of controleren in App Store Connect

Deze documentatie maakt niets aan en controleert niets in ASC. Volgens de laatst bekende audit (12 december 2026, niet door deze
documentatie gecontroleerd) zijn de abonnementsgroep en de twee producten als **concept** aangemaakt en nog niet ingediend;
bevestig dat zelf. Zijn ze er niet, maak ze dan aan in deze volgorde. **Product-ID's zijn definitief**: een ID kan na verwijderen niet
opnieuw worden gebruikt.

1. **Overeenkomst Betaalde apps** (Business > Agreements): ondertekenen en bank- en belastinggegevens invullen.
   Zonder actieve overeenkomst laden de producten niet, ook niet in TestFlight.
2. **Abonnementsgroep** (App > Monetization > Subscriptions): referentienaam `Outstudy Plus`.
   Groepsweergavenaam per taal: "Outstudy Plus" (alle 8 talen gelijk).
3. **Abonnementen** in die groep. Kies het niveau bewust: bij verschillende niveaus is wisselen van maand naar jaar een upgrade en
   andersom een downgrade; bij gelijke niveaus gelden andere regels. (Het bedoelde ontwerp was gelijk niveau; de audit meldt jaar op
   niveau 1 en maand op niveau 2 volgens Apples standaard.) Productgegevens volgens de repository-configuratie, geen bewijs dat ze
   live bestaan:

   | Product-ID | Referentienaam | Duur | Prijs (basis: Nederland) | Introductieaanbod |
   | --- | --- | --- | --- | --- |
   | `nl.focusapp.focus.plus.yearly` | Outstudy Plus jaar | 1 jaar | € 24,99 | Gratis, 2 weken, nieuwe abonnees, alle landen |
   | `nl.focusapp.focus.plus.monthly` | Outstudy Plus maand | 1 maand | € 3,99 | geen |
   | `nl.focusapp.focus.plus.yearly.b` (later, test 7) | Outstudy Plus jaar B | 1 jaar | € 34,99 | Gratis, 2 weken |

   Laat Apple de andere landen automatisch omrekenen, of kies zelf ronde prijzen per land.
4. **Weergavenaam en beschrijving** per product (minstens nl en en):
   - nl: "Outstudy Plus – jaar" / "Outstudy Plus – maand"; beschrijving "Inzichten, tentamenmodus en al je geschiedenis."
   - en: "Outstudy Plus – Yearly" / "Outstudy Plus – Monthly"; "Insights, exam mode and your full history."
   - de: "Outstudy Plus – Jahr/Monat"; "Einblicke, Prüfungsmodus und dein ganzer Verlauf."
   - fr: "Outstudy Plus – Annuel/Mensuel"; "Analyses, mode examen et tout ton historique."
   - es: "Outstudy Plus – Anual/Mensual"; "Análisis, modo examen y todo tu historial."
   - it: "Outstudy Plus – Annuale/Mensile"; "Analisi, modalità esame e tutta la tua cronologia."
   - pt-BR: "Outstudy Plus – Anual/Mensal"; "Insights, modo prova e todo o seu histórico."
   - tr: "Outstudy Plus – Yıllık/Aylık"; "İçgörüler, sınav modu ve tüm geçmişin."
5. **Family Sharing**: uit laten (kan later niet meer uit als het eenmaal aan staat).
6. **Billing Grace Period** (App > Subscriptions > Billing Grace Period): aanzetten, 16 dagen. Of de app iemand in respijt als
   Plus-gebruiker behandelt is niet geverifieerd (zie *Handmatig testen*, punt 4); test het in Sandbox.
7. **Review-informatie** per product: screenshot van de betaalmuur (CI maakt `paywall` in de screenshots-job) en de
   notitie: "Plus unlocks exam mode, subject goals, personal insights, trends and full history. Blocking apps
   (Screen Time) is always free and never requires a purchase."
8. **App-beschrijving** (alle talen): voeg onderaan toe "Outstudy Plus: € 24,99 per jaar (14 dagen gratis) of
   € 3,99 per maand. Verlengt automatisch tot je opzegt in je Apple-account. Voorwaarden: `<AppLinks.terms>` · Privacy:
   `<AppLinks.privacyPolicy>`" (gebruik exact de URL's uit `AppLinks.swift`; controleer eerst dat ze bereikbaar zijn, zie
   [release-checklist.md](release-checklist.md) §A). Controleer prijzen en proefduur tegen ASC; de tekst staat ook in
   [app-store-metadata.md](app-store-metadata.md) §3.
   Of zet de standaard-EULA van Apple in het veld License Agreement. (App Review 3.1.2.)
9. **Voorwaarden** (`docs/voorwaarden.md`): bevatten op 12 december **geen** artikel over het abonnement. Voeg er een toe (prijs en
   proef uit de App Store, automatische verlenging, opzeggen en terugbetaling via Apple), of gebruik Apple's standaard-EULA in het
   veld *License Agreement*. Laat dit door een jurist of de hulp van Saxion nalezen; dit document geeft geen juridische garantie. 👤
10. **Privacylabels**: voor Plus zelf niets toevoegen. Aankopen blijven bij Apple en op de iPhone; Outstudy stuurt niets over Plus
    naar een server. (De labels voor het account staan in [app-store-privacy.md](app-store-privacy.md).)
11. **Indienen**: de producten gaan mee met de eerstvolgende appversie ("In-App Purchases and Subscriptions" bij
    de versie aanvinken). Eerst in TestFlight testen met een Sandbox-account.

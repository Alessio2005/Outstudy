# Outstudy Plus

*Nagelopen tegen de code op `main` op 12 december 2026. Dit document beschrijft de **bedoelde** regels en wat de **code** nu doet; waar die
verschillen staat dat expliciet onder [Bekende afwijkingen](#bekende-afwijkingen-op-main-12-december-2026). Het bewijst niet wat er in App Store
Connect (ASC) staat.*

Abonnement dat draait om inzicht en planning (strategie § 10, 11 en fase 3). **Blokkeren blijft altijd gratis**
(App Review 4.10): focusblokken, blokkade, strikte modus, pauzetegoed, parkeerlijst, blokkeerlijsten, vaste tijden,
limieten, weekoverzicht van 7 dagen, vrienden en ranglijst. Niets daarvan vraagt Plus.

## Wat Plus geeft

| Functie | Gratis | Plus | Waar in de app |
| --- | --- | --- | --- |
| Tentamenmodus: aftelling, uren-doel, plan per vak ("vandaag nog 40 min") | – | ✓ | Profiel > Tentamens en doelen; kaart op Vandaag |
| Doelen per vak per week | – | ✓ | Profiel > Tentamens en doelen; Inzicht |
| Persoonlijke inzichten: beste dagdeel, sterkste dag | vervaagd (eigen data) | ✓ | Inzicht |
| Trends: minuten per week (12 weken), verschil met de 4 weken ervoor | vervaagd (eigen data) | ✓ | Inzicht |
| Geschiedenis | laatste 28 dagen | alles, per maand | Inzicht > Alle blokken |
| Slaap × focus | – | ✓ (alleen als Apple Health is gekoppeld; op het toestel berekend, niet bewaard) | – |

Oudere blokken, tentamens en doelen blijven altijd bewaard en zitten altijd in de export, ook zonder Plus. Verloopt
Plus, dan blijft alles staan; alleen bewerken en de kaart op Vandaag vragen weer Plus (bedoelde regel; zie de afwijking voor tentamens).

**Eén bron van waarheid.** `PlusStore.isPlus` (afgeleid van StoreKit-entitlements, met een lokale cache zodat de app offline goed
start) is de enige schakelaar. De regel "wat is Plus" staat nu *verspreid* in de schermen (`ExamViews`, `InsightsView`,
`InsightsPlusSections`, `PlusMoreSection`); `StudyPlanStore.save(_:)` voor tentamens en doelen controleert zelf niets. Een centrale tabel in
code is een open verbetering; tot dan is deze tabel de afspraak.

## Wanneer de betaalmuur verschijnt

Nooit in de onboarding. Alleen op deze momenten (strategie § 11):

1. **Eerste weekoverzicht**: na 7 dagen sinds het eerste blok en 3 afgeronde blokken staat bovenaan Inzicht één rustige
   kaart "Je eerste week zit erop" met een knop naar Plus. Wegklikken = verdwijnt voorgoed (één keer per moment).
2. **Tentamen of doel toevoegen** zonder Plus.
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
- Herinnering 2 dagen voor het einde van de proef (lokale melding). De betaalmuur laat de belofte alleen weg als de
  meldingen **geweigerd** zijn (`.denied`); zie de afwijking hieronder voor de andere standen.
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

## Meting: wat er wel en niet is

**Wel (lokaal, privacyvriendelijk):** `Funnel.swift` bewaart op het toestel (`funnel.json`) wanneer de eerste stappen gebeurden
(eerste opening, vragen beantwoord, Schermtijd-toestemming, apps gekozen, onboarding klaar, eerste blok gestart en afgerond, volgend
blok gepland, derde blok afgerond), tellers voor gestarte en afgeronde blokken, actieve dagen (voor terugkeer op dag 1, 7 en 30) en
de laatste 20 starttijden. Zichtbaar onder *Profiel > Privacy > Eerste stappen*; alleen een door de gebruiker zelf gedeelde samenvatting
(relatieve minuten, geen datums) verlaat het toestel. Dit meet **activatie en gewoontevorming**, niet Plus.

**Niet (op `main`):** er is **geen meting van de betaalmuur of aankopen**. De funnel kent geen stap voor "betaalmuur gezien", "plan
gekozen", "aankoop gelukt, geannuleerd of mislukt", "proef gestart" of "herstel gelukt". De prijsvariant wordt wel willekeurig
per installatie gekozen en lokaal bewaard (`plus.bucket`), maar nergens vastgelegd of gekoppeld aan een uitkomst. Daardoor kun je
een prijsvariant niet beoordelen. Met weinig gebruikers is een voor/na-vergelijking per onderwijsperiode (of, voor het zakelijk
resultaat, de verkoopcijfers in ASC) betrouwbaarder dan een A/B-test. Variant B (€ 34,99, gewicht 0) hoort daarom uit te blijven.

**Wat ASC zelf kan tonen** (buiten de app, zonder eigen meting): aantal proefstarts, conversies en verlengingen per product in *App
Analytics* en *Subscriptions*. Dat zijn geaggregeerde cijfers van Apple; er is geen koppeling met een gebruiker nodig.

**Als er paywallmeting bijkomt:** houd het offline en dataminimaal (alleen tellers en relatieve tijden, nooit taak, vak, apps of
Apple-account), idempotent (niet dubbel tellen na herstart) en bestaande gebruikers correct. Een route naar buiten mag alleen opt-in
en vraagt een aanpassing van [privacy.md](privacy.md) en het label ([app-store-privacy.md](app-store-privacy.md)).

## Bekende afwijkingen op `main` (12 december 2026)

Geen van deze is hier opgelost; dit document beschrijft alleen wat de code doet. Verwijder een alinea zodra de bijbehorende code is
aangepast.

1. **Tentamens zijn via een tweede route gratis toe te voegen.** `ExamViews` (Profiel > Tentamens en doelen) vraagt Plus bij toevoegen en
   bewerken. `PlanView` (tab Plannen) heeft een eigen knop *Tentamen toevoegen* en opent `PlanExamEditor` zonder Plus-controle, en
   `StudyPlanStore.save(_:)` controleert niets. Of een gratis preview van tentamens bewust gewenst is, staat niet in de code of
   documentatie. Conservatieve keuze: houd tentamens een Plus-functie zoals de tabel boven, behoud bestaande tentamens bij verlopen Plus
   en kies pas daarna of er een beperkte gratis voorvertoning komt. 👤 productbesluit.
2. **Herinnering voor het einde van de proef.** `PaywallView` laat de herinneringsbelofte alleen weg bij `.denied`. Bij `.notDetermined`
   belooft de tekst dus een herinnering terwijl de app pas na een geslaagde aankoop met proef om meldingstoestemming vraagt
   (`PlusStore.purchase`); weigert de gebruiker dan, dan komt de beloofde herinnering niet. `.authorized`, `.provisional` en
   `.ephemeral` kunnen plannen. Zonder aankoop wordt er niets gepland; na annuleren of verlopen verwijdert `scheduleTrialReminder` de
   melding. Aanbeveling: beloof de herinnering alleen bij een status waarin hij werkelijk kan komen.
3. **Respijtperiode (Billing Grace Period).** Eerder stond hier dat de app een abonnement in respijt als actief telt. De code leest alleen
   `Transaction.currentEntitlements` en heeft geen aparte status-controle; of iemand in respijt daardoor Plus houdt is niet getest.
   Dit kan alleen in Sandbox/TestFlight worden vastgesteld.
4. **Intrekken en terugbetalen.** `refreshEntitlements` slaat transacties met een `revocationDate` over, dus een terugbetaling haalt
   Plus weg bij de volgende refresh. Handmatig testen (Xcode > Manage Transactions).
5. **Geen meting van de betaalmuur** (zie boven).

## Lokaal testen

- `StoreKit/Outstudy.storekit` bevat de drie producten (jaar A met 14 dagen gratis, jaar B, maand) in de
  Nederlandse storefront. Het Xcode-schema gebruikt dit bestand bij Run; je kunt dan kopen zonder App Store Connect.
- In Xcode: Debug > StoreKit > Manage Transactions om aankopen te wissen, proef te laten aflopen of te verlengen.
- `-plusDemo YES` (Debug) doet alsof Plus aan staat; `-plusVariant b` forceert variant B.
- Tests: `PlusTests.swift` (teksten, planner, inzichten, opslag). Kopen zelf is niet in CI te testen:
  `SKTestSession` werkt niet op de simulators van GitHub Actions (SKInternalErrorDomain Code=3). Test kopen,
  herstellen, opzeggen en het aflopen van de proef dus handmatig in Xcode en daarna in TestFlight (Sandbox).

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
   Plus-gebruiker behandelt is niet geverifieerd (zie afwijking 3); test het in Sandbox.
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

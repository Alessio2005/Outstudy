# Outstudy Plus: paywall-, prijs- en retentiestrategie

Opgesteld op **12 december 2026** (controledatum van alle Apple-bronnen, zie [Bronnen](#bronnen)).
Dit document is alleen advies. Er is **niets in de app, in StoreKit-configuratie of in App Store Connect gewijzigd**, en
er is geen toegang tot live App Store Connect geweest. Alles wat in App Store Connect moet gebeuren, staat onder
[Handmatig in App Store Connect](#handmatig-in-app-store-connect-voor-alessio).

Wat dit document **niet** doet:

- Het noemt **geen conversiecijfers van Outstudy**. Die bestaan niet in de repository: de app meet paywallweergaven,
  trialstarts en aankopen nergens (zie F8). Alle verwachte effecten hieronder zijn hypothesen, geen metingen.
- Het noemt **geen prijzen van concurrenten**. De App Store-pagina's (apps.apple.com) zijn vanuit deze sessie niet
  bereikbaar, en niet-gecontroleerde cijfers worden hier niet gebruikt. Controleer Forest, Opal, Freedom en Study Bunny
  zelf in de App Store (tabel "In-appaankopen" op de productpagina) voordat je een prijs vastlegt.
- Het bevat geen omzetvoorspellingen. De prijsrekenkunde in [§ 6](#6-prijsstrategie) zijn verhoudingen
  (break-even), geen prognoses.

---

## 0. Samenvatting

1. **De huidige opzet is verstandig en eerlijk** (geen betaalmuur in onboarding, prijs en afschrijfdatum boven de
   knop, echte besparing, blokkeren gratis). Behoud dat. Apple's eigen HIG voorbeeld (jaar voorgeselecteerd met proef,
   maand ernaast) is bijna identiek.
2. **Het grootste conversie- en vertrouwensrisico is een waarde-gat.** Het eerste aanbod komt na 7 dagen en 3 blokken
   (`PlusConfig.swift:64-65`), maar het eerste persoonlijke inzicht bestaat pas na 10 blokken op minstens 5 verschillende
   dagen (`PlusConfig.swift:69-70`). Wie dan een proef start, ziet eerst "Nog 7 blokken" (`InsightsPlusSections.swift`,
   `PersonalInsightsCard`). Dat kost trial-to-paid conversie en levert opzeggingen en terugboekingen op.
   **Aanbeveling: bied Plus aan op het moment dat het eerste echte inzicht klaar is** (de bestaande "test 5").
3. **Het sterkste, deadlinegedreven argument voor Plus (het tentamenplan) wordt nu niet aangeboden op de plek waar de
   intentie het hoogst is.** Vanuit onboarding ("Tentamen op komst") stuurt Vandaag je naar het tabblad Plannen, waar
   tentamens **gratis** worden toegevoegd (`PlanView.swift:36-50`). Plus komt daar nooit in beeld.
4. **Er staan twee onjuiste of onvolledige beloften in de betaalmuur** (F1, F2): "Tel af naar je tentamen" (aftellen is
   gratis) en "We sturen je 2 dagen van tevoren een herinnering" terwijl de meldingstoestemming nog niet is gevraagd.
   Beide zijn eenvoudig te herstellen en horen bij P0.
5. **Prijs: start met A (€ 24,99 / € 3,99, 14 dagen), draai nu geen gelijktijdige prijstest.** Een tweede jaarproduct in
   dezelfde abonnementsgroep is voor iedereen zichtbaar (productpagina, mogelijk ook Abonnementen beheren). De studenten
   zitten bovendien in dezelfde vriendenlijst en ranglijst. Als je later wilt testen: opeenvolgend (eerst A, dan een
   nieuwe prijs voor nieuwe abonnees, bestaande abonnees behouden hun prijs), niet naast elkaar.
6. **Proefperiode: houd 14 dagen als controle.** De waarde van Plus bouwt zich op uit je eigen gegevens; 7 dagen is dan
   voor veel gebruikers te kort om de eerste inzichten te zien. 7 versus 14 dagen testen kan pas met een apart product
   (Apple staat één introductieaanbod per product per land toe) en pas als er volume is.
7. **Churn en refunds zijn vooral een uitlegprobleem, geen kortingsprobleem.** Herinnering voor einde proef (bestaat),
   duidelijke datum (bestaat), makkelijk opzeggen (bestaat). Ontbrekend: betalingsmislukt-melding, helpscherm met
   systeem-refundflow, en een win-backaanbod via App Store Connect (geen code nodig).
8. **Nieuwe premiumwaarde**: inzichten per vak, een wekelijks overzicht, en een slimmer tentamenplan (rustdagen,
   inhalen). Alles blijft binnen "inzicht en planning"; **blokkeren blijft gratis** (App Review 4.10 verbiedt zelfs
   het monetizen van Screen Time API's, zie [§ 1.3](#13-harde-randvoorwaarden-uit-de-apple-regels)).

**Beslissingen voor Alessio** (alleen deze vier zijn echt productkeuzes):

| # | Keuze | Aanbeveling |
| --- | --- | --- |
| B1 | Plus-aanbod verschuiven naar "eerste inzicht klaar" (10 blokken, 5 dagen) | Ja, als hoofdmoment; het weekoverzicht-moment blijft als zachte terugval |
| B2 | Tentamenplan voor één tentamen gratis maken? | **Nee**; wel een vervaagd voorbeeld met echte getallen tonen in Plannen |
| B3 | Prijsexperiment | Niet nu. Eerst meten (F8), dan opeenvolgend testen |
| B4 | Win-backaanbod voor oud-abonnees | Ja, zodra het abonnement door App Review is goedgekeurd |

---

## 1. Vertrekpunt: wat er nu in de code staat

### 1.1 Producten en prijzen

Bron: `StoreKit/Outstudy.storekit`, `Sources/FocusApp/Plus/PlusConfig.swift`, `docs/plus.md`.

| Product-ID | Duur | Prijs (NL-storefront in .storekit) | Introductieaanbod | Gewicht |
| --- | --- | --- | --- | --- |
| `nl.focusapp.focus.plus.yearly` | 1 jaar | € 24,99 | gratis, `P2W` (14 dagen) | 100 (variant A) |
| `nl.focusapp.focus.plus.yearly.b` | 1 jaar | € 34,99 | gratis, `P2W` | 0 (uit) |
| `nl.focusapp.focus.plus.monthly` | 1 maand | € 3,99 | geen | gedeeld door A en B |

Eén abonnementsgroep ("Outstudy Plus"), Family Sharing uit. **Het .storekit-bestand is een lokale testconfiguratie en
geen bewijs voor wat er in App Store Connect staat.** Controleer in App Store Connect of de producten bestaan, hoe ze
heten, op welk prijspunt ze staan en welk introductieaanbod er per land actief is.

### 1.2 Wanneer verschijnt de betaalmuur?

Bron: `PlusConfig.swift:121-134` (`PaywallMoment`), `PlusStore.offer(_:)`.

| Moment | Trigger | Soort | Frequentiebegrenzing |
| --- | --- | --- | --- |
| `weeklyOverview` | kaart bovenaan Inzicht (`InsightsView.swift:43`) na ≥ 7 dagen sinds eerste blok én ≥ 3 afgeronde blokken | zacht (kaart, jij tikt) | één keer; wegklikken of paywall openen = nooit meer |
| `addExam` | tentamen of vakdoel toevoegen/bewerken in Profiel > Tentamens en doelen (`ExamViews.swift:31-132`) | op verzoek | geen (jij tikt) |
| `lockedInsight` | tik op vervaagd inzicht, trends of "N oudere blokken" (`InsightsPlusSections.swift`, `InsightsView.swift:120-124`) | op verzoek | geen (jij tikt) |
| `settings` | Profiel > Outstudy Plus (`PlusMoreSection.swift:38`) | op verzoek | geen |

Dit is een **rustige** opzet: geen enkele betaalmuur springt zelf open. Dat is goed voor vertrouwen, maar het beperkt
het bereik (zie F6).

### 1.3 Harde randvoorwaarden uit de Apple-regels

Gecontroleerd op 12 december 2026 in de officiële tekst (bronnen onderaan):

- **App Review 4.10**: "You may not monetize built-in capabilities provided by the hardware or operating system, such as
  Push Notifications, the camera, or the gyroscope; or Apple services and technologies, such as Apple Music access,
  iCloud storage, or **Screen Time APIs**." Dit is de reden dat blokkeren gratis moet blijven. Geen enkel Plus-voorstel
  hieronder mag het aanmaken of gebruiken van blokkades achter betaling zetten. Plus mag adviezen **leveren**; het
  aanmaken van de regel blijft de gratis flow.
- **3.1.2(a)**: abonnement minimaal 7 dagen, "ongoing value", en je mag geen extra taken eisen (zoals posten op social
  media, contacten uploaden of een aantal keer inchecken) om te krijgen waarvoor je betaalt. Verwijzingen naar vrienden
  mogen dus **nooit** een voorwaarde zijn voor Plus-functies.
- **3.1.2(a), scam-regel**: "trick users into purchasing a subscription under false pretenses or engage in bait-and-switch"
  leidt tot verwijdering. Dit maakt F1, F2 en F3 meer dan cosmetisch.
- **3.1.2(c)**: "Before asking a customer to subscribe, you should clearly describe what the user will get for the price."
- **HIG, Apple In-App Purchase**: toon het totale factuurbedrag voor elke optie; de aanmeldpagina moet de naam, duur en
  geleverde inhoud van het abonnement tonen, het correct gelokaliseerde bedrag, en een manier om te herstellen; leg een
  gratis proef helder uit ("when the free trial is over, a payment will be automatically initiated"); bied een
  aanmeldmogelijkheid in instellingen; toon geen nieuw abonnement aan iemand die al abonnee is; maak opzeggen altijd
  makkelijk; wijzig het systeem-bevestigingsscherm niet.
- **Eén introductieaanbod per abonnementsgroep per persoon** (App Store Connect Help). Een gebruiker die een proef op
  het jaarproduct gebruikte, krijgt dus geen tweede proef op een ander product in dezelfde groep.
- **Family Sharing** kan na het aanzetten niet meer uit (Apple Developer News). Uit laten staan is de veilige standaard.

---

## 2. Bevindingen (met bestand en regel)

Ernst: **Hoog** = vertrouwen/conversie of App Review-risico, **Midden** = waarschijnlijk conversieverlies,
**Laag** = netheid. "Zeker" = aantoonbaar uit de code; "Controleren" = hypothese die in Xcode/TestFlight bevestigd moet
worden.

| # | Bevinding | Bewijs | Ernst | Zekerheid |
| --- | --- | --- | --- | --- |
| F1 | Paywallsubtitel voor het moment `addExam` zegt "Tel af naar je tentamen", maar aftellen is **gratis** in Plannen. Ook `docs/plus.md:11` zet "aftelling" in de Plus-kolom met "–" voor gratis | `PaywallView.swift:99`; `PlanView.swift:36-50` en `PlanExamEditor` (`PlanView.swift:233-`) laten gratis tentamen + aftelling toe zonder `plus`-controle; `Exam.countdownText()` | Hoog (3.1.2(c)) | Zeker |
| F2 | De betaalmuur belooft "We sturen je 2 dagen van tevoren een herinnering" zolang meldingen niet **geweigerd** zijn. Bij status `.notDetermined` (nog nooit gevraagd) is de belofte dus gedaan voordat toestemming bestaat; de vraag volgt pas ná de aankoop. Weigert iemand dan, dan is de belofte onwaar | `PaywallView.swift:76` (`notificationsDenied = status == .denied`), `PaywallView.swift:183`, `PlusStore.swift:138` | Hoog | Zeker |
| F3 | Waarde-gat: weekmoment (7 dagen, 3 blokken) ligt vóór het eerste inzicht (10 blokken, 5 dagen). De paywall belooft "Je beste studie-uur en je sterkste dag" | `PlusConfig.swift:64-65` tegenover `:69-70`; `PaywallView.swift:108` | Hoog (conversie, opzegging, refund) | Zeker (drempels); effect is hypothese |
| F4 | Hoogste-intentie moment ontbreekt: onboarding-antwoord "tentamen binnen 2 tot 6 weken" levert op Vandaag een kaart "Tentamen op komst" die naar Plannen verwijst. Daar is toevoegen gratis en komt Plus niet voor | `HomeView.swift:85-91`, `OnboardingFlow.swift:137-139`, `PlanView.swift` (geen `plus`) | Midden/hoog | Zeker |
| F5 | Slaap × focus staat in Plus maar nergens op de betaalmuur, en is alleen zichtbaar met Apple Health én voldoende blokken | `InsightsPlusSections.swift` (`SleepFocusRow`), `PaywallView.swift:104-118` | Laag (geen valse belofte; wel gemiste waarde voor wie Health koppelde) | Zeker |
| F6 | Bereik van het zachte moment is smal: één kaart, alleen op tabblad Inzicht, nooit herhaald, en verdwijnt al zodra iemand de paywall opent | `InsightsPlusSections.swift:61-90`, `PlusStore.swift` (`hasShown`/`markShown`), `PaywallView.swift:73` | Midden | Zeker (ontwerp); omvang onbekend zonder meting |
| F7 | Weergave van uren in de gratis geschiedenis: slotrij zegt "N oudere blokken bekijk je met Plus" maar noemt niet dat ze bewaard blijven en in de export zitten | `InsightsView.swift:124` | Laag/midden (vertrouwen; formulering kan als dreiging gelezen worden) | Zeker |
| F8 | **Geen meting van de Plus-funnel.** `FunnelLog` stopt bij `thirdBlockCompleted`; er is geen paywallweergave, geen planselectie, geen aankoop of trialstart. `markShown` bewaart één bool per moment. Zonder meting is elke conversieclaim of A/B-uitkomst niet vast te stellen | `Funnel.swift:11-21`, `PlusStore.markShown`; `docs/plus.md` zegt dit zelf ("Let op: er is nog geen meting") | Hoog (blokkeert alle experimenten) | Zeker |
| F9 | Prijsvarianten: variant B deelt het maandproduct met A (maandverkopen zijn niet aan een variant toe te rekenen). Variant wordt per installatie in `UserDefaults` gekozen: herinstallatie of nieuw toestel geeft een nieuwe worp, dus dezelfde persoon kan twee prijzen zien | `PlusConfig.swift:34-40` en `:112-132`; `PlusStore.swift:38` | Midden (alleen relevant als B ooit aan gaat) | Zeker |
| F10 | Billing grace period: `docs/plus.md` zegt dat de app een abonnement in respijt als actief telt, maar de filter `expiry < Date() → continue` zou een respijttransactie met een verlopen `expirationDate` kunnen overslaan | `PlusStore.swift:178-186`; `docs/plus.md` regel "Billing Grace Period" | Midden (betalende klant verliest toegang bij een kaartprobleem) | **Controleren** in Xcode StoreKit-test (Debug > StoreKit > Manage Transactions, "Billing Retry / Grace") voordat er iets verandert |
| F11 | Geen melding in de app bij mislukte betaling (billing retry); geen eigen helpscherm met systeem-refundflow | `PlusMoreSection.swift` (alleen verlengdatum en "Je hebt opgezegd") | Midden | Zeker |
| F12 | Entitlements worden alleen bij app-start en via `Transaction.updates` ververst | `FocusApp.swift:46-49` | Laag | Zeker |
| F13 | Documentatie ontbreekt/loopt achter voor inzending: `docs/voorwaarden.md` heeft **geen** artikel over het abonnement (stap 9 in `docs/plus.md`); `docs/app-store-metadata.md` noemt Plus, prijzen of EULA niet; `docs/review-notes.md` noemt geen in-app aankoop | `grep` op "abonnement/Plus/in-app" levert 0 treffers in die drie bestanden | Hoog bij indienen (HIG vraagt links naar Voorwaarden en Privacy in app én App Store-metadata) | Zeker |
| F14 | `AppLinks.terms/privacyPolicy/support` wijzen naar `alessio2005.github.io/focus-ios/...`, terwijl de repository nu `outstudy` heet. GitHub Pages-projectsites volgen de repositorynaam | `Sources/FocusApp/Domain/AppLinks.swift:8-10`; vanuit deze sessie niet te testen (host geblokkeerd) | Hoog als de URL's niet werken (Apple en gebruikers klikken erop) | **Controleren** (open de drie URL's in een browser) |
| F15 | `docs/plus.md` verwijst naar "strategie § 10, 11 en fase 3" en "test 4, 5, 7". Dat strategiedocument staat niet in de repository | `docs/plus.md`, `PlusConfig.swift`-commentaar | Laag | Zeker |
| F16 | Paywall-teksten zijn in alle 8 talen aanwezig (steekproef van 11 sleutels in `Localizable.xcstrings`: geen ontbrekende taal, alles `translated`). Elke tekstwijziging hieronder vraagt dus 8 vertalingen (`scripts/l10n_add.py`) | steekproef op 12 december 2026 | Laag | Zeker voor de steekproef |

Wat goed is en blijft (niet "optimaliseren" kapot):

- Prijs en datum van de eerste afschrijving in gewone tekst boven de knop (`PaywallText.finePrint`, test aanwezig).
- Prijzen uit `Product.displayPrice`, geen knop zonder geladen prijs.
- Besparing "48% voordeliger" is een echte vergelijking met 12 × € 3,99 (€ 47,88 tegenover € 24,99 = 47,8%).
- Besparingstekst staat secundair en het factuurbedrag primair: dat sluit aan op Apple's eis dat het gefactureerde
  bedrag het meest prominent is.
- Sluitknop linksboven, herstel, code inwisselen, Voorwaarden, Privacy, "Blokkeren blijft altijd gratis".
- Echte vervaagde eigen gegevens in plaats van nepvoorbeelden (`OwnDataPreview`).
- Geen nieuw aanbod voor bestaande abonnees (`PlusStore.offer`).
- Wat vervalt bij einde van Plus is mild: alles blijft bewaard (`StudyPlanStore`-commentaar, `docs/plus.md:18`).

---

## 3. Positionering (opdracht 7.1)

**Huidige indruk.** De kop "Haal meer uit je studie-uren" met als subtitel "Jouw gegevens laten al iets zien. Plus laat
je zien wat." is vriendelijk maar abstract. De drie voordelen zijn functienamen ("Tentamenmodus met een plan en doel per
vak"). Een nieuwe gebruiker kan niet in één blik zeggen: wat doet Plus *voor mij* en waarom nu?

**Kernzin (voorstel, geldt voor paywall, App Store-tekst en instellingen):**

> Gratis helpt je focussen. Plus helpt je te weten *hoe* je het best studeert en gericht naar je tentamen toe te werken.

Twee dragers, in deze volgorde:

1. **Gericht naar je tentamen** (deadlinegedreven, hoogste urgentie, seizoensgebonden).
2. **Weten wat bij jou werkt** (inzicht uit eigen gegevens; groeit met gebruik, hoogste duurzame waarde).

**Is Plus aantrekkelijk genoeg?** Eerlijk oordeel op basis van de code, zonder gebruikersdata:

| Functie | Urgentie | Terugkerende waarde | Opmerking |
| --- | --- | --- | --- |
| Tentamenplan (vandaag nog X min), doelen per vak | **Hoog** (deadline) | Dagelijks tot het tentamen | Spits van het product; planner is nu een gelijkmatige verdeling (`ExamPlanner.plan`), zonder rustdagen of herplannen |
| Beste dagdeel en sterkste dag | Midden | Verandert langzaam | Pas na 10 blokken; sterk "aha"-moment, daarna weinig nieuws |
| Trends (12 weken, 4 vs 4 weken) | Laag/midden | Wekelijks nieuw | Alleen bij ≥ 2 weken gegevens |
| Volledige geschiedenis | Laag | Laag | Gratis geeft al 28 dagen; "behoud wat ik opbouwde" is geen koopreden maar wel een vertrouwensargument |
| Slaap × focus | Midden voor wie Health koppelt | Verandert langzaam | Niche (Health + gegevens) |

Gevolg: de conversie zal waarschijnlijk **geconcentreerd zijn rond tentamenperiodes** en bij gebruikers die al een tijd
data hebben. Dat is geen zwakte van de strategie, maar het betekent dat je Plus op die momenten moet laten zien en dat
een jaarabonnement in de zomer weinig gebruikt wordt (zie [§ 9](#9-churn-refunds-en-retentie)).

---

## 4. Paywallstructuur en copy (opdracht 7.2)

### 4.1 Structuur

Behoud de volgorde (grafiek, kop, voordelen, opties, prijsregel + knop, kleine tekst, links) en pas aan:

1. **Eerste scherm = persoonlijk bewijs.** Voor `weeklyOverview`/`insightReady`/`lockedInsight`: het vervaagde eigen
   inzicht dat de gebruiker aantikte (nu altijd dezelfde dagdeel-grafiek). Voor `addExam`: een tentamenkaart met het
   **echte** vak en de echte datum uit hun gratis Plannen-lijst en het uitgerekende "vandaag nog X min" (vervaagd).
   Dit is geen nepvoorbeeld, want de getallen volgen uit hun eigen gegevens (`ExamPlanner`).
2. **Kop en subtitel per moment** (4.2), concreet in plaats van algemeen.
3. **Drie tot vier voordelen**, geordend per moment en per onboarding-antwoord (lokaal, `StudyPrefs`), elk een
   concrete uitkomst en alleen functies die bestaan (4.3).
4. **Twee opties**, jaar voorgeselecteerd, zoals nu. Het factuurbedrag blijft groot; "€ 2,08 per maand" blijft
   secundair. Niet veranderen.
5. **Trial in drie regels, als tijdlijn** (alleen als er een proef is): *Vandaag: Plus start, niets te betalen.* /
   *Dag 12: herinnering (alleen als meldingen aan staan).* / *Dag 14: eerste betaling van € 24,99, tot je opzegt.* Dit
   maakt letterlijk wat de HIG vraagt ("clearly describe how a free trial works") en verlaagt verrassing, de grootste
   bron van opzeggingen en terugboekingen. Datums komen uit `PaywallText.firstChargeDate`.
6. **Vertrouwensregel**: "Stop je met Plus? Je blokken, tentamens en doelen blijven bewaard." Dit is waar
   (`StudyPlanStore`) en haalt de angst voor dataverlies weg zonder die als wapen te gebruiken (zie [§ 11](#11-gedragswetenschap-opdracht-4)).

### 4.2 Kop en subtitel per moment (NL, voorstel; EN ter illustratie)

Dynamische waarden (aantal blokken, vak, datum) komen uit lokale gegevens. Alleen tonen als ze er zijn.

| Moment | Kop (NL) | Subtitel (NL) | EN-kop |
| --- | --- | --- | --- |
| `insightReady` (nieuw) / `weeklyOverview` | Zie wanneer jij het best studeert | Je rondde {n} blokken af. Plus laat zien in welk dagdeel en op welke dag je blokken het langst duren. | See when you study best |
| `addExam` | Een dagelijks plan voor je tentamen | Je ziet elke dag hoeveel je nog moet studeren voor {vak} om je doel te halen. | A daily plan for your exam |
| `lockedInsight` (trends) | Zie hoe je studietijd verandert | Je laatste 12 weken en het verschil met de 4 weken ervoor. | See how your study time changes |
| `lockedInsight` (geschiedenis) | Al je blokken, per maand | Alles blijft bewaard en zit in je export. Plus laat het je bekijken. | All your blocks, by month |
| `settings` | Outstudy Plus | Inzicht en planning bovenop de gratis app. Blokkeren blijft altijd gratis. | Outstudy Plus |

### 4.3 Voordelen: van functienaam naar uitkomst (en of het bestaat)

| Voorgestelde regel (NL) | Wat het in de code is | Bestaat? | Voorwaarde om te tonen |
| --- | --- | --- | --- |
| Zie in welk dagdeel en op welke dag jij je blokken het langst volhoudt | `PersonalInsights.bestTime`, `bestWeekday` (gemiddelde gefocuste minuten per blok, gewogen met afrondingsgraad) | Ja | Altijd |
| Krijg elke dag een plan voor je tentamen: "vandaag nog 40 min" | `ExamPlanner.plan`, `ExamTodayCard` | Ja | Altijd; hoogste plek bij `addExam` of bij onboarding-antwoord "tentamen binnen 6 weken" |
| Stel een weekdoel per vak en zie hoe je ervoor staat | `SubjectGoal`, `GoalProgress`, `GoalsInsightCard` | Ja | Altijd |
| Bekijk al je blokken en je trend over 12 weken | `FullHistoryView`, `TrendsCard` (12 weken) | Ja | Altijd |
| Zie of een nacht van 7 uur of meer jouw blokken langer maakt (blijft op je iPhone) | `SleepFocusRow`, `EnergyStore.loadPattern` | Ja, maar alleen met Apple Health gekoppeld en genoeg gegevens | **Alleen tonen als Health is gekoppeld**; anders weglaten |

Let op de formulering "langst **volhoudt**" in plaats van "het langst geconcentreerd blijft": de app meet
gemiddelde gefocuste minuten per blok en afrondingsgraad, geen concentratie. Dat is een kleine maar belangrijke
nauwkeurigheid (3.1.2(c), eerlijke beloftes).

### 4.4 Knop en kleine tekst

- Knop: "Probeer 14 dagen gratis" / zonder proef "Abonneer voor € 24,99 per jaar" (bestaat; behouden).
- Prijsregel boven de knop (bestaat; behouden): "Gratis tot 26 december 2026. Daarna € 24,99 per jaar, tot je opzegt."
- Herinneringsregel afhankelijk van meldingsstatus, **drie toestanden** (herstel van F2):
  - `.authorized` of `.provisional`: "We sturen je 2 dagen van tevoren een herinnering."
  - `.notDetermined`: "Na het starten vragen we of we je een herinnering mogen sturen." (geen belofte)
  - `.denied`: geen regel.

### 4.5 Wat niet toevoegen

Geen "bijna uitverkocht", geen aftellende kortingsklok, geen doorgestreepte "van"-prijs, geen "9 van de 10 studenten",
geen onbewezen beoordelingscijfers, geen "beperkte tijd". Sociale bewijskracht alleen als het echt is: bijvoorbeeld het
aantal vrienden dat vrijwillig deelt dat ze deze week studeerden (zie [§ 11](#11-gedragswetenschap-opdracht-4)); niet op
de betaalmuur zelf.

---

## 5. Contextuele paywalls: momenten vergeleken (opdracht 7.3)

Criteria: **waarde al ervaren?**, **intentie**, **bereik** (hoeveel gebruikers bereiken het moment), **risico op
irritatie**. De scores zijn kwalitatieve inschattingen op basis van de code, niet gemeten.

| Moment | Waarde al ervaren? | Intentie | Bereik | Irritatierisico | Oordeel |
| --- | --- | --- | --- | --- | --- |
| Na 1e afgeronde blok | Nee (nog geen gegevens, geen inzicht) | Laag | Hoog | Hoog | **Niet doen.** HIG: laat mensen eerst ervaren. Vier hier de prestatie, vraag niets |
| Na 3 afgeronde blokken | Nee (inzicht pas na 10) | Laag/midden | Midden | Midden | Niet als aanbod. Wel goed voor een voortgangsbalk naar het eerste inzicht (bestaat gedeeltelijk) |
| Na 7 dagen gebruik (huidig `weeklyOverview`) | Gedeeltelijk | Midden | Midden | Laag (kaart, één keer) | Houden als zachte terugval, maar niet als hoofdmoment (F3, F6) |
| **Na 10 blokken op ≥ 5 dagen (eerste inzicht klaar)** | **Ja: het echte inzicht bestaat en staat vervaagd klaar** | Midden/hoog | Midden | Laag | **Hoofdmoment voor "inzicht"-gebruikers.** In config al voorzien als test 5 |
| Tentamen toevoegen | Nee, maar het doel is concreet | **Hoog** (deadline) | Midden (alleen met tentamen) | Laag | **Hoofdmoment voor tentamengedreven gebruikers**; nu alleen via Profiel, moet ook in Plannen na het toevoegen (F4) |
| Vakdoel instellen | Gedeeltelijk | Midden | Laag | Laag | Houden (bestaat) |
| Uitgebreid inzicht openen (vervaagd tikken) | Ja (eigen data zichtbaar) | Hoog (zelf gekozen) | Midden | Geen | Houden (bestaat); toon het aangetikte inzicht op de paywall |
| Geschiedenis uitbreiden (na dag 28) | Ja | Laag/midden | Laag (vroeg niet bereikbaar) | Midden als de tekst als dreiging leest | Houden; voeg "blijft bewaard" toe (F7) |

**Aanbevolen regels (niet-opdringerig):**

1. Hoogstens **één ongevraagd aanbod per zeven dagen**, nooit tijdens of direct na een lopend blok, nooit in onboarding,
   nooit op het blokkeerscherm, nooit als pop-up bij app-start.
2. Elke ongevraagde plek is een **kaart** (de gebruiker tikt zelf), nooit een automatisch geopende sheet.
3. **Wegklikken is permanent per moment** (zoals nu), maar de ene kaart mag opnieuw verschijnen als er iets
   wezenlijk nieuws is (bijvoorbeeld een tentamen toegevoegd).
4. Wie Plus heeft, ziet niets (bestaat).
5. Gebruikers die onboarding beantwoordden met "tentamen binnen 2 weken" krijgen de tentamenroute als eerste;
   anderen de inzichtroute. Alles lokaal, niets verlaat het toestel.

**Hoeveel waarde eerst?** Op basis van de eigen drempels: pas als er iets is om **te laten zien** (één echt inzicht
of één tentamen met plan). Dat is in de huidige code na 10 blokken op 5 dagen, of zodra er een tentamen staat.

---

## 6. Prijsstrategie (opdracht 7.4)

### 6.1 Rekenkunde (verhoudingen, geen prognoses)

**Break-even jaar versus maand.** € 24,99 / € 3,99 = **6,26 maanden**. Een maandabonnee moet dus ruim zes maanden
blijven om evenveel op te leveren als één jaarabonnee. Gezien de seizoenspatronen van studenten (zie hypothese in § 9)
is dat voor maandabonnees waarschijnlijk niet gehaald; het maandproduct werkt vooral als lage drempel en als vergelijking.

**Illustratieve nettoproceeds** (aannames, **controleer de echte proceeds per land in App Store Connect > Prijzen en
beschikbaarheid**): consumentenprijs inclusief 21% btw (Nederland), Apple rekent de provisie over de prijs exclusief
btw, provisie 15% (Small Business Program, zie bronnen) of 30% (standaardtarief):

| Product | Prijs incl. btw | Excl. 21% btw | Netto bij 15% | Netto bij 30% |
| --- | --- | --- | --- | --- |
| Jaar A | € 24,99 | € 20,65 | € 17,55 | € 14,46 |
| Jaar B | € 34,99 | € 28,92 | € 24,58 | € 20,24 |
| Maand | € 3,99 | € 3,30 | € 2,80 | € 2,31 |

Afgerond en afhankelijk van land, valuta, btw en jouw programma. Alessio moet zelf bevestigen of het Small Business
Program is aangevraagd: het geldt alleen na inschrijving en tot 1 miljoen USD aan proceeds in het voorgaande jaar.
Zonder inschrijving geldt het standaardtarief.

**Break-even jaarprijs.** Een hogere prijs verdient zich terug zolang de conversie per paywallbezoeker niet verder
daalt dan de verhouding van de prijzen:

| Alternatieve jaarprijs | Break-even conversie ten opzichte van € 24,99 |
| --- | --- |
| € 19,99 | moet **≥ 125%** van A zijn (meer kopers nodig) |
| € 29,99 | mag dalen tot **83%** van A |
| € 34,99 | mag dalen tot **71%** van A |

(24,99 / nieuwe prijs; de prijzen moeten uit Apple's beschikbare prijspunten komen, controleer in App Store Connect.)
Dit zegt niets over welke conversie echt optreedt; het zegt alleen *hoeveel* verlies een hogere prijs mag kosten. Het
doet ook niet mee: terugboekingen, verlengingen in jaar twee en netto na refunds.

### 6.2 Is € 24,99 optimaal? € 34,99?

Er bestaat in deze repository geen gegeven waarmee dat te beantwoorden is. Redeneringen voor en tegen:

- **Voor € 24,99:** studentendoelgroep, gratis blokkeren als vertrouwensanker, positionering "betaalbaar", lage
  drempel voor een jaarlijkse betaling die nog geen nut heeft bewezen.
- **Voor € 34,99:** Plus heeft nul marginale kosten (alles on-device), dus elke euro hoger is directe marge;
  concurrerende focus-apps zouden hoger kunnen prijzen (**niet geverifieerd**, zie bovenaan).
- **Tegen nu testen:** zie F9 en de gedeelde zichtbaarheid. Een tweede jaarproduct in dezelfde groep is publiek
  zichtbaar, en mogelijk ook in het systeemscherm "Abonnementen" (**controleren in TestFlight**). Studenten in dezelfde
  vriendenlijst of ranglijst zien dan verschillende prijzen voor hetzelfde product. Dat schaadt vertrouwen sneller dan
  het een paar procent extra opbrengt.

**Aanbeveling:** lanceer met **A (€ 24,99 jaar, € 3,99 maand, 14 dagen)**. Laat variant B op gewicht 0 staan en
verwijder het product niet. Verzamel eerst minimaal een tentamenperiode aan metingen (F8). Test daarna **opeenvolgend**:
Apple laat toe dat je de prijs voor nieuwe abonnees verhoogt terwijl bestaande abonnees hun prijs behouden (App Store
Connect Help, "Manage pricing"), zodat niemand achteraf meer betaalt. Vergelijk dan cohorten met dezelfde
seizoensfase (bijvoorbeeld dezelfde weken in twee tentamenperiodes), en wees terughoudend met conclusies.

### 6.3 Te kleine steekproef: hoeveel is genoeg? (voorbeeld, geen meting)

Vuistregel (Lehr): voor 80% power en α = 0,05 heb je per groep ongeveer `n ≈ 16 · p(1−p) / δ²` waarnemingen nodig, met
p de basisconversie en δ het absolute verschil dat je wilt kunnen zien. **Voorbeeld met een verzonnen aanname, alleen
om de orde van grootte te laten zien:** bij p = 3% en een verschil van 0,87 procentpunt (≈ 29% relatief, dat is de
break-even voor € 34,99) heb je ongeveer **6.000 paywallbezoekers per variant** nodig. Dat is voor een nieuwe app
waarschijnlijk niet binnen één seizoen haalbaar. Conclusie: **verwacht niet dat een gelijktijdige prijstest iets bewijst.**

### 6.4 Regionale prijzen

De app is in acht talen beschikbaar (nl, en, de, fr, es, it, pt-BR, tr). Laat Apple niet blind omrekenen voor markten
met veel lagere koopkracht (bijvoorbeeld Turkije en Brazilië) en controleer de prijspunten per land in App Store
Connect. De exacte bedragen zijn hier bewust niet ingevuld: ze moeten uit Apple's prijspuntentabel en uit het
doelgroepgedrag in het land komen.

### 6.5 Overige structuren

| Optie | Advies | Reden |
| --- | --- | --- |
| Maandabonnement houden | **Ja** | Lage drempel, anker voor het jaar (HIG: "offer a range of … durations") |
| Proef op maand | Nee | Verwatert de jaaroptie, verhoogt misbruik en administratie |
| Halfjaarsproduct (6 maanden) | **P2-hypothese** | Past bij een semester; Apple ondersteunt duur van 6 maanden. Meer opties = meer keuzelast, pas na meting |
| Lifetime | Nee, nu niet | Abonnement moet "ongoing value" bieden (3.1.2(a)); lifetime verlaagt LTV; de code noemt "pas na 6 maanden" |
| Studentenkorting | Alleen via offer codes (campagnes) | Geen nep-doorgestreepte prijzen; codes zijn echte, begrensde acties |

### 6.6 Aanbiedingen (Apple-mogelijkheden, geverifieerd)

| Soort | Waarvoor | Opmerking |
| --- | --- | --- |
| **Introductieaanbod** (gratis proef) | Nieuwe abonnees | Eén per groep per persoon; 3 dagen, 1 of 2 weken, 1/2/3/6 maanden of 1 jaar gratis; ook pay-as-you-go en pay-up-front |
| **Promotional offers** | Bestaande en voormalige abonnees | Tot 10 per abonnement; geschiktheid via StoreKit/Server API |
| **Offer codes** | Campagnes, ambassadeurs, universiteiten | Eénmalige of aangepaste codes (zoals `TENTAMEN`); inwisselbaar in de app (aanwezig: "Code inwisselen"); bestaande abonnees alleen voor gelijk of hoger niveau |
| **Win-back offers** | Voormalige abonnees | Vanaf iOS 18 in de app (offer sheet); via Abonnementen beheren vanaf iOS 14.3; het abonnement moet eerst door App Review zijn goedgekeurd; maximaal 5 actief per land per abonnement |

---

## 7. Jaar versus maand presenteren (opdracht 7.5)

Het huidige ontwerp (twee selecteerbare rijen, jaar voorgeselecteerd, "48% voordeliger" ten opzichte van 12 ×
maandprijs, factuurbedrag groot) is conform de HIG en blijft. Verbeterpunten, alle zonder iets te verbergen:

1. **Toon bij elke optie het bedrag dat vandaag of op de eerste betaaldatum wordt afgeschreven.** Nu staat dat boven
   de knop voor de geselecteerde optie. Voeg bij de **maand**optie toe: "Eerste betaling vandaag" zodat het contrast
   met de proef van het jaar duidelijk is (en geen indruk ontstaat dat de proef voor beide geldt).
2. **Laat het maandbedrag per maand klein staan** ("€ 2,08 per maand"); nooit groter dan € 24,99.
3. **Geen "populairste"- of "beste keuze"-label** zonder bewijs. Alleen echte, controleerbare feiten (echte besparing).
4. Jaar voorgeselecteerd **houden**: dat is ook Apple's eigen voorbeeld en het gedrag van de bestaande tests. Een test
   "maand voorgeselecteerd" levert weinig op en verhoogt het risico dat mensen maand kiezen omdat het standaard was.
5. Voeg onder de opties één regel toe die de **totale kosten over twaalf maanden** voor beide opties noemt
   (bijvoorbeeld "Maand: € 47,88 per 12 maanden · Jaar: € 24,99"). Dit is de eerlijke vergelijking die het
   prijsanker al impliciet bevat; nu staat het alleen als percentage.

---

## 8. Gratis proefperiode: 7 of 14 dagen? (opdracht 7.6)

**Wat Apple toestaat (geverifieerd):** duur 3 dagen, 1 of 2 weken, 1/2/3/6 maanden of 1 jaar; één introductieaanbod
per persoon per abonnementsgroep; per product één introductieaanbod per land. De app leest de eigenlijke duur uit
StoreKit (`PlanOffer.trialDays`), dus geen codewijziging is nodig als de duur in App Store Connect verandert.

**Analyse zonder cijfers:**

| Aspect | 7 dagen | 14 dagen |
| --- | --- | --- |
| Tijd om waarde te ervaren | Tekort voor wie 10 blokken op 5 dagen nog niet heeft | Past bij de opbouw (10 blokken, 5 dagen) |
| Vergeten dat de proef loopt | Kleiner risico | Groter risico (mitigatie: herinnering op dag 12, bestaat) |
| Beslissing onder druk | Hoger | Lager |
| Past bij de opbouw van waarde | Alleen als eerste inzicht al klaar is | Ja |

Het rechtvaardigt **14 dagen als controle**: de waarde van Plus komt uit eigen gegevens en bouwt zich over dagen op. Maar
het geldt alleen **als de proef start op een moment dat er al iets te zien is** (F3). Wie op dag 7 met 3 blokken start,
heeft in een proef van 7 dagen vrijwel zeker niets gezien; in 14 dagen waarschijnlijk wel, mits hij blijft studeren.

**Hoe te testen (later):** omdat de duur per product ingesteld wordt, vraagt 7 versus 14 een apart jaarproduct
(bijvoorbeeld `…plus.yearly.t7`, zelfde prijs, andere proef). Dit botst met een gelijktijdige prijstest op dezelfde
dimensie ("test één variabele tegelijk"): doe ze **niet** tegelijk. Volgorde: eerst moment (§ 5), dan proefduur, dan prijs.

**Primaire KPI's voor de proeftest:** trialstarts per paywallbezoeker, trial-to-paid, opzeggingen binnen de eerste 3
dagen na de eerste betaling, en terugboekingen. **Guardrail:** terugboekingspercentage en klachten.

**Niet doen:** proef verlengen of meerdere proeven stapelen (kan niet, en lijkt op bait-and-switch); een proef zonder
vermelding van de afschrijfdatum; de proef presenteren als "gratis" zonder het bedrag erna.

---

## 9. Churn, refunds en retentie

### 9.1 Wat er al is

- Herinnering 2 dagen vóór einde proef (`PlusStore.scheduleTrialReminder`).
- Verlengdatum, "Je hebt opgezegd", en systeemscherm Abonnement beheren (`PlusMoreSection`).
- Herstel aankopen en "Code inwisselen" (offer codes).
- Ingetrokken transacties (`revocationDate`) tellen niet mee.
- Geen servers nodig: alles via StoreKit.

### 9.2 Wat ontbreekt of te controleren is

| Onderwerp | Wat te doen | Prioriteit |
| --- | --- | --- |
| Billing grace period (F10) | Eerst in Xcode simuleren. Als respijt-transacties een verlopen `expirationDate` hebben, `renewalInfo.gracePeriodExpirationDate` gebruiken. In App Store Connect: 16 dagen (opties 3, 16 of 28) | P0 (controle) |
| Mislukte betaling (billing retry) | Stille banner in Meer > Outstudy Plus: "Je betaling is niet gelukt. Werk je betaalmethode bij in Apple-instellingen." met de systeemknop. Apple probeert herstellen gedurende 60 dagen en toont zelf een sheet vanaf iOS 16.4 | P1 |
| Hulpscherm met refund | "Aankoop en hulp" in Meer: FAQ, "Mist mijn aankoop", "Terugbetaling aanvragen" via `Transaction.beginRefundRequest`. HIG: maak het niet moeilijker dan nodig en beschrijf Apple's beleid niet | P2 |
| Retentieboodschap bij opzeggen | HIG noemt `RetentionMessaging`. Controleer welke iOS-versie en welke eisen gelden voordat je een plan maakt | P2 |
| Win-back | Een aanbod voor voormalige abonnees (in App Store Connect; geen code nodig behalve dat de app aanbiedingen die buiten de app worden ingewisseld moet verwerken; `Transaction.updates` doet dat al) | P1, na eerste App Review-goedkeuring |
| Verlengreminder | Apple stuurt zelf prijsverhogingsmeldingen; voor gewone verlenging geen eigen melding nodig. Wel een vriendelijk "Jaar in review" vóór verlenging (P2) | P2 |

### 9.3 Seizoenshypothese (te toetsen, niet gemeten)

Studenten studeren in golven (tentamenperiodes). Hypothese: **maandabonnees zeggen na een tentamenperiode op, jaar-
abonnees vergeten het.** Het eerste is gezond (ze kochten waarde op het juiste moment); het tweede levert klachten op
en terugboekingen. Daarom zijn de herinnering en de datum zo belangrijk, en daarom verdient een "jaar in review" op het
moment van verlenging aandacht (laat zien wat het jaar opleverde, zonder angst). Toetsing: ASC Cohorten
(retentie per verlengperiode) en cancellation reasons (Apple levert dit in het abonnementendashboard).

### 9.4 Wat ASC al meet (zonder eigen telemetrie)

Het abonnementendashboard van Apple toont actieve abonnementen, MRR, retentie en conversie, opzegredenen, en de prestaties
van introductie-, promotie- en win-backaanbiedingen; Cohorten toont retentie per verlengperiode en proefconversie; en
er zijn dagelijkse abonnementsrapporten met onder meer "days before cancelling". Deze aggregaten zijn een privacyvriendelijk
fundament, maar ze bevatten **geen paywallweergaven**. Dat is wat F8 oplost.

---

## 10. Meer waarde in Plus (opdracht 7.7)

Beoordeling op: **behoefte** (is het een aantoonbaar probleem van studenten, niet alleen leuk), **terugkerende
waarde**, **inspanning** (S/M/L) en **Apple-risico**. Waar een bewijspunt ontbreekt, staat dat erbij.

| # | Idee | Behoefte | Terugkerend | Inspanning | Risico | Prioriteit |
| --- | --- | --- | --- | --- | --- | --- |
| V1 | **Inzichten per vak**: tijd, gemiddelde bloklengte en afrondingsgraad per vak (`StudySession.subject` bestaat al) | Studenten studeren per vak; data is er | Wekelijks | S | Geen | **P1** |
| V2 | **Wekelijks overzicht** (Inzicht-kaart + optionele lokale melding op zondag): deze week vs doel, beste blok, één suggestie voor volgende week | Terugkoppeling is een bewezen retentiemechanisme (zie Harkin et al. 2016, § 11) | Wekelijks | M | Geen (lokale melding, toestemming) | **P1** |
| V3 | **Tentamenplan 2.0**: rustdagen, gewicht per vak, herplannen als je achterloopt, "inhaalplan" ("je loopt 3 uur achter, verdeel over de komende 5 dagen") | Hoogste urgentie in het product; huidige planner verdeelt gelijkmatig (`ExamPlanner.plan`) | Dagelijks tot het tentamen | M | Geen | **P1** |
| V4 | **Tentamen-aftelwidget** en/of Live Activity als Plus-extra (widgets bestaan al in de app) | Zichtbaarheid van de deadline | Dagelijks | M | Geen (geen Screen Time-gebruik) | P2 |
| V5 | **Jaaroverzicht / semestervergelijking** (deze periode versus de vorige) | Alleen bij ≥ 1 semester gegevens; ondersteunt verlenging | Eens per periode | M | Geen | P2 |
| V6 | **PDF-studieverslag** (uren per vak) | Alleen als gebruikers erom vragen (nog onbewezen) | Laag | M | Geen; **de JSON-export blijft gratis** (gegevensportabiliteit) | P2 |
| V7 | Persoonlijke aanbevelingen ("probeer 45 min in de middag") op basis van `PersonalInsights.slots` | Nuttig, maar overlapt met een bestaande bloklengte-tip in Energie | Verandert langzaam | S | Geen | P2 (eerst overlap controleren) |
| V8 | iCloud-synchronisatie van gegevens | Behoefte onbekend; botst met "alles blijft op je toestel" | n.v.t. | L | Privacylabels en uitleg wijzigen | **Niet nu** |
| V9 | Extra thema's/app-iconen | Cosmetisch; aan de code te zien is er nu één thema (`AppStore.swift:98`) | Eenmalig | S/M | Geen | P2, laag |

**Ontwerpregels voor nieuwe Plus-functies**

1. Alles wat gratis is, blijft gratis (geen terugdraaien; het vertrouwen is het product).
2. Nieuwe functies **alleen** binnen inzicht en planning; **nooit** blokkeerregels, blokkeerlijsten, strikte modus,
   pauzetegoed of Screen Time-gerelateerde instellingen (4.10).
3. Elke functie levert wekelijkse of dagelijkse waarde, anders is een jaarabonnement moeilijk te rechtvaardigen
   (3.1.2(a), "ongoing value").
4. Plus-gegevens blijven op het toestel (consistent met de privacypositionering).

---

## 11. Gedragswetenschap (opdracht 4)

Elke techniek krijgt een **ethische toets**. Regel: *een techniek mag alleen worden gebruikt als de gebruiker er achteraf
dezelfde keuze zou maken met volledige informatie.* Bewijs voor de effecten komt uit de literatuur hieronder (via
Consensus op 12 december 2026 opgezocht); er zijn **geen Outstudy-specifieke effectmetingen**.

| Principe | Wat de literatuur zegt | Bestaat al in Outstudy | Voorstel | Ethische grens |
| --- | --- | --- | --- | --- |
| **4.1 Commitment en consistentie / implementation intentions** | Als-dan-plannen ("als ik om 19:00 thuis ben, start ik een blok van 25 min") verhogen doelbereiking aanzienlijk (d = 0,65 over 94 tests, Gollwitzer & Sheeran 2006; 642 tests, Sheeran et al. 2024) | Onboarding in 12 stappen met persoonlijk plan, vaste studietijden, eerste blok van 15 min voor wie moeite heeft met beginnen | Laat het plan als als-dan-zin zien en bevestig het ("Dinsdag 19:00: blok van 25 min voor Statistiek"); bied in Plus aan het plan automatisch te herzien | Geen schuld bij een gemist plan; het plan is van de gebruiker en altijd aanpasbaar |
| **4.2 Goal-gradient** | Mensen versnellen naarmate het doel dichterbij komt (Kivetz et al. 2006) | Weekring, voortgang naar eerste inzicht (`ProgressView` in `PersonalInsightsCard`), tentamenaftelling | Toon **echte** afstand ("nog 3 blokken en 1 dag") ook in dagen; weekdoel per vak als voortgangsbalk; tentamenkaart met uren-voortgang | Geen verzonnen tussendoelen; afstand moet kloppen |
| **4.3 Endowed progress** | Een voorsprong die echt is ("2 van 10 stappen al gezet") verhoogt volharding (Nunes & Drèze 2006; Kivetz noemt de "bonus stempels") | Onboarding schrijft antwoorden direct weg; plan staat klaar | Toon de **werkelijk** afgeronde startstappen ("Schermtijd aan ✓ apps gekozen ✓ plan gemaakt ✓") als start van het pad naar het eerste inzicht | Alleen stappen die echt zijn gedaan. **Geen** kunstmatige voorsprong zoals de 12-stempelkaart uit het onderzoek; de opdracht verbiedt nepvoortgang |
| **4.4 Loss aversion** | Verlies weegt zwaarder dan winst | Gegevens blijven altijd bewaard | **Omgekeerd gebruiken**: neem de angst weg ("Stop je met Plus, dan blijft alles bewaard") en laat zien wat men heeft opgebouwd (aantal blokken, uren) | **Nooit** dreigen met verlies van streak, gegevens of toegang; geen "je verliest…" in aanbiedingen; geen dalende tellers |
| **4.5 Sociale bewijskracht** | Gedrag van anderen beïnvloedt keuzes | Vrienden, ranglijst, Samen-tab; delen staat standaard uit | Toon vrijwillig gedeelde, echte vriendenactiviteit ("2 vrienden studeerden vandaag"); uitnodigingslink die de gebruiker zelf verstuurt; gezamenlijk blok | Geen verzonnen aantallen, geen "10.000 studenten" zonder verifieerbaar getal, geen verplichte contacttoegang, nooit een voorwaarde voor Plus (3.1.2(a)) |
| **4.6 Personalisatie** | Relevantie verhoogt acceptatie | Onboardingantwoorden bepalen standaardblok, tentamenhulp, ranglijst op Vandaag | Gebruik dezelfde antwoorden om kop en voordelen van de betaalmuur te ordenen (tentamen naar boven bij "binnen 6 weken") | Alles lokaal; geen profiel naar een server; de gebruiker kan antwoorden altijd wijzigen |
| **4.7 Autonomie en competentie (SDT)** | Keuzevrijheid en eerlijke feedback bevorderen blijvende motivatie | Strikte modus is zelf gekozen, pauzetegoed, blokkeerlijsten | Paywall met "Niet nu" even zichtbaar als de koop; feedback in het wekelijks overzicht over wat **lukte**, niet over wat mislukte | Geen schuldgevoel; geen "je loopt achter!" in rode urgentie; neutrale taal ("je zit 3 uur onder je plan") |
| **4.8 Gewoontevorming** | Voortgangsregistratie is een van de effectiefste technieken (Harkin et al. 2016, 138 studies, d+ = 0,40 voor doelbereiking) | Widgets, Live Activity, melding bij blokstart | Wekelijks overzicht als nieuw anker; vaste cue voor het volgende blok; **alle meldingen opt-in en schaars** | Geen automatisch vol-spammen; één melding per dag maximum; makkelijk uit te zetten |

### Rode lijnen (nooit doen, op elk onderdeel van het product)

- Valse schaarste, aftellende kortingsklokken, doorgestreepte referentieprijzen, "laatste kans".
- Een proef zo presenteren dat de afschrijving niet duidelijk is (FTC en Apple behandelen dit als misleidend; Apple: "bait-and-switch" kan leiden tot verwijdering).
- Opzeggen moeilijker maken dan aanmelden. Het systeemscherm is één tik weg (`PlusMoreSection`), en blijft dat.
- Vragen om een recensie of social post in ruil voor functies (3.2.2(x)).
- Gegevens of voortgang als gijzelaar gebruiken.

**Bronnen bij deze tabel:** Gollwitzer & Sheeran 2006 en Sheeran et al. 2024 (implementation intentions), Harkin et al. 2016
(monitoring goal progress), Kivetz et al. 2006 (goal gradient), Nunes & Drèze 2006 (endowed progress). Volledige
verwijzingen onder [Bronnen](#bronnen). FTC-staff report "Bringing Dark Patterns to Light" (2022) is alleen via
secundaire samenvattingen gelezen, niet in de oorspronkelijke tekst.

---

## 12. Experimenten

Algemene voorwaarden:

- **Eén variabele tegelijk**, en pas als de meting uit F8 draait (anders is er geen uitkomst).
- Met een kleine nieuwe app: trek geen conclusies uit kleine aantallen; gebruik minimaal een volledig
  tentamenseizoen als venster en vergelijk alleen vergelijkbare seizoensfasen (§ 6.3).
- **Meting zonder telemetrie** (idee voor `docs/growth-measurement.md`): omdat elke installatie bij het starten een vaste
  variant krijgt (`PlusStore.swift:38`), is het aantal toegewezen installaties per variant ongeveer
  `downloads uit App Store Connect × gewicht`. Trialstarts en aankopen per **product** staan in ASC. Dat geeft
  "trialstart per toegewezen installatie" per variant zonder SDK en zonder gebruikersgegevens (let op: herinstallatie
  geeft een nieuwe worp, dus de schatting is grof). Maak dan wel een eigen maandproduct per variant (F9).
- Eigen, lokale tellers (paywall getoond per moment, optie geselecteerd, aankoop gestart, proef gestart) horen in de
  bestaande, vrijwillig te delen samenvatting (`FunnelLog.Summary`) en zijn **de** afhankelijkheid van dit hele hoofdstuk.

### X1 — Hoofdmoment: eerste inzicht klaar versus eerste week

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een aanbod op het moment dat het eerste echte inzicht klaar is, geeft meer proefstarts die doorlopen, omdat de waarde direct zichtbaar is |
| Controle | `weeklyOverview` na 7 dagen en 3 blokken |
| Variant | `insightReady` na 10 blokken op ≥ 5 dagen (bestaande drempels); weekmoment blijft terugval |
| Doelgroep | Nieuwe installaties, willekeurig 50/50 per installatie |
| Primaire KPI | Proefstarts per toegewezen gebruiker; trial-to-paid |
| Guardrail | Opzegging in eerste 3 dagen na betaling, terugboekingen, afname van afgeronde blokken |
| Verwachte impact | Onbekend, geen baseline. Hypothese: kleinere kans op teleurstelling bij proefstart |
| Inspanning | M (nieuw moment en kaart, tests) |
| Beslissing | Variant wint als trial-to-paid hoger is zonder hogere refundquote, over minstens één tentamenseizoen. Anders terug |

### X2 — Tentamenroute in Plannen

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een vervaagd, echt voorbeeld van het dagplan direct na het toevoegen van een tentamen verhoogt Plus-interesse bij tentamengedreven gebruikers |
| Controle | Geen aanbod in Plannen |
| Variant | Kaart onder het tentamen: "Wil je weten hoeveel je vandaag nog moet doen? Plus laat het zien." met het vervaagde echte getal |
| Doelgroep | Gebruikers met een toegevoegd tentamen en zonder Plus |
| Primaire KPI | Kaarttik → paywall → proefstart |
| Guardrail | Aantal gebruikers dat het tentamen daarna verwijdert; negatieve feedback |
| Verwachte impact | Onbekend. Hoogste intentie, kleinste groep |
| Inspanning | S/M |
| Beslissing | Blijft zolang proefstarts via deze route niet lager zijn dan via het huidige pad en er geen toename van verwijderde tentamens is |

### X3 — Paywallcopy: concreet versus functienamen

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Concrete uitkomsten (§ 4.3) verhogen proefstarts per paywallbezoeker |
| Controle | Huidige copy |
| Variant | Nieuwe kop, subtitel en voordelen per moment (§ 4.2, 4.3) |
| Doelgroep | Alle paywallbezoekers, willekeurig per installatie |
| Primaire KPI | Proefstarts per paywallweergave (vereist lokale tellers) |
| Guardrail | Opzeggingen binnen 3 dagen, klachten over onjuiste beloftes |
| Verwachte impact | Onbekend, klein maar goedkoop |
| Inspanning | S (copy in 8 talen) |
| Beslissing | Pas na minimaal 1.000 paywallweergaven per arm of een voorafgesproken seizoenslengte; anders niet beslissen |

### X4 — Proefduur: 7 versus 14 dagen

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | 7 dagen levert meer trial-to-paid per start maar minder starts; 14 dagen levert meer starts maar meer verlies door vergeten |
| Controle | Jaar met 14 dagen |
| Variant | Nieuw jaarproduct met 7 dagen (zelfde prijs) |
| Doelgroep | Nieuwe installaties, 50/50 per installatie, na X1 |
| Primaire KPI | Netto proceeds na 60 dagen per toegewezen installatie |
| Guardrail | Refunds, opzeggingen in eerste week na betaling |
| Verwachte impact | Onbekend |
| Inspanning | M (nieuw product, config) |
| Beslissing | Variant wint alleen als netto proceeds per toegewezen installatie hoger is **en** refunds niet toenemen |

### X5 — Prijs (opeenvolgend)

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een jaarprijs van € 29,99 verliest minder dan 17% conversie (break-even § 6.1) en levert hogere netto proceeds |
| Controle | € 24,99 voor nieuwe abonnees |
| Variant | € 29,99 voor nieuwe abonnees; bestaande abonnees houden hun prijs |
| Doelgroep | Alle nieuwe abonnees in één periode (opeenvolgend, geen gelijktijdige test) |
| Primaire KPI | Netto proceeds per toegewezen installatie en trial-to-paid |
| Guardrail | Beoordelingen, klachten, refunds; verschil per seizoensfase |
| Verwachte impact | Onbekend; seizoenseffecten verstoren de vergelijking |
| Inspanning | S in de app, ASC-wijziging door Alessio |
| Beslissing | Alleen na X1 en X4, en alleen als de seizoensfase vergelijkbaar is. De uitkomst is een indicatie, geen bewijs |

---

## 13. Geprioriteerde codewijzigingen voor een latere implementatiethread

**Niets hiervan is in deze thread geïmplementeerd.** Elke wijziging: tests toevoegen; vertalingen in alle 8 talen
(`scripts/l10n_add.py`); `docs/plus.md` bijwerken; bestaande abonnees en aankopen niet raken; Debug-schermafbeeldingen
(`ScreenshotMode`) blijven werken.

### P0 — direct en veilig (klein, geen productkeuze)

| ID | Wijziging | Bestanden | Waarom |
| --- | --- | --- | --- |
| C1 | Herinneringsregel in drie toestanden (authorized/provisional, notDetermined, denied); `PaywallText.finePrint` uitbreiden en testen | `PaywallView.swift:76,183`, `PaywallText.swift`, `PlusTests.swift` | F2: onware belofte |
| C2 | `addExam`-subtitel corrigeren ("Tel af" is gratis); `docs/plus.md:11` bijwerken: aftellen gratis, plan/uren-doel Plus | `PaywallView.swift:99`, `docs/plus.md` | F1 |
| C3 | "Bewaard"-tekst op de slotrij en op de paywall ("Je blokken, tentamens en doelen blijven bewaard als Plus stopt") | `InsightsView.swift:124`, `PaywallView.swift` | F7, vertrouwen |
| C4 | Grace-periodecontrole: eerst reproduceren in Xcode (Billing Grace Period); pas dan `refreshEntitlements` aanpassen | `PlusStore.swift:178-186` | F10 |
| C5 | Entitlements verversen als de app actief wordt (`scenePhase`) | `FocusApp.swift` | F12 |
| C6 | Docs: voorwaardenartikel abonnement (`docs/voorwaarden.md`), Plus-regel en prijsregel in `docs/app-store-metadata.md` (richtlijn 2.3.1: alleen wat in de build zit), inzending-notities in `docs/review-notes.md`; URL-controle (F14) | docs | F13, F14 |

### P1 — hoge impact, meer werk

| ID | Wijziging | Afhankelijkheid |
| --- | --- | --- |
| C7 | Moment `insightReady` (kaart bij overgang `readiness.isReady`), configureerbaar naast `weeklyOverview`; `PaywallMoment.lockedInsight` krijgt welk inzicht | B1, X1 |
| C8 | Tentamenroute in Plannen (X2): kaart na toevoegen met echt vervaagd dagplan | B2 |
| C9 | Paywall: moment-specifieke kop/subtitel/voordelen (§ 4.2, 4.3), voordelenvolgorde via `StudyPrefs` (lokaal), Health-regel alleen met koppeling, trial-tijdlijn, twaalfmaandenregel | `Localizable.xcstrings` |
| C10 | Lokale Plus-tellers in `FunnelLog` (`paywallShown[moment]`, `planSelected`, `purchaseStarted`, `trialStarted`, `purchased`, `dismissed`), schemaversie ophogen, samenvatting uitbreiden. **Afstemmen met `docs/growth-measurement.md`** om dubbel werk te voorkomen | meet-thread |
| C11 | Billing-retry-banner en renewalInfo-status in `PlusMoreSection` | C4 |
| C12 | V1 (inzichten per vak) en V2 (wekelijks overzicht) | geen |
| C13 | V3 (tentamenplan 2.0: rustdagen, gewichten, herplannen) | `ExamPlanner` + tests |
| C14 | Maandproduct per variant (voor attributie) als variant B ooit aan gaat | F9 |

### P2 — lange termijn

C15 Helpscherm met `beginRefundRequest` · C16 Tentamen-aftelwidget/Live Activity (Plus) · C17 Jaaroverzicht en
semestervergelijking · C18 Halfjaarproduct (test) · C19 Evaluatie van `SubscriptionStoreView` als alternatief voor de
eigen paywall (HIG pleit voor een geïntegreerde, eigen stijl, dus alleen als onderhoud of lokalisatie dat rechtvaardigt) ·
C20 RetentionMessaging na versiecontrole · C21 PDF-studieverslag (JSON-export blijft gratis).

---

## Handmatig in App Store Connect (voor Alessio)

Niets hiervan is gedaan of gecontroleerd; het is een lijst voor de App Store Connect-thread
(`docs/app-store-connect-growth.md`). Controleer eerst de huidige instellingen.

| Instelling | Waar | Aanbevolen | Controle |
| --- | --- | --- | --- |
| Producten, prijzen, introductieaanbod | App > Monetization > Subscriptions | Overeenkomen met § 1.1; proef 14 dagen in alle landen | Kopen in TestFlight met Sandbox-account |
| Billing grace period | Subscriptions > Billing Grace Period | 16 dagen; kies bewust "alle verlengingen" of "alleen bestaande betaalde" | Zie F10 in Xcode |
| Family Sharing | Per product | **Uit laten** (kan niet terug) | Product in ASC |
| Prijzen per land | Subscription > Prices | Niet blind laten omrekenen voor markten met lage koopkracht | Prijspuntentabel per land |
| Small Business Program | Apple Developer > Programs | Inschrijven als niet al gedaan | Account Holder |
| Win-back offer | Subscription > Offers | Pas na goedkeuring van het abonnement | Offerdashboard |
| Offer codes | Subscription > Offers | Voor campagnes en ambassadeurs | Offerdashboard |
| Review-informatie | Per abonnement | Screenshot van de paywall + noot dat blokkeren gratis is | Review Notes |
| Voorwaarden en Privacy | App-beschrijving en Licence Agreement | URL's werken (F14) | Open ze in een browser |
| Manage Subscriptions-zichtbaarheid van variant B | TestFlight | Controleer of het productspecifiek zichtbaar is voordat B ooit aangaat | TestFlight |

---

## Open vragen

1. Is het Small Business Program aangevraagd?
2. Staat er al een abonnement in App Store Connect, en is het goedgekeurd? (Win-backaanbod hangt daarvan af.)
3. Bestaat er een lijst van universiteiten of ambassadeurs voor offer codes? (Hoort bij de marketing-thread.)
4. Draait er al een testgroep (de "100 studenten" uit `Funnel.swift`) die de lokale samenvatting kan delen? Dat is de
   enige bron van echte funnelcijfers die nu mogelijk is.

---

## Bronnen

Controledatum voor alle onderstaande bronnen: **12 december 2026**. De paginatekst is door deze thread gelezen via een
tool; bij "alleen via samenvatting" is de oorspronkelijke tekst niet volledig gelezen.

**Apple (officieel)**

- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (3.1.1, 3.1.2(a)(b)(c), 4.10, 3.2.2(x); pagina in deze sessie afgekapt na 5.2.5, 5.6 niet gelezen)
- [Apple In-App Purchase (HIG)](https://developer.apple.com/design/human-interface-guidelines/apple-in-app-purchase) (gelezen via de markdown-versie; wijzigingslog 17 september 2026)
- [Set up introductory offers (App Store Connect Help)](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-introductory-offers-for-auto-renewable-subscriptions)
- [Offering auto-renewable subscriptions](https://developer.apple.com/app-store/subscriptions/) (aanbiedingen, billing retry en grace, prijsverhogingen, analytics)
- [Set up win-back offers (App Store Connect Help)](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-win-back-offers/)
- [Manage pricing for auto-renewable subscriptions](https://developer.apple.com/help/app-store-connect/manage-subscriptions/manage-pricing-for-auto-renewable-subscriptions) (alleen via zoekresultaat samengevat)
- [Small Business Program](https://developer.apple.com/app-store/small-business-program/)
- [Enable Family Sharing for your subscriptions](https://developer.apple.com/news/?id=ksfkdwpr) (alleen via zoekresultaat samengevat)

**Wetenschappelijk (via Consensus)**

- Gollwitzer, P. M., & Sheeran, P. (2006). [Implementation Intentions and Goal Achievement: A Meta-analysis of Effects and Processes](https://consensus.app/papers/details/w:8bfd08ef-585f-47ef-9cb7-4a8cb8ed8666/?utm_source=claude_desktop). Advances in Experimental Social Psychology.
- Sheeran, P., et al. (2024). [The when and how of planning: Meta-analysis of the scope and components of implementation intentions in 642 tests](https://consensus.app/papers/details/w:57e9dd59-a540-44e6-b1e8-0b8284c6ad06/?utm_source=claude_desktop). European Review of Social Psychology.
- Harkin, B., et al. (2016). [Does monitoring goal progress promote goal attainment? A meta-analysis of the experimental evidence](https://consensus.app/papers/details/w:130eb16b-798d-467c-9b51-a9f182964b2d/?utm_source=claude_desktop). Psychological Bulletin.
- Kivetz, R., Urminsky, O., & Zheng, Y. (2006). [The Goal-Gradient Hypothesis Resurrected](https://consensus.app/papers/details/w:75d477bc-4d0b-460d-88b5-9e564b5cda98/?utm_source=claude_desktop). Journal of Marketing Research.
- Nunes, J. C., & Drèze, X. (2006). [The Endowed Progress Effect: How Artificial Advancement Increases Effort](https://consensus.app/papers/details/w:d5505197-aa8e-47c4-b722-8a674c20e207/?utm_source=claude_desktop). PsycEXTRA.

**Overig**

- FTC staff report "Bringing Dark Patterns to Light" (2022): alleen via secundaire samenvattingen (Venable, National Law Review e.a.) gelezen.
- Lehr's vuistregel voor steekproefgrootte: algemeen bekende benadering, niet aan een bron in deze sessie getoetst.

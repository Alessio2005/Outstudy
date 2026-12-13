# Meetplan: privacyvriendelijke funnel en retentie

Outstudy meet **lokaal** (alleen op de iPhone, `funnel.json` in de App Group-map). Er is geen analytics-SDK,
geen toestel-ID en geen server. Wie wil helpen, deelt zelf een anonieme samenvatting via
Instellingen > Privacy > Eerste stappen. "Alle gegevens wissen" wist de meting mee en de gewone export bevat haar.

Code: `Sources/FocusApp/Domain/Funnel.swift`. Tests: `Tests/FocusTests/OnboardingTests.swift` (`FunnelLogTests`)
en `Tests/FocusTests/FunnelRetentionTests.swift`.

## Wat er in staat (samenvatting, schema 2)

| Veld | Definitie |
| --- | --- |
| `stepsMinutesAfterFirstOpen` | Per stap het eerste moment, in minuten na de eerste keer openen. Stappen: `firstOpen`, `questionsAnswered`, `screenTimeGranted`, `appsChosen`, `onboardingFinished`, `firstBlockStarted`, `firstBlockCompleted`, `nextBlockPlanned`, `thirdBlockCompleted`, `firstPaywallViewed`, `firstPurchase`. Een stap telt alleen de eerste keer. |
| `existingUser` | Onboarding was al af vóór de meting begon. Hun onboardingstappen tellen niet mee. |
| `activatedWithin24h` | Eerste afgeronde blok binnen 24 uur na de eerste keer openen. |
| `returnedDay1/7/30` | De app werd gebruikt op precies die kalenderdag sinds de eerste keer openen (dag 0 = eerste dag). |
| `returnedWithin7Days` | Gebruikt op minstens één van de dagen 1 t/m 7. Dit is de bruikbaarste weekretentie bij kleine aantallen. |
| `thirdBlockWithin7Days` | Derde afgeronde blok binnen 7 × 24 uur (strikt minder dan 7 dagen). |
| `blocksStarted` / `blocksCompleted` | Gestarte en afgeronde blokken, inclusief vaste studietijden die buiten de app liepen. Tellers stoppen bij 9999. |
| `blocksEndedEarly` | Blokken die de gebruiker stopte, of die niet telden doordat de Schermtijd-toestemming tijdens het blok wegviel. |
| `startsFailed` | Keren dat "Start studieblok" niet lukte (geen toestemming of geen apps gekozen). |
| `medianSecondsToStart` | Mediaan van de laatste 20 keer "tik op starten tot blok actief" (gemaximeerd op 1 uur; bij een even aantal de hogere middelste waarde). |
| `onboardingReached` / `onboardingAnswered` / `onboardingSkipped` | Stapnummers 1 t/m 12 die zijn bereikt, beantwoord of overgeslagen. Sets: terug en vooruit of een herstart telt niet dubbel. Het laatste gedrag telt: wie terugkomt en alsnog antwoordt, staat als beantwoord. Nooit *wat* er geantwoord is. |
| `completedBlocksPerWeek` / `focusedMinutesPerWeek` | Afgeronde blokken en gefocuste minuten per week sinds de eerste keer openen (week 0 = dag 0 t/m 6), de eerste 12 weken. Dit is de primaire productmetric. |
| `paywall` | Tellers met vaste namen: `view.<moment>`, `plan.<yearly\|monthly>` (koopknop getikt), `purchase.<success\|successTrial\|pending\|cancelled\|unverified\|failed\|unavailable>`, `restore.<restored\|nothingFound\|failed>`. Geen bedragen, producten, transactie-ID's of tekst. |
| `paywallVariant` | Prijsvariant (`a`/`b`) bij de eerste keer dat de betaalmuur openging. |

"Afgerond" betekent hier wat de domeinregels zeggen: `AppStore.finish(completed: true)` met nog actieve
Schermtijd-blokkade, of een vaste studietijd die buiten de app volledig liep. Een blok waarvan de toestemming
tijdens het blok werd ingetrokken telt als eerder gestopt en geeft geen beloning.

## Hoe de betrouwbaarheid is geregeld

- **Idempotent**: stappen tellen alleen de eerste keer; onboardingstappen en actieve dagen zijn sets. Vaste
  studietijden worden alleen geteld als `record(_:)` ze ook als blok opslaat (dubbele melding of herstart telt niet dubbel).
- **Bestaande gebruikers**: `AppStore.updateFunnel` begint de meting altijd met `existingUser = onboardingDone`, ook als
  de eerste wijziging een blok is dat bij het openen wordt afgerond. Eerder kon zo'n gebruiker als nieuw geteld worden.
- **Achterwaarts leesbaar**: `FunnelLog` heeft een eigen `init(from:)`; een `funnel.json` van vóór schema 2 laadt gewoon.
- **Datumgrenzen**: een klok die terugloopt geeft geen negatieve dag; dagen na 60 en weken na 12 worden niet bijgehouden.
- **Privacy**: de samenvatting bevat geen datums, taken, vakken, apps, namen of toestel-ID's (getest).

## Wat bewust niet lokaal meetbaar is

- **Betaalde verlenging, opzeggen, refunds, trial-conversie over tijd**: staan in App Store Connect (Sales & Trends,
  Subscriptions). De app voegt hier geen SDK of server voor toe.
- **Retentie voorbij dag 60** en per-gebruikersvergelijkingen tussen toestellen: zonder server niet mogelijk, en bewust niet gebouwd.
- **Verschil tussen gebruikers die vragen invullen of overslaan** (sectie 2 van de opdracht): per toestel is dat
  zichtbaar (`onboardingAnswered` naast `activatedWithin24h`). Samenvoegen over toestellen kan alleen als de
  deelnemers hun samenvatting delen. Reken met de testgroep, niet met een "populatie".

## Samenvattingen verzamelen (opt-in)

1. Deelnemers delen zelf de JSON (Privacy > Eerste stappen > Deel anonieme samenvatting).
2. Plak ze in een spreadsheet; één rij per deelnemer. Sla ze niet op met een naam erbij.
3. Percentages: deel altijd door het aantal deelnemers dat de stap *kon* bereiken (onboardingstap n+1 / stap n;
   `existingUser = true` apart houden).
4. Onder ongeveer 30 deelnemers per groep zijn dit verhalen, geen cijfers. Zie `docs/experimenten.md`.

## Volgende productbeslissing

Eerst de baseline: activatie binnen 24 uur, weekretentie (`returnedWithin7Days`), `thirdBlockWithin7Days` en
`completedBlocksPerWeek` over de eerste testgroep. Pas daarna een experiment kiezen. De volgorde van experimenten
staat in `docs/experimenten.md`.

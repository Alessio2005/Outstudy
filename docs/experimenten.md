# Experimentdefinities

Regels voor elk experiment (strategie sectie 8): eerst opschrijven, dan pas bouwen. Eén experiment tegelijk in
dezelfde funnel; verander niet tegelijk onboarding, betaalmuur en prijs. Er is geen server en geen
toewijzing per gebruiker over toestellen heen, dus experimenten lopen als **voor/na per onderwijsperiode** of als
**kwalitatieve test met een kleine groep**, tenzij hieronder anders staat. Een A/B-test met te weinig gebruikers
wordt niet als bewijs gebruikt.

Metrics komen uit `docs/meetplan.md`. "Gebruiker" = geactiveerde gebruiker: eerste blok afgerond binnen 24 uur.

## E1. Herinnering voor je week (opt-in, zondag)

- **Status:** gebouwd, standaard uit (`StudyPrefs.weeklyReview`, Instellingen > Herinneringen).
- **Hypothese:** gebruikers die de herinnering aanzetten starten vaker een blok in de week erna, omdat de
  melding een rustig moment biedt om het volgende blok te plannen.
- **Segment:** geactiveerde gebruikers met minstens 1 afgerond blok.
- **Primaire metric:** afgeronde blokken per week in week n+1 ten opzichte van week n (`completedBlocksPerWeek`).
- **Guardrails:** aandeel dat de herinnering weer uitzet, meldingen uit in iOS, aandeel gebruikers dat de app
  verwijdert (App Store Connect), activatie en `returnedWithin7Days` mogen niet dalen.
- **Looptijd en steekproef:** minstens 4 weken en 30 gebruikers die de herinnering aanzetten, naast 30 die dat niet doen.
  Zelfselectie: wie de herinnering aanzet is al gemotiveerder. Lees het resultaat daarom als signaal, niet als effect.
- **Beslisregel:** doorgaan (zichtbaarder maken, bijv. na het derde blok voorstellen) als de aanzetters gemiddeld
  ≥ 0,5 extra afgerond blok per week hebben en minder dan 20% de herinnering uitzet. Terugdraaien (verbergen) als de uit-zet-rate
  ≥ 30% is of de guardrails dalen. Anders opnieuw testen met een andere tijd (bijv. het studiemoment uit de onboarding).

## E2. Voorstel voor het volgende blok na een afgerond blok

- **Status:** bestaat (`PlanNextBlockView`, tijd uit `StudyPrefs.suggestedNextBlock`). Nog niet gemeten op gebruik.
- **Hypothese:** wie na het eerste blok een volgend blok plant, haalt vaker het derde blok binnen 7 dagen.
- **Segment:** nieuwe gebruikers (`existingUser = false`) met een afgerond eerste blok.
- **Primaire metric:** `thirdBlockWithin7Days`, met de stap `nextBlockPlanned` als splitsing.
- **Guardrails:** activatie (24 uur), `blocksEndedEarly / blocksStarted`, meldingen uit.
- **Looptijd:** 4 weken, minstens 40 nieuwe gebruikers; anders alleen kwalitatief (korte gesprekken met de testgroep).
- **Beslisregel:** doorgaan als planners ≥ 15 procentpunt vaker `thirdBlockWithin7Days` halen; terugdraaien als de
  plan-stap de gebruiker vaker vroeg laat stoppen (`blocksEndedEarly` omhoog); anders opnieuw testen met een kortere flow.

## E3. Onboarding: personalisatievragen invullen of overslaan

- **Status:** geen wijziging van de 12 stappen; alleen meten (`onboardingAnswered`/`onboardingSkipped`).
- **Hypothese:** wie meer vragen beantwoordt, rondt vaker het eerste blok af.
- **Segment:** nieuwe gebruikers die de onboarding afmaken.
- **Primaire metric:** `activatedWithin24h` per aantal beantwoorde vragen (0, 1–4, 5–8).
- **Guardrails:** `onboardingFinished` (percentage dat de onboarding afmaakt) en tijd tot eerste blok.
- **Looptijd:** minstens 100 gebruikers (de testgroep van 100 studenten is hier de ondergrens). Het is een
  observatie, geen toewijzing: wie veel invult kan van nature gemotiveerder zijn. Wijzig de onboarding pas bij een
  verschil dat in meerdere groepen terugkomt, en dan als aparte, eerder omschreven test.
- **Beslisregel:** geen stap schrappen op basis van dit cijfer alleen. Een stap met > 40% overslaan én zonder verschil in
  activatie krijgt eerst betere uitleg (waarom vragen we dit en wat verandert het), niet een verwijdering.

## E4. Betaalmuurmoment (eerste weekoverzicht)

- **Status:** wacht op een baseline; niet starten voordat E1–E3 hun cijfers hebben.
- **Hypothese:** de betaalmuur na het eerste weekoverzicht (≥ 3 afgeronde blokken en ≥ 7 dagen) converteert beter dan
  een muur die alleen via de Plus-pagina bereikbaar is, zonder activatie of retentie te schaden.
- **Segment:** gebruikers die de drempels halen en geen Plus hebben.
- **Primaire metric:** aandeel dat `purchase.success`/`successTrial` bereikt per `view.weeklyOverview`.
- **Guardrails:** `returnedWithin7Days` en `completedBlocksPerWeek` van wie de muur zag, refunds en opzeggingen in
  de eerste 7 dagen na de aankoop (App Store Connect), recensies en supportmeldingen.
- **Looptijd:** één volledige onderwijsperiode (voor/na), minstens 50 betaalmuurweergaven. Geen prijswijziging en geen
  onboardingwijziging in dezelfde periode.
- **Beslisregel:** doorgaan bij een hogere conversie zonder daling van de guardrails; terugdraaien bij meer refunds of
  lagere retentie; anders opnieuw testen. Prijsvarianten pas daarna, en alleen met cijfers over kopen én behouden.

## Bewust niet gebouwd

- **"We missen je"-meldingen of streakdruk**: dit levert kort gebruik op maar werkt tegen het niet-bestraffende
  uitgangspunt. Pas overwegen als E1 laat zien dat opt-in herinneringen werken, en dan ook opt-in.
- **Een eigen A/B-toewijzingssysteem of server-side toewijzing**: hoort niet bij een local-first app zonder analytics.

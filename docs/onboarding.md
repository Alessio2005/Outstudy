# Onboarding en eerste studieblok

De onboarding heeft **dertien stappen** (build 22 voegde de optionele Apple Health-stap toe). Het is een bewuste productkeuze: de vragen
maken de app persoonlijk. Dat de personalisatie de ervaren relevantie of conversie verhoogt, is een
hypothese en geen bewezen resultaat. Daarom meten we eerst (zie `Funnel.swift`) en veranderen we de
volgorde of het aantal stappen alleen met echte data en één primaire metric.

Code: `Domain/OnboardingFlow.swift` (stappen en gevolgen, pure logica met tests) en
`Views/OnboardingView.swift` (schermen).

## De stappen en wat elk antwoord verandert

| # | Stap | Wat het antwoord doet |
|---|------|-----------------------|
| 1 | Welkom | Belofte: telefoonvrij studeren, blokkeren is gratis. |
| 2 | Opleidingsniveau | Weekdoel-suggestie (MBO/HBO 10 uur, universiteit 15, anders 5). |
| 3 | Afleiding | Naam van de eerste blokkeerlijst en de tip bij de appkiezer. |
| 4 | Grootste uitdaging | Persoonlijke tip; wie moeite heeft met beginnen krijgt een eerste blok van 15 minuten. |
| 5 | Studiemoment | Voorgesteld tijdstip van het volgende blok. |
| 6 | Blokduur | Standaardduur van een nieuw blok. |
| 7 | Weekdoel | Weekdoel van weekritme en seizoen. |
| 8 | Tentamenhorizon | Vandaag wijst op "Tentamen instellen" als er een aankomt en er nog geen is. |
| 9 | Alleen of samen | "Alleen" houdt de ranglijst van Vandaag weg. |
| 10 | Beweging | Optioneel Apple Health koppelen: toont je stappen van vandaag in een wandelring (doel 6.000). Eén knop "Ga door" die altijd naar de iOS-vraag leidt (geen "Nu niet", richtlijn 5.1.1(iv)); zonder toestemming werkt alles. Geen XP of ranglijst. |
| 11 | Jouw plan | Laat al deze gevolgen zien, inclusief waarom (zie hieronder). |
| 12 | Schermtijd | Uitleg, toestemming van iOS en apps kiezen. |
| 13 | Eerste blok | Eén taak, direct starten. |

Alle vragen zijn optioneel ("Sla over"). Geen account en geen betaalmuur vóór het eerste blok. Apple Health
is een eigen stap met uitleg vooraf en één knop "Ga door" naar de systeemvraag.

## Wat is verbeterd (Fase 2)

- **Hervatten.** De laatst bereikte stap staat in `prefs.json` (`StudyPrefs.onboardingStep`, alleen op
  het toestel, achterwaarts compatibel). Na het sluiten van de app ga je verder waar je was, met je
  eerdere antwoorden. Het eerste blok hervat alleen als blokkeren echt kan; anders bij Schermtijd
  (`OnboardingSlide.resume`).
- **Zichtbare personalisatie.** "Jouw studieplan" toont nu ook de gevolgen van tentamen- en
  ranglijstantwoord, zegt waarom het weekdoel zo is (suggestie bij je niveau) en waarom het eerste
  blok kort is. Wie alles oversloeg, ziet dat dit de standaardinstellingen zijn.
- **Waarom we het vragen.** Bij niveau en uitdaging stond niet wat het antwoord verandert; nu wel.
- **Eerlijke Schermtijd-stap.** Vóór de iOS-vraag staat wat wel en niet op slot gaat, dat Bellen en
  Berichten blijven werken en dat stoppen altijd kan. Bij een geweigerde of ingetrokken toestemming
  (iOS toont de vraag dan niet opnieuw) verschijnt "Open Instellingen" in plaats van een knop die
  niets doet. Een mislukte vraag krijgt een begrijpelijke uitleg met de technische melding eronder.
  Dezelfde logica staat op Vandaag.
- **Soepele overgang.** Het eerste blok kan alleen starten met toestemming en apps; ontbreekt dat dan
  staat er een knop "Kies apps". Lukt starten niet, dan blijft de onboarding open met de reden en
  telt het niet als afgerond (geen vals succes). Vooraf staat dat iOS een meldingsvraag toont.
  Staat het eerste blok nog open op Vandaag, dan gebruikt die kaart de persoonlijke duur en tip, en
  het startscherm opent met die duur.
- **Foutstatus.** Een melding van een vorige poging blijft niet meer hangen (`AppStore.start` begint
  schoon). Het startscherm legt uit waarom een blok niet startte in plaats van stil te sluiten, en
  tijdens een lopend blok staat een waarschuwing (bijv. mislukte achtergrondbewaking) op het scherm
  zelf, en niet pas erachter.
- **Toegankelijkheid.** De onzichtbare terugknop op stap 1 is voor VoiceOver verborgen, bij elke
  stap wordt een schermwijziging gemeld en planregels staan bij de grootste Dynamic Type-groottes
  onder elkaar.

## Bewust niet veranderd

- Het aantal stappen, de volgorde en dat alle vragen optioneel zijn.
- Schermtijd-logica, extensies, entitlements en App Groups.
- Funnel-instrumentatie (`Funnel.swift`): die staat in een aparte werkstroom.

## Handmatige tests (fysieke iPhone met Schermtijd-entitlement)

1. Nieuwe installatie: onboarding doorlopen, beantwoorden en overslaan, terug bij elke stap.
2. App sluiten (force quit) op stap 6 en op stap 11: bij het openen sta je op dezelfde stap, antwoorden
   zijn ingevuld, "x van 12" klopt.
3. Schermtijd: toestaan, annuleren in de iOS-vraag, weigeren (dan: "Open Instellingen", terugkomen,
   toestemming staat aan en de appkiezer opent), later intrekken in Instellingen.
4. Apps kiezen leeg laten, "Later" kiezen: Vandaag toont de volgende stap met je persoonlijke duur.
5. Eerste blok starten: blokkade werkt, blok sluit af, belonings- en resultaatscherm.
6. Grootste tekstgrootte (Dynamic Type AX5), VoiceOver, donkere modus en kleinste iPhone, in alle acht
   talen (of pseudo-taal).

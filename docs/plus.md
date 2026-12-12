# Outstudy Plus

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
Plus, dan blijft alles staan; alleen bewerken en de kaart op Vandaag vragen weer Plus.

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

Vertrouwensregels, allemaal in de code en deels in tests (`PaywallTextTests`):

- De **exacte prijs en de datum van de eerste afschrijving** staan in gewone tekst **direct boven de knop**:
  "Gratis tot 24 december 2026. Daarna € 24,99 per jaar, tot je opzegt."
- Prijzen komen altijd uit de App Store (`displayPrice`), nooit uit de code. Zonder geladen prijs geen knop.
- Prijsanker is een echte vergelijking: "€ 2,08 per maand" en "48% voordeliger" (t.o.v. 12 x € 3,99 = € 47,88).
  Geen doorgestreepte "van"-prijs, geen nep-aftelling, geen "nog maar 2 plekken".
- Sluitknop (xmark, VoiceOver "Sluit") altijd linksboven; vegen naar beneden sluit ook.
- Herinnering 2 dagen voor het einde van de proef (lokale melding). Staan meldingen uit, dan belooft de
  betaalmuur geen herinnering.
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

## Lokaal testen

- `StoreKit/Outstudy.storekit` bevat de drie producten (jaar A met 14 dagen gratis, jaar B, maand) in de
  Nederlandse storefront. Het Xcode-schema gebruikt dit bestand bij Run; je kunt dan kopen zonder App Store Connect.
- In Xcode: Debug > StoreKit > Manage Transactions om aankopen te wissen, proef te laten aflopen of te verlengen.
- `-plusDemo YES` (Debug) doet alsof Plus aan staat; `-plusVariant b` forceert variant B.
- Tests: `PlusTests.swift` (teksten, planner, inzichten, opslag). Kopen zelf is niet in CI te testen:
  `SKTestSession` werkt niet op de simulators van GitHub Actions (SKInternalErrorDomain Code=3). Test kopen,
  herstellen, opzeggen en het aflopen van de proef dus handmatig in Xcode en daarna in TestFlight (Sandbox).

## Voor Alessio: aanmaken in App Store Connect

Claude maakt hier niets aan. Volgorde:

1. **Overeenkomst Betaalde apps** (Business > Agreements): ondertekenen en bank- en belastinggegevens invullen.
   Zonder actieve overeenkomst laden de producten niet, ook niet in TestFlight.
2. **Abonnementsgroep** (App > Monetization > Subscriptions): referentienaam `Outstudy Plus`.
   Groepsweergavenaam per taal: "Outstudy Plus" (alle 8 talen gelijk).
3. **Abonnementen** in die groep, allebei op hetzelfde niveau (level 1):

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
6. **Billing Grace Period** (App > Subscriptions > Billing Grace Period): aanzetten, 16 dagen. De app telt een
   abonnement in respijt als actief.
7. **Review-informatie** per product: screenshot van de betaalmuur (CI maakt `paywall` in de screenshots-job) en de
   notitie: "Plus unlocks exam mode, subject goals, personal insights, trends and full history. Blocking apps
   (Screen Time) is always free and never requires a purchase."
8. **App-beschrijving** (alle talen): voeg onderaan toe "Outstudy Plus: € 24,99 per jaar (14 dagen gratis) of
   € 3,99 per maand. Verlengt automatisch tot je opzegt in je Apple-account. Voorwaarden:
   https://alessio2005.github.io/focus-ios/voorwaarden · Privacy: https://alessio2005.github.io/focus-ios/privacy".
   Of zet de standaard-EULA van Apple in het veld License Agreement. (App Review 3.1.2.)
9. **Voorwaarden** (`docs/voorwaarden.md`): een kort artikel over het abonnement (prijs, proef, automatische
   verlenging, opzeggen via Apple, terugbetaling via Apple) toevoegen voordat je indient.
10. **Privacylabels**: niet aanpassen. Aankopen blijven bij Apple en op de iPhone; Outstudy stuurt niets over Plus
    naar een server.
11. **Indienen**: de producten gaan mee met de eerstvolgende appversie ("In-App Purchases and Subscriptions" bij
    de versie aanvinken). Eerst in TestFlight testen met een Sandbox-account.

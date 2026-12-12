# Groei-implementatie: veilige fixes in de app (december 2026)

Uitwerking van de veilige P0/P1-punten uit `docs/growth-audit.md` (PR 47, §11). Alleen wat zonder productbesluit kon.
**Niets hiervan is op een Mac gebouwd of getest.** Er was geen macOS in de sessie; de GitHub Actions-build en -tests
(`ios-build.yml`) zijn de eerste echte controle. Kopen, proefperiodes en de respijtperiode zijn bovendien niet in CI te
testen (`docs/plus.md`) en moeten in Sandbox/TestFlight.

## Wat er veranderd is

| Audit-ID | Wijziging | Bestanden |
| --- | --- | --- |
| L-1 | In-app links (privacy, support, voorwaarden) en docs wijzen naar `https://alessio2005.github.io/Outstudy/…`. Bewijs: de repository heet `Outstudy` en haar homepage is `https://alessio2005.github.io/Outstudy/` met Pages aan (GitHub API). Of de pagina's live staan is niet gecontroleerd (host geblokkeerd in de sessie). | `AppLinks.swift`, docs |
| M-1 | Lokale funnel uitgebreid, schema 2: betaalmuur gezien (per moment en prijsvariant), tik op kopen (plan en variant), uitkomst van de aankoop (proef, betaald, geannuleerd, wacht op goedkeuring, niet bevestigd, mislukt), uitkomst van herstellen, prijzen laden mislukt, Schermtijd geweigerd en het hoogste onboardingscherm. Alleen tellers en minuten na eerste keer openen; geen netwerk, geen apps, tokens, taken, Apple-account of gezondheidsgegevens. Een oud `funnel.json` laadt gewoon. | `Funnel.swift`, `PlusStore.swift`, `PaywallView.swift`, `ScreenTimeManager.swift`, `OnboardingView.swift`, `FunnelView.swift`, `FocusApp.swift` |
| B-1 | De herinnering voor het einde van de proef wordt niet meer gewist als de producten niet laden. De beslissing zit in een pure functie (`TrialReminder.plan`): wissen alleen als zeker is dat ze niet meer klopt (geen proef, opgezegd, moment voorbij); onbekend betekent laten staan. Het product wordt zo nodig zelf opgehaald. | `TrialReminder.swift`, `PlusStore.swift` |
| A-1 | Het eerste onboardingblok is maximaal 25 minuten (15 bij "Beginnen"). De gekozen blokduur blijft de standaard voor alle volgende blokken. De teksten gebruiken de echte duur; "25 minuten is genoeg" op Vandaag klopt nu altijd. | `OnboardingFlow.swift` |
| B-2 | Respijtperiode: vindt `currentEntitlements` niets actiefs, dan kijkt de app naar de abonnementsstatus en telt `inGracePeriod` als Plus. Dit is alleen toevoegend: wie nu Plus heeft houdt het, er is niets afgenomen en producten, prijzen en rechten zijn niet aangeraakt. | `PlusStore.swift` |
| Privacy | De app-target heeft een eigen `PrivacyInfo.xcprivacy` met de vier verzamelde typen (User ID, Contacts, Product Interaction, Other User Content); het lege gedeelde manifest blijft voor de extensies en de widget (`project.yml` sluit het uit voor de app). De Release-build heeft een Supabase-URL, dus "niets verzameld" klopte niet meer. | `Sources/FocusApp/PrivacyInfo.xcprivacy`, `project.yml`, docs |
| Tests | `GrowthTests.swift` (funnel, herinnering, links, manifest) en aangepaste `OnboardingTests`. | `Tests/FocusTests/` |

Vier nieuwe stapnamen in de funnel zijn in acht talen vertaald (`scripts/l10n/growth-funnel.json`).

## Bewust niet gedaan

- **Uitnodigingstekst met App Store-link (X-3):** er staat geen App Store-link of app-ID in de repository en de app is nog niet
  live. Een verzonnen link delen is erger dan geen link.
- **Prijzen, product-ID's, entitlements, prijsvarianten:** niet aangeraakt.
- **Paywall-koppen per moment (P-2), tekst en knop bij geweigerde Schermtijd (N-1), reviewverzoek (R-1):** vragen UI-tekst in acht
  talen en handmatig testen op een toestel; apart doen.

## Wat een productbesluit van Alessio nodig heeft

1. **Eerste blok: 25 of 15 minuten voor iedereen?** Nu 25 (15 bij "Beginnen"). Wil je dit eerst als experiment, zet dan
   `StudyPrefs.firstBlockMaxMinutes` terug en laat een lokale vergelijking lopen.
2. **Meting naar buiten (laag 2 uit `growth-measurement.md`):** nu verlaat niets het toestel. Een opt-in anonieme teller kan pas
   na jouw akkoord en een labelwijziging.
3. **Respijtperiode in Sandbox testen** voor de eerste release; pas daarna vertrouwen op `gracePeriodTransaction()`.
4. **Positionering en prijsvariant B** (audit §12, vragen 4 en 6): blijven open tot er meetdata is.

## Wat alleen Alessio in App Store Connect kan doen

- Controleren of GitHub Pages live staat op `https://alessio2005.github.io/Outstudy/privacy`, `/support`, `/voorwaarden` en dezelfde
  URL's invullen bij App Store Connect (Support-URL, Privacy Policy URL).
- App Privacy-labels gelijk zetten aan het manifest: User ID, Contacts, Product Interaction, Other User Content (geen Email Address);
  daarna publiceren (`docs/privacy/app-privacy-labels.md` tabel 1 en 2).
- Abonnementsgroep en -producten aanmaken of controleren (ID's in `PlusConfig.swift`), Billing Grace Period aanzetten, overeenkomst
  Betaalde apps en belastinggegevens, review-informatie met paywall-screenshot.
- Na de eerste TestFlight-build: privacyrapport genereren (Xcode Organizer) en vergelijken met de labels.
- Een App Store-link of app-ID doorgeven zodra die bestaat, dan kan de uitnodigingstekst een echte link krijgen.

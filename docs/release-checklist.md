# Release-checklist (App Store, versie 1.0)

*12 december 2026. Opgesteld uit de code op `main` en de documentatie. **Niets hierin is in App Store Connect (ASC), Supabase of bij Apple
uitgevoerd of gecontroleerd door deze documentatie.** Wat ASC nu toont, weet alleen Alessio (of een audit met datum). Daarom zijn de
handmatige stappen apart gemarkeerd.*

Legenda: 👤 = handmatig door Alessio (ASC, Apple Developer, Supabase, fysieke iPhone) · 🔧 = code- of configuratiewerk in de repository (niet in
deze documentatie-PR gedaan) · ✅ = in de repository geverifieerd op 12 december 2026.

## Blokkerend vóór indienen

### A. Openbare URL's (richtlijn 2.1, 1.5, 5.1.1(i)) 👤
De app (`AppLinks.swift`) en ASC gebruiken `https://alessio2005.github.io/focus-ios/{privacy,support,voorwaarden}`. De repository heet nu
`Outstudy` en haar Pages-homepage is `https://alessio2005.github.io/Outstudy/`. GitHub Pages van een projectsite draait op het pad van de
reponaam, dus het oude `focus-ios`-pad werkt mogelijk niet meer. Dit is **niet gecontroleerd** (de sessie kon die host niet bereiken).

- [ ] 👤 Open in een browser alle drie de URL's uit `AppLinks.swift` en de varianten onder `/Outstudy/`.
- [ ] 👤 Een werkende set kiezen en **overal gelijk** zetten: `AppLinks.swift` (🔧), ASC Support-URL, Privacy Policy URL, en de abonnementsregel
  ([app-store-metadata.md](app-store-metadata.md) §3).
- [ ] 👤 Pages staat aan op branch `main`, map `/docs` (Settings > Pages) en `docs/_config.yml` is aanwezig (✅ bestand bestaat).

### B. Privacy: manifest, label en tekst
- [ ] 🔧 **Het app-manifest zegt "niets verzameld", het label zegt vier typen.** Eigen manifest voor de app-target en het gedeelde manifest
  daar uitsluiten, zie [app-store-privacy.md](app-store-privacy.md). Daarna 👤 *Generate Privacy Report* in Xcode Organizer: precies de vier typen.
- [ ] 👤 ASC > App Privacy: *Yes* met User ID, Contacts, Product Interaction, Other User Content; allemaal App Functionality, linked, geen tracking;
  *Privacy Policy URL* ingevuld. (Laatst bekend staat dit zo; zelf bevestigen.)
- [ ] 👤 Lees [privacy.md](privacy.md) na (12 december aangevuld met Samen en Apple/Google-login) en beslis of `SocialConfig.privacyVersion` (`2026-12`)
  een nieuwe waarde nodig heeft.
- [ ] 👤 Het contact- en privacyadres in de docs is een Saxion-studentenmailadres (`docs/privacy.md`, `support.md`, `voorwaarden.md`). Dit kan
  verlopen; kies een adres dat blijft werken en pas de docs en ASC aan. Dit geldt ook voor het contactadres bij App Review.
- [ ] 👤 Beoordeel het open punt over IP-adressen in serverlogs voor het label ([app-store-privacy.md](app-store-privacy.md)).

### C. Plus (alleen als Plus in deze indiening zit)
- [ ] 👤 ASC: abonnementsgroep `Outstudy Plus` met `nl.focusapp.focus.plus.yearly` en `.monthly` bestaan, met lokalisaties in 8 talen, prijzen, proef en
  reviewscreenshot. Laatst bekend aangemaakt als concept en nog niet ingediend (audit van 12 december): bevestig. De producten moeten **in
  dezelfde indiening** als de appversie ([plus.md](plus.md)). Product-ID's zijn definitief.
- [ ] 👤 Business: Paid Apps Agreement, bank en belasting actief; Billing Grace Period aan (laatst bekend: 16 dagen).
- [ ] 👤 Controleer de productkeuze: een tentamen met aftelling is gratis, eigen uren-doel en doelen per vak zijn Plus
  ([plus.md](plus.md), `PlusAccess.swift`). Pas ASC-teksten en screenshots daarop aan.
- [ ] 👤 Test de herinnering vóór de eerste betaling per meldingsstatus ([plus.md](plus.md), *Handmatig testen*, punt 5).
- [ ] 👤 Handmatig testen: kopen, annuleren, restore, verlopen proef, refund/revoke, producten niet beschikbaar, grace period. Eerst in Xcode met
  `StoreKit/Outstudy.storekit`, daarna TestFlight met een Sandbox-account. CI kan dit niet (`SKTestSession` werkt niet op de GitHub-simulators).
- [ ] 👤 Voorwaarden: er staat geen abonnementsartikel in `docs/voorwaarden.md`. Schrijf er een (laten nalezen) of gebruik Apple's standaard-EULA.
- [ ] Zit Plus **niet** mee: laat de Plus-regel uit de beschrijving en reviewnotities, en verwijder het paywallbeeld uit de screenshots.

### D. Backend (Supabase), alleen te controleren in het dashboard 👤
- [ ] Project aan (een Free-project pauzeert na 7 dagen zonder verkeer; controleer vlak vóór de review, richtlijn 2.1).
- [ ] Regio Frankfurt, plan (Free of Pro) en back-ups bewust gekozen; DPA bewaard; tweestapsverificatie aan voor beheerders.
- [ ] Edge Function secrets voor Apple- en Google-login gezet (`docs/social-login.md`); anders kan het Apple-token bij verwijderen niet worden ingetrokken.
- [ ] "Allow new users to sign up" staat **uit** (alle accounts lopen via `register` of `social-login`).
- [ ] Demo-account `review_demo` aangemaakt en nachtelijk ververst (`docs/review-notes.md`); inloggen werkt in de TestFlight-build; het wachtwoord staat alleen in ASC.
- [ ] Moderatie: wie krijgt meldingen en wordt er binnen 24 uur gereageerd (`docs/moderatie.md`)?

### E. Schermtijd en signing
- [ ] 👤 Family Controls **Distribution**-entitlement goedgekeurd voor `nl.focusapp.focus`, `.ActivityMonitor`, `.ShieldConfiguration`, `.ShieldAction`.
- [ ] 👤 Capabilities Sign in with Apple en HealthKit aan op de App ID (`project.yml` heeft de entitlements).
- [ ] 👤 **Echte blokkade testen op een fysieke iPhone** (niet in de simulator): toestemming geven, uitstellen en intrekken; lege en gevulde lijst; blok
  starten, app sluiten, terugkomen en afronden; Pomodoro-pauzes; pauzetegoed, strikte modus, noodknop; vaste tijd en dagelijkse limiet.

### F. Metadata en afbeeldingen 👤
- [ ] Besluit over positionering: [app-store-metadata.md](app-store-metadata.md) §0 (naam en ondertitel).
- [ ] Beschrijving, promotietekst, trefwoorden in alle acht talen; zes talen laten nalezen door een moedertaalspreker.
- [ ] Screenshots per taal volgens [app-store-screenshots.md](app-store-screenshots.md); FR, ES, IT, PT-BR en TR hebben geen CI-set.
- [ ] Leeftijdsclassificatie: 4+ laatst bekend; controleer de vraag *Health or Wellness Topics* en dat *Messaging and Chat* en *Social Media* op Nee staan.
- [ ] Content Rights, prijs/beschikbaarheid, DSA-handelaarsstatus, DAC7 (laatst bekend open), Small Business Program: allemaal door Alessio zelf in ASC.
- [ ] Copyright-regel kiezen. Vrijgave op **handmatig** zetten tot alles klopt.

## Automatisch (CI) vóór elke build
- [ ] ✅ Workflow *Build iOS App* slaagt: build, *Check privacy manifests* (bestaan en geldig; **vergelijkt niet met de labels**) en unit-tests.
  Dit document heeft de tests niet kunnen draaien (geen macOS); de CI-uitkomst is de eerste echte controle.
- [ ] ✅ `LocalizationTests`: alle sleutels in 8 talen (nagelopen in de catalogus: 1122 van 1122 vertaalbare sleutels).
- [ ] Handmatige start van de workflow voor screenshots en `l10n-sync` na tekstwijzigingen.
- [ ] Geen geheimen in de repository. De publishable key en het Google-client-ID in `project.yml` zijn openbaar bedoeld; een secret/service-role-sleutel
  hoort er nooit in (`SocialConfig.isPublishableKey` weigert die).

## Handmatige testmatrix (kort)
Nieuwe installatie zonder account · onboarding afronden en vragen overslaan · terug tijdens onboarding · notificaties toegestaan, niet beslist en
geweigerd · Plus actief, geen Plus, proef wel/niet mogelijk, verlopen, restore, refund · Supabase offline, uitgelogd, ingelogd, toegang geweigerd ·
export en *Alle gegevens wissen* (geen blokkades, meldingen of widgetstatus achter) · alle talen en grote tekstgroottes · donkere modus · VoiceOver.

## Open productbesluiten voor Alessio
1. Naam/ondertitel: vriendenwedstrijd of blokkade voorop? (metadata §0)
2. Tentamens: besloten in code: toevoegen gratis, uren-doel en doelen per vak Plus (plus.md). Bevestig of wijzig.
3. Zit Plus bij versie 1.0 of volgt het met een update?
4. Welk adres wordt het blijvende contact- en privacyadres?
5. Nieuwe `privacyVersion` na de privacy-aanvullingen?

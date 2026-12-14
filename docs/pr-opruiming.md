# Opruimadvies: oude draft-PR's 44 t/m 51

*Peildatum 12 december 2026. Alleen analyse: dit document is het enige bestand in zijn PR. Er is geen PR gesloten of gemerged en er is
geen andere code of documentatie gewijzigd. Alle PR's 44 t/m 55 staan open en zijn Draft. Gelezen zijn de volledige diffs van 44 t/m 51
en de code en documentatie van 52 t/m 55 waar die overlappen. Er is niets gebouwd of op een toestel getest; "vervangen" betekent hier
dat de vervangende wijziging in een andere open PR staat, **niet** dat ze al op `main` staat.*

Bronplan: `OUTSTUDY_VERVOLGPLAN.md`, sectie 4 (Fase 6) en sectie 3 (besluiten A t/m E).

## 1. Overzicht en advies

| PR | Inhoud | Uniek of vervangen | Advies |
|---|---|---|---|
| **44** Marketingplan | `docs/marketing-plan.md` (476 r.) | Volledig uniek | **Later reviewen**, apart mergen na besluit B (positionering) |
| **45** Analytics-/A/B-testplan | `docs/growth-measurement.md` (702 r.) | Laag 1 en 4 experimenten **vervangen door 54**; rest uniek | **Samenvoegen (uitkleden) in `docs/experimenten.md` na 54, daarna sluiten** |
| **46** ASC-groeiplaybook | `docs/app-store-connect-growth.md` (395 r.) | Voor een deel overlap met 51 en 55; operationele rest uniek | **Reviewen na 55**; tabel met tegenstrijdigheden schrappen |
| **47** Growth-audit | `docs/growth-audit.md` (472 r.) | Bevindingen grotendeels opgepakt in 50, 52, 53, 54, 55 | **Sluiten als vervangen**, open punten overgenomen in sectie 4 hieronder |
| **48** ASO-strategie | `docs/aso-strategy.md` (831 r.) + `scripts/aso_check.py` | Strategie uniek; metadata per taal overlapt met 55; naam-advies botst met besluit B | **Samenvoegen na 55** (strategie ja, per-taaltekst en naam nee); checker alleen als het formaat aansluit |
| **49** Plus-groeistrategie | `docs/plus-growth-strategy.md` (705 r.) | C1 t/m C4 en C10 vervangen door 52 en 54; strategie en productkeuzes uniek | **Samenvoegen/inkorten na 52 en 54**, geen tweede bron naast `docs/plus.md` |
| **50** Groei/funnel/manifest/paywall | 23 bestanden, code | Funnel, herinnering, respijt vervangen door 52 en 54; **manifestfix en links uniek** | **Niet mergen.** Manifestfix + manifesttests apart overnemen; rest sluiten als vervangen |
| **51** Live ASC-audit + iPhone-only | `docs/asc-live-audit.md` + `project.yml` | Audit uniek (bewijs van live stand); `project.yml`-wijziging deels overbodig | **Audit reviewen en bewaren** (of als bewijsstuk samenvatten); `project.yml` **niet** overnemen zonder apart besluit |

Volgorde: eerst de integratie van 52, 53, 54, de privacyfix en 55 uit het plan. Pas daarna 45, 48, 49 en 46 inkorten, en sluiten
in de volgorde 47, 50, 45, 49, 48, 51 zodra de bijbehorende inhoud op `main` staat.

## 2. Per PR

### PR 44: Marketingplan (studenten, verwijzing, Apple Ads)

- **Uniek:** TikTok/Instagram-formats en zes scripts, ambassadeursprogramma, verwijzing (offer codes en campagnelinks als
  attributie zonder tracking), Apple Ads-opzet met rekensom (LTV/CAC), In-App Events-kalender, 90-dagenplan.
- **Al vervangen:** niets. Er is in 52 t/m 55 geen marketingdocument.
- **Let op bij review:**
  - Het plan noemt zelf dat de uitnodigingsflow geen App Store-link heeft (`focusblok://invite/CODE`) en dat er nog geen App Store-URL is.
    Dat is een codepunt dat in geen enkele PR is opgelost (zie sectie 4, punt 6).
  - Het plan gaat uit van `focus-ios`-URL's en van "Saxion Deventer"; beide hangen af van besluit E.
  - Het bevat vijf eigen vragen aan Alessio (budget Apple Ads, ambassadeursvergoeding, referralbeloning, eigen domein, eerste markt).
    Besluit B en E beantwoorden het domein- en markt-deel indirect.
  - Marktgemiddelden zijn gelabeld als extern/aanname; de plan-auteur kon sommige bronnen niet openen. Cijfers niet overnemen zonder controle.
- **Advies:** laten staan als Draft en later reviewen, na besluit B. Geen releaseblokker. Eventueel apart mergen als `docs/marketing-plan.md`.
- **Overnemen voor sluiten:** n.v.t. (niet sluiten).

### PR 45: Analytics- en A/B-testplan

- **Vervangen door PR 54** (`docs/meetplan.md`, `docs/experimenten.md`, `Funnel.swift` schema 2, `FunnelRetentionTests`):
  - de lokale meting (laag 1): onboarding bereikt/beantwoord/overgeslagen per stap, paywalltellers (`view.<moment>`, `plan.*`, `purchase.*`, `restore.*`),
    mislukte start, vroegtijdig gestopt blok, D1/D7/D30, `completedBlocksPerWeek`;
  - KPI-definities voor activatie binnen 24 uur en derde blok binnen 7 dagen, en `existingUser` apart houden;
  - een eerste set experimenten (E1 t/m E4) met beslisregels.
- **Uniek (niet in 54):**
  1. **Steekproef- en bewijsregels**: tabel n per variant (§8.1), Wilson-intervallen voor 100 testers (§8.2), bewijsniveaus *Aanwijzing / Onderbouwd / Onbeslist*
     en beslisregels A (Apple PPO), B (in-app A/B), C (kleine instroom) in §9.1. `docs/experimenten.md` in 54 heeft alleen losse minimumaantallen.
  2. **Store-listing-experimenten** (PPO, §9.3) en prijs/paywall-experimenten P1 t/m P6 (§9.5). 54 heeft alleen E4 (paywallmoment).
  3. **Mapping naar Apple-metrics** (21 stappen, stappen 1-3 en 19-21 uit ASC, §5) en "wat ASC zelf levert, en wat niet" (§4).
  4. **Laag 2** (vrijwillige anonieme totalen naar eigen Supabase, §6) met het open AVG-art. 8-punt voor gebruikers onder 16, en **Bijlage A**
     (checklist voordat een SDK of externe dienst wordt toegevoegd). Alessio heeft hier nog geen besluit over genomen; 54 bouwt het bewust niet.
- **Verouderd:** §3.3 (tegenstrijdigheden "dag 1 en 7" tegenover "1, 7 en 30", "geen paywallmeting") beschrijft `main` van vóór 54 en 55.
  Eventnamen (`first_block_started` enzovoort) wijken af van de stapnamen in 54 (`firstBlockStarted`); als beide blijven bestaan raken lezers in de war.
- **Advies:** niet integraal mergen. Na merge van 54: de stukken 1, 2 (alleen als experiment-ontwerp), 4 en Bijlage A overnemen in
  `docs/experimenten.md` (of een aparte bijlage), met de eventnamen uit 54. Daarna PR 45 sluiten als vervangen met verwijzing naar die plek.
- **Overnemen voor sluiten:** punten 1 en 4 (minimaal); punt 2 en 3 als er een experimenteerfase komt.

### PR 46: App Store Connect groei-playbook

- **Uniek:** per-instelling-advies voor ASC: Small Business Program (85% in plaats van 70%), abonnementsstructuur (niveaus, introductie-aanbod,
  offer codes, win-back, Family Sharing, Billing Grace Period, prijswijzigingen), Product Page Optimization en Custom Product Pages (§4),
  meting zonder tracking (campagnelinks, Subscription Analytics, §6), review-informatie, lancering (handmatige release, `requestReview`).
- **Overlap:** `docs/release-checklist.md` en `docs/plus.md` in PR 55 bevatten dezelfde blokkerende punten (URL's, privacy, Plus, Supabase, Schermtijd,
  metadata). De sectie "Tegenstrijdigheden" (T1 t/m T16) is voor een groot deel achterhaald: T1/T2/T10 (8 talen, ondertitels, beschrijving) zijn
  in 55 bijgewerkt; T5/T6 (manifest, respijt) worden opgepakt in de privacyfix en PR 52; T11 (Apple/Google-login in review-notes) is in 55 verwerkt;
  T16 (variant B met dezelfde naam) geldt nog.
- **Niet (of nauwelijks) elders behandeld, wel nuttig:** Small Business Program (55 noemt het alleen als regel in de checklist, 51 meldt agreements, bank en belasting als actief,
  DSA in review en DAC7 open, maar niet dit programma), `PurchaseIntent`/promoten van aankopen (T7, geen code in geen enkele PR), `requestReview` (geen code in geen enkele PR).
- **Advies:** reviewen na PR 55. Daarbij sectie 2 (tabel T1 t/m T16) en de "tien dingen" schrappen of verwijzen naar de release-checklist,
  en alleen de operationele secties (§4, §5, §6, §9) behouden. Geen releaseblokker.
- **Overnemen voor sluiten:** n.v.t. (niet sluiten).

### PR 47: Growth-audit

- **Status van de bevindingen** (de audit zelf adviseerde een volgorde; hier de stand volgens de open PR's):

| Audit-ID | Onderwerp | Waar opgepakt | Open |
|---|---|---|---|
| L-1 | In-app URL's `focus-ios` → `Outstudy` | alleen PR 50 (`AppLinks.swift`) | Ja: besluit E, bereikbaarheid niet gecontroleerd; PR 55 laat `focus-ios` staan |
| L-2 | Abonnementsartikel in `voorwaarden.md` | nergens (55 noemt het als open punt) | Ja |
| L-3 / L-4 | Review-notes en metadata rechtzetten | PR 55 | Nee, na merge van 55 |
| M-1 | Paywall-/aankooptellers in de funnel | PR 54 (en een eerdere versie in 50) | Nee, na merge van 54 |
| B-1 | Herinnering einde proef niet wissen | PR 52 (`TrialReminder`) en een eerdere versie in 50 | Nee, na merge van 52 |
| B-2 | Respijtperiode | PR 52 (`isInGracePeriod`) en een eerdere versie in 50 | Sandbox-test blijft nodig |
| A-1 | Eerste blok maximaal 25 minuten | alleen PR 50 (`firstBlockMaxMinutes`) | **Ja**: PR 53 heeft geen bovengrens, alleen 15 min bij "Beginnen" |
| N-1 | Schermtijd/meldingen weigeren in mensentaal | PR 53 (Schermtijd-stap), deels 52 (meldingen op de paywall) | Controleren in review |
| P-1 | Weekoverzicht belooft inzicht dat er nog niet is | nergens | **Ja**: zie PR 49 (B1) |
| R-1 | `requestReview` | nergens | Ja |
| T-1 | Tests op `AppLinks` | alleen PR 50 (`PublicLinksTests`) | Ja, samen met besluit E |
| X-1 t/m X-5 | Plus-kaart na tentamen, studieherinnering, universele uitnodigingslink, semesterpas, prijstest | nergens (E1 in 54 is wekelijks, niet dagelijks) | Lange termijn |

- **Advies:** sluiten als vervangen. De audit beschrijft de toestand van `main` op 11 december en zou na de merge van 52 t/m 55 een
  tegenstrijdige tweede bron zijn. Sectie 4 hieronder neemt de open punten (A-1, P-1, R-1, L-1/T-1, L-2) over; de branch blijft bestaan voor naslag.
- **Overnemen voor sluiten:** de open punten uit de tabel hierboven (staan in sectie 4).

### PR 48: ASO-strategie en metadata (8 talen) + `scripts/aso_check.py`

- **Uniek:** marktanalyse en concurrenten (§4), zoekwoordstrategie met intentieclusters (§6), screenshotstoryline (§8), app-preview en icoon (§9),
  PPO/CPP-volgorde (§10), en een validatiescript dat limieten afdwingt (naam 30, ondertitel 30, promotie 170, trefwoorden 100 **bytes**,
  zodat é/ü/ş/ı dubbel tellen).
- **Overlap met PR 55:** `docs/app-store-metadata.md` (per taal voorstel, acht talen) en `docs/app-store-screenshots.md`. PR 55 is bewust voorzichtiger:
  het adviseert de naam te behouden en kiest NL-ondertitel `Apps blokkeren om te studeren`.
- **Botsing met besluit B:** PR 48 stelt een zoekwoordnaam per taal voor (bijvoorbeeld `Outstudy: Study App Blocker`) en schrapt `Outstudy: Focus vs Friends`.
  Besluit B (voorstel) is de naam behouden en alleen de ondertitel aanpassen. Ook de Engelse naam bevat "App Blocker", dat PR 48 zelf als risico noteert.
- **Live stand (PR 51):** de trefwoorden voor NL, EN, FR en IT zijn op 12 december al in ASC aangepast ("focus" vervangen door "student"), en de naam
  `Outstudy: Focus vs Friends` en de ondertitel `Studeer meer dan je vrienden` staan er nog. PR 48 §7 beschrijft dus een andere uitgangssituatie dan PR 55.
- **Checker:** `aso_check.py` leest alleen codeblokken met info-string `aso locale=<code>` uit `docs/aso-strategy.md`. Als dat document niet wordt gemerged, of
  het formaat in PR 55's metadata anders is (dat is het: gewone lijsten), werkt het script niet. Overnemen betekent dus óf het script aanpassen aan 55's formaat
  óf de blokken behouden.
- **Advies:** samenvoegen na PR 55. Behouden: §3 (hoe de store zoekt), §4 (markt, na handmatige controle door Alessio, zie zijn checklist), §6, §8, §10. Niet overnemen:
  de naamkeuze (tot besluit B er is) en de per-taalteksten in §7 (55 is de bron). Checker alleen als iemand hem onderhoudt.
- **Overnemen voor sluiten:** de bytes-telling voor trefwoorden en de lijst met te controleren claims (§2) als checkpunt in `docs/release-checklist.md`.

### PR 49: Plus-groeistrategie

- **Vervangen door PR 52 en 54:**
  - C1 (herinnering in drie standen) → `TrialReminder.Promise` in 52 (`.scheduled`, `.asksAfterStart`, `.none`);
  - C2 (tentamen-subtitel: "Tel af" is gratis) → `PlusAccess` in 52 (`examCountdown` gratis; uren-doel, dagkaart en vakdoelen Plus);
  - C4 (respijtperiode) → 52 (`isInGracePeriod`, revoked-pad);
  - C10 (lokale Plus-tellers) → 54 (`paywall`-tellers, `paywallVariant`).
- **Uniek en niet in 52 t/m 55:**
  1. **B1: Plus-aanbod verplaatsen naar "eerste inzicht klaar"** (10 blokken op 5 dagen) in plaats van na 3 blokken en 7 dagen. Dit is het
     grootste argument in het document (belofte-gat) en geen enkele PR pakt het op; `docs/plus.md` in 55 beschrijft nog het weekoverzicht-moment.
  2. Prijs-, proef- en churnanalyse (§6 t/m §9): rekenkunde jaar tegenover maand, 7 tegenover 14 dagen proef, niet nu twee jaarprijzen tegelijk testen.
  3. Waardevoorstellen (V1 t/m V3), gedragsregels ("rode lijnen"), experimenten X1 t/m X5, `beginRefundRequest`, win-back.
  4. **C5** (entitlements verversen bij `scenePhase`): 52 raakt `scenePhase` (4 verwijzingen tegenover 2 op `main`); handmatig controleren of dit C5 dekt.
- **Botsing met PR 55:** `docs/plus.md` in 55 zet de tentamenaftelling in de Plus-kolom en beschrijft de afwijkingen van `main`. Na 52 is dat onjuist (zie sectie 3).
- **Advies:** inkorten tot één kort document met alleen de niet-overlappende strategie (1, 2, 3), pas nadat 52 en 54 op `main` staan; de rest hoort in `docs/plus.md`
  en `docs/experimenten.md`. Geen dubbele bron van waarheid. Het productbesluit B1 apart aan Alessio voorleggen.
- **Overnemen voor sluiten of inkorten:** B1 en B3 uit de besluitentabel, de prijs/proef-onderbouwing (§6 en §8), en de lijst "Handmatig in ASC" (sluit aan op 46 en 55).

### PR 50: Groei, funnel, manifest, paywall (23 bestanden)

- **Vervangen door 52, 53, 54:** `Funnel.swift` (schema 2, paywalltellers: 54 heeft dezelfde ideeën uitgebreider en met migratie-/idempotentietests),
  `TrialReminder`/`PlusStore` (52), respijtperiode (52), `PaywallView`, `OnboardingView`, `FocusApp`, vertaalbestand `growth-funnel.json` (54 `retention.json`),
  `FunnelView`. De funnelcode in 50 en 54 wijzigt dezelfde bestanden op verschillende wijze; **PR 50 en 54 conflicteren** en mogen niet allebei worden toegepast.
- **Uniek en nog nodig:**
  1. **`Sources/FocusApp/PrivacyInfo.xcprivacy`** met de vier typen (User ID, Contacts, Product Interaction, Other User Content), plus de `project.yml`-wijziging die
     `Sources/Shared/PrivacyInfo.xcprivacy` van de app-target uitsluit. Dit is Fase 4. De wijziging is klein, maar controleer de categorieën tegen de
     feitelijke netwerkcode (het manifest in 50 noemt zelf geen e-mailadres).
  2. **`PrivacyManifestTests`** (drie tests: app-manifest met de vier typen en geen tracking, extensies houden het lege gedeelde manifest, app bundelt niet beide). Dit
     is precies de CI-controle die Fase 4 vraagt en gaat verder dan "bestand bestaat en is geldige plist".
  3. **`AppLinks.swift` → `…/Outstudy/…`** en `PublicLinksTests`. Niet overnemen vóór besluit E: de bereikbaarheid van de nieuwe URL's is door niemand gecontroleerd
     en het oude pad `focus-ios` staat nog in de ASC-velden (51).
  4. **Eerste blok maximaal 25 minuten** (`firstBlockMaxMinutes`) met tests. PR 53 heeft dit niet. Dit is een productbesluit (audit A-1, vraag 5), geen veilige fix.
  5. `ScreenTimeManager.onAuthorizationDenied` voor de funnel: 54 telt mislukte starts (`startsFailed`); controleer of "toestemming geweigerd" daarmee voldoende gedekt is.
- **Overlap in documentatie:** 50 wijzigt `docs/app-store-privacy.md`, `docs/privacy/app-privacy-labels.md`, `docs/app-store-compliance.md`, `docs/app-store-metadata.md`,
  `docs/plus.md` en README; 55 herschrijft dezelfde bestanden. `docs/growth-implementation.md` (nieuw in 50) beschrijft een tussenstand en zou na sluiten niet kloppen.
- **Advies:** niet integraal mergen en niet reviewen als geheel. Fase 4: nieuwe kleine PR vanaf `main` met punt 1 en 2 (bestanden kopiëren, `project.yml` en README-regel).
  Punt 3 en 4 alleen na een apart besluit. Daarna sluiten als vervangen.
- **Overnemen voor sluiten:** punt 1 en 2 (verplicht), punt 3 en 4 (alleen bij besluit), `docs/growth-implementation.md` niet.

### PR 51: Live ASC-audit en iPhone-only

- **Audit (`docs/asc-live-audit.md`):** uniek en het enige bewijs van de feitelijke ASC-stand op 12 december: abonnementsgroep en twee producten aangemaakt als concept
  (€ 24,99 met 2 weken proef, € 3,99), respijtperiode 16 dagen, handmatige vrijgave, Paid Apps Agreement actief, DSA in review, DAC7 open, content rights, privacylabels met
  de vier typen, geen build gekoppeld, screenshots alleen NL/EN/DE. Het document zegt zelf dat het live stand beschrijft en dat vóór de wijzigingen van de sectie 0 gelezen is,
  dus datum-gevoelig. Het vermeldt dat review-contactgegevens en demo-wachtwoord niet zijn opgenomen.
- **PR 55** stelt expliciet dat het ASC niet kan bewijzen; 51 is daar het tegenwicht. Aan te raden: in de release-checklist per punt naar 51 verwijzen met datum, en 51 vóór
  indienen opnieuw handmatig controleren.
- **`project.yml` (`TARGETED_DEVICE_FAMILY: "1"` per target):** `main` heeft dit **al** op projectniveau (`project.yml` regel 16, `settings.base`), en
  `docs/aso-strategy.md` (48) noemt de app "alleen iPhone". De toevoeging in 51 herhaalt de waarde voor de app, widget en drie extensies. Of XcodeGen dit
  per target anders instelt (zoals het commentaar claimt) is niet geverifieerd. Het is dus geen nieuw productbeleid, hooguit een versterking.
- **Botsing met 50:** beide wijzigen `project.yml`, maar op andere plekken (50 bij de bronnen van de app-target, 51 per target); samen waarschijnlijk geen tekstueel conflict.
- **Advies:** audit behouden (reviewen op actualiteit, desnoods herdateren, mergen als `docs/asc-live-audit.md` of samenvatten). `project.yml` **niet** overnemen met de audit;
  eerst besluit over iPhone-only. Volg dan sectie 5.
- **Overnemen voor sluiten:** niets als de PR wordt gemerged; anders de audit samenvatten in `docs/release-checklist.md`.

## 3. Wat in PR 52 t/m 55 niet klopt met elkaar (gevonden tijdens deze vergelijking)

1. **PR 55 `docs/plus.md` beschrijft `main`, niet 52.** De Plus-tabel zet "Tentamenmodus: aftelling, uren-doel, plan per vak" in de Plus-kolom en
   het stuk "Bekende afwijkingen op `main`" noemt de twee tentamenroutes, de herinneringsbelofte bij `.notDetermined` en het ontbreken van respijtcontrole als open.
   Na 52 (aftelling gratis, `PlusAccess`) is dat onjuist en tegenstrijdig met besluit A. In het plan staat dit al als "55 laatste"; dit bevestigt het.
2. **PR 55 `DocsTests` en PR 54.** `testPlusDocSeparatesLocalFunnelFromMissingPaywallMetering` eist de zin "geen meting van de betaalmuur" in `docs/plus.md`. Zodra 54
   gemerged is, klopt die zin niet meer; de test dwingt dan een onware claim af of faalt na een correcte aanpassing.
3. **Wie bezit `docs/plus.md`?** 52 (58 regels), 54 (8 regels) en 55 (92 regels) wijzigen alle drie hetzelfde bestand. Dat is de verwachte conflictplek uit het plan.
4. **PR 55 en de privacyfix.** `release-checklist.md` en `app-store-privacy.md` in 55 noemen het eigen app-manifest als open 🔧-punt. Dat moet na Fase 4 worden bijgewerkt.
5. **Naam en positionering.** 51 (live: `Outstudy: Focus vs Friends`), 48 (zoekwoordnaam) en 55 (behouden, ondertitel `Apps blokkeren om te studeren`) wijzen in
   drie richtingen. Besluit B is nodig vóór 48 of 55 verder kan.
6. **Overgebleven code-/productgaten zonder PR:** uitnodigingstekst zonder App Store-link (44, 50 "bewust niet gedaan"), `requestReview` (46, 47), `PurchaseIntent` (46),
   Plus-aanbod bij "eerste inzicht klaar" (49), eerste-blok-cap (50), voorwaarden-artikel abonnement (47, 51, 55).

## 4. Wat overgenomen moet worden vóór het sluiten

| Van | Wat | Waarheen | Voorwaarde |
|---|---|---|---|
| 50 | `PrivacyInfo.xcprivacy` (app) + `project.yml`-uitsluiting + README-regel | Nieuwe kleine PR (Fase 4) | Categorieën controleren tegen Release-code, privacyverklaring en ASC-labels |
| 50 | `PrivacyManifestTests` | Zelfde PR | Aanpassen aan definitief bestandspad |
| 50 | `AppLinks` → `Outstudy` + `PublicLinksTests` | Eigen PR of in dezelfde | Alleen na besluit E en bereikbaarheidscontrole |
| 50 | `firstBlockMaxMinutes` (25) | Apart besluit, eventueel op 53 | Productbesluit: cap ja/nee, ook voor 15 min "Beginnen" |
| 45 | §8, §9.1 en Bijlage A (en eventueel §4, §6) | `docs/experimenten.md` | Na merge van 54, eventnamen gelijkgetrokken |
| 47 | Open punten uit sectie 2 (A-1, P-1, R-1, L-1, T-1, L-2) | Dit document / releasechecklist | Voor het sluiten |
| 48 | Bytes-telling trefwoorden, claimcontrole (§2) | `docs/release-checklist.md` | Na 55 |
| 49 | B1, prijs/proef-onderbouwing, lijst "Handmatig in ASC" | Ingekort document of `docs/plus.md` | Na 52 en 54 |
| 51 | Audit als bewijsstuk | `docs/asc-live-audit.md` (mergen) of samenvatting in 55 | Datering, hercontrole voor indienen |
| 51 | `TARGETED_DEVICE_FAMILY` per target | **Niet** automatisch | Besluit iPhone-only (sectie 5) |

Sluitreactie per PR (bij het sluiten): noem het bestand en de PR waar de vervanging staat, en dat de branch bewaard blijft.

## 5. Voorstel: iPhone-only als aparte beslissing

Het vervolgplan wil dat iPhone-only bewust wordt besloten. Feiten uit de repository:

- `main` heeft `TARGETED_DEVICE_FAMILY: "1"` op projectniveau; de app is de facto iPhone-only (`IPHONE.md` bestaat, 55 past dit bestand lichtjes aan).
- 51 voegt dezelfde waarde per target toe als vangnet tegen iPad-screenshotseisen in ASC.
- Het kost niets om iPad uit te sluiten als er geen iPad-ontwerp is; het sluit iPad-gebruikers (studenten gebruiken vaak een iPad) uit en is moeilijk
  terug te draaien voor bestaande installaties.

Voorstel: besluit eerst "alleen iPhone voor 1.0, iPad later bekijken". Neem de per-target-instelling alleen over als een Archive of ASC toch iPad aanbiedt.
Controleer dat met `xcodebuild -showBuildSettings` op de gegenereerde projecten, niet op het commentaar in 51.

## 6. Besluitenlogboek (productbesluiten A t/m E)

Alle vijf zijn **voorstel, wacht op bevestiging door Alessio**. Er is niets besloten en niets in de code of in ASC gewijzigd.

| # | Besluit | Voorstel (uit het vervolgplan) | Status | Wat de PR-vergelijking toevoegt |
|---|---|---|---|---|
| A | Tentamens: basis gratis, geavanceerde planning Plus | Aftelling (vak, datum) gratis; uren-doel, plan per vak, dagelijkse actiekaart, vakdoelen Plus; lezen en verwijderen altijd gratis; alle routes dezelfde regel | **Voorstel, wacht op bevestiging door Alessio** | 52 implementeert dit; 49 (B2) en 55 (`plus.md`) beschrijven het anders. 55 moet na 52 worden aangepast |
| B | Naam en positionering | Naam Outstudy behouden; alleen ondertitel/positionering aanpassen; belofte: afleidende apps blokkeren tijdens een studieblok; vrienden secundair | **Voorstel, wacht op bevestiging door Alessio** | 48 wil een zoekwoordnaam per taal; 51 toont de live naam `Outstudy: Focus vs Friends`; 55 bewaart de keuze |
| C | Plus in 1.0 | Alleen als de volledige betaalstroom vóór indiening handmatig is getest; anders Plus uit of naar later; gratis kern moet zelfstandig compleet zijn | **Voorstel, wacht op bevestiging door Alessio** | 51: producten staan als concept in ASC en zijn niet ingediend; respijt, restore, revoke zijn niet in Sandbox bewezen |
| D | Privacyversie | `SocialConfig.privacyVersion` alleen verhogen bij materiële wijziging van de verklaring of nieuwe gegevens/doelen; nu `2026-12` (verifiëren in code) | **Voorstel, wacht op bevestiging door Alessio** | De privacyfix verandert het manifest, niet noodzakelijk de verklaring; 55 vraagt om beoordeling. Ook 54 (account-export) kan de verklaring raken |
| E | URL's en contactadres | Eén werkende URL-set (privacy, support, voorwaarden) in `AppLinks.swift`, GitHub Pages, ASC en abonnementsinfo; één blijvend contactadres | **Voorstel, wacht op bevestiging door Alessio** | 50 wijzigt de links naar `Outstudy`; 51 toont `focus-ios` live in ASC; niemand heeft de bereikbaarheid kunnen controleren |

**Extra voorstellen die uit deze analyse volgen (ook nog niet besloten):**

- **F. Plus-aanbod bij "eerste inzicht klaar"** (49 B1): voorstel, wacht op bevestiging door Alessio.
- **G. Eerste onboardingblok maximaal 25 minuten** (50, audit A-1): voorstel, wacht op bevestiging door Alessio.
- **H. iPhone-only voor 1.0** (51, sectie 5 hierboven): voorstel, wacht op bevestiging door Alessio.

## 7. Beperkingen van dit advies

- Alles komt uit het lezen van diffs en documenten van 12 december 2026. Geen build, geen test, geen toestel, geen ASC- of Supabase-toegang.
- Regelaantallen en "vervangen" volgen de open PR-branches. Als 52 t/m 55 veranderen, klopt de vergelijking niet meer. Controleer vóór het sluiten van een PR opnieuw
  of de vervanging op `main` staat.
- Of `TARGETED_DEVICE_FAMILY` per target nodig is, en of de URL's werken, is niet vastgesteld.

# Audit: funnel, retentie, gegevensbeheer en Supabase

Datum van de audit: 2026-12-12, op commit `4549c6c` (main). Scope: `Funnel.swift`, retentie en herinneringen,
export en wissen (sectie 10), Supabase/RLS (rapport, geen migraties).

**Wat is niet geverifieerd.** In de omgeving van deze audit is geen Swift-toolchain, geen Xcode en geen toegang tot
de Supabase-database. Er is dus niet gebouwd en er zijn geen tests uitgevoerd; code en tests zijn met de hand
nagelopen. CI (`Build iOS App`) moet de build en tests bevestigen. Supabase is alleen op de SQL-bestanden gelezen.

## Funnel en retentie

| # | Prio | Bevinding | Actie |
| --- | --- | --- | --- |
| F1 | P2 | Een bestaande gebruiker wiens eerste meting een afgerond blok was (bij het openen, vóór `noteAppOpened`) werd als nieuwe gebruiker (`existingUser = false`) gemeten. | Opgelost: `AppStore.updateFunnel` begint de meting altijd met `existingUser = onboardingDone`. |
| F2 | P2 | Vaste studietijden die buiten de app liepen telden niet als gestart of afgerond blok, dus activatie en derde blok werden onderschat. | Opgelost in `AppStore.record(_:)`, achter de bestaande dubbeltellingscontrole. |
| F3 | P2 | Geen meting van eerder gestopte blokken of mislukte starts, terwijl de opdracht daar om vraagt. | Toegevoegd: `blocksEndedEarly`, `startsFailed`. |
| F4 | P2 | Onboarding: geen cijfers per stap (bereikt, beantwoord, overgeslagen). | Toegevoegd als sets (idempotent); de 12 stappen zelf zijn niet gewijzigd. |
| F5 | P2 | Een klok die terugloopt kon een negatieve actieve dag opslaan. | Opgelost. |
| F6 | P2 | Retentie alleen op exact dag 1/7/30; bij kleine groepen te streng. | Toegevoegd: `returnedWithin7Days`, `thirdBlockWithin7Days`. De strikte dagen blijven. |
| F7 | P2 | Primaire productmetric (afgeronde blokken per week) was niet af te leiden. | Toegevoegd: `completedBlocksPerWeek`, `focusedMinutesPerWeek` (eerste 12 weken). |
| F8 | P2 | Geen meting van betaalmuur en aankoop. | Toegevoegd als tellers met vaste namen via `PlusStore.onFunnelEvent` (alleen lokaal). |
| F9 | P2 | Een nieuwe versie van `FunnelLog` met extra velden had het bestaande `funnel.json` onleesbaar gemaakt (synthesized `Codable`, `AppStore.read` zet zo'n bestand weg). | Voorkomen met een eigen `init(from:)`; getest met een oud bestand. |
| F10 | Info | `mark(_:)` begint zelf met `existingUser: false` als de meting nog niet liep. In de app gebeurt dat niet meer (F1); in losse tests wel. | Laten staan. |
| F11 | Info | Even aantal waarden: `medianSecondsToStart` is de hogere middelste waarde. | Gedocumenteerd, niet gewijzigd. |

Niet lokaal meetbaar: betaalde verlenging, opzeggen, refunds (App Store Connect). Zie `docs/meetplan.md`.

## Herinneringen

- Bestaande meldingen: einde van een blok (`done`, `break.n`, `focus.n`), gepland volgend blok (`plan.next`, door de
  gebruiker zelf gepland) en de proef-herinnering (Plus-thread). Niets daarvan is aangeraakt.
- Nieuw, opt-in en standaard uit: wekelijkse herinnering (`review.weekly`, zondag, uur naar studiemoment). Eén
  herhalende melding met vaste id, dus nooit dubbel. Toestemming wordt pas gevraagd als de gebruiker de schakelaar
  aanzet. Staat meldingstoestemming later uit in iOS, dan zet `reconcileWeeklyReview()` de instelling bij het openen
  uit in plaats van een herinnering te beloven. De tekst bevat geen taak, vak of cijfers.
- Bewust niet gebouwd: "we missen je"-meldingen of streakdruk (zie `docs/experimenten.md`).
- Bestaand en blijft zo: `StartSessionView` en `PlanNextBlockView` vragen meldingstoestemming bij het starten of plannen
  van een blok. Dat is gekoppeld aan een handeling van de gebruiker die een melding nodig heeft.

## Export en volledig wissen

Gecontroleerd in `AppStore.makeExport()` en `AppStore.wipeAll()`:

- Export bevat profiel, blokken, parkeerlijst, blokkeerlijstnamen, voorkeuren, funnel en tentamens/doelen. Terecht
  niet: de apps zelf (FamilyControls-tokens zijn niet leesbaar) en Apple Health-gegevens (worden niet bewaard).
- Wissen stopt monitoring, haalt blokkades weg, wist alle meldingen (ook de wekelijkse herinnering en het geplande blok),
  bestanden in de App Group-map, gedeelde instellingen, widgetstatus en Live Activity, en meldt wat is blijven staan.
- Opgelost: de account-export (`Outstudy-account-export.json`) in de tijdelijke map bleef staan als de app tijdens
  het delen werd afgesloten. `LocalFiles.removeExports()` ruimt hem nu mee op (bij opstarten en bij wissen).
- Opgelost: de "betaalmuur al getoond"-merkjes (`plus.shown.*` in `UserDefaults`) bleven na wissen staan.
  `PlusStore.clearShownMarkers()` wist ze nu mee.
- Bewust blijven staan: de prijsvariant-loting (`plus.bucket`, een willekeurig getal), de taalkeuze, de Plus-cache
  (StoreKit herstelt die) en het Supabase-account (dat verwijder je apart; de wisbevestiging zegt dat).
- Nog handmatig te testen op een toestel: wissen tijdens een lopend blok, met Live Activity en widget.

## Supabase en RLS (alleen rapport)

Gelezen: alle 12 migraties en de lijst met Edge Functions. Geen migraties gemaakt of toegepast.

Wat klopt:
- Row level security staat aan op elke tabel in `public` en `private` (ook de nieuwe tabellen voor studiegroepen en
  sociale identiteiten). `anon` en `authenticated` hebben op `public` alleen `select` op eigen rijen, een paar
  kolomgrenzen voor `update` en `delete` op eigen vriendschappen, verzoeken en blokkades.
- De `private`-tabellen hebben aanvullende `restrictive`-policies "geen toegang voor app-rollen"; de studiegroeptabellen
  weigeren directe toegang (alles loopt via RPC's).
- Alle `SECURITY DEFINER`-functies staan in `private`, hebben `search_path = ''`, controleren zelf `auth.uid()`, en
  `execute` is ingetrokken van `public`/`anon`; de `public`-wrappers zijn `SECURITY INVOKER` en alleen aan
  `authenticated` gegeven. De `svc_*`-functies zijn alleen voor `service_role`.
- Cascades: verwijderen van een account ruimt groepslidmaatschap, aanwezigheid en sociale identiteiten mee op.

Bevindingen (niet aangepast, voor Alessio):

| # | Prio | Bevinding | Voorstel |
| --- | --- | --- | --- |
| S1 | P1 | (Migratie `20261213140000_export_linked_identity.sql` in deze PR, na akkoord; nog niet op Supabase toegepast, test niet uitgevoerd.) `private.export_my_data()` neemt de gekoppelde Apple/Google-identiteit (`private.social_identities`: aanbieder en subject) niet mee. Dat is persoonsgegeven dat bij een inzageverzoek hoort. Het Apple-refresh-token hoort er bewust niet in. | Migratie die `socialIdentity` (alleen `provider`) aan de export toevoegt, met test in `supabase/tests`. |
| S2 | P2 | Er is geen geautomatiseerde test die bewijst dat een tweede gebruiker nooit rijen van de eerste kan lezen of wijzigen via de REST-API (`e2e_api.py`/`security_e2e.py` bestaan; niet gedraaid in deze audit). | Draai ze tegen een staging-project vóór elke release; noteer de uitslag in `docs/security-test-rapport.md`. |
| S3 | Info | Ik kon niet zien welke Edge Function-secrets, e-mailinstellingen of dashboardinstellingen live staan. | Handmatige check in het Supabase-dashboard (zie `docs/security-lanceerchecklist.md`). |

## Onderwerpen buiten deze thread (voor de andere threads)

- Plus-gating via `StudyPlanStore.save(_:)` zonder entitlementcheck (sectie 6A) en de trial-herinnering bij `.notDetermined`
  (sectie 6B): hoort bij de Plus/paywall-thread. De hooks voor betaalmuurmetingen in `PlusStore` zijn klein gehouden
  om conflicten te beperken (zie PR).

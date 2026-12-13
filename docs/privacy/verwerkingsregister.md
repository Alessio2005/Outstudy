# Verwerkingsregister Outstudy (AVG art. 30)

*Versie 2026-12 · opgesteld 5 december 2026 · eigenaar: [naam verantwoordelijke] · eens per half jaar en bij elke
wijziging in de backend nakijken. Concept, geen juridisch advies.*

Ook kleine organisaties moeten een register bijhouden als de verwerking niet incidenteel is (art. 30 lid 5). De
accountfunctie verwerkt doorlopend, dus het register is nodig. Op verzoek geven we het aan de Autoriteit
Persoonsgegevens.

## Verwerkingsverantwoordelijke

| | |
|---|---|
| Naam | **[naam verantwoordelijke, zie invullijst punt 1]** |
| Adres | **[adres: niet publiceren, alleen hier en op verzoek van de AP]** |
| Contact privacy | **[privacy-e-mailadres]** |
| Functionaris gegevensbescherming | Niet verplicht (geen overheid, geen grootschalige monitoring of bijzondere gegevens) |
| Gezamenlijk verantwoordelijk | [Alleen als Isabelle en Ties mede-verantwoordelijk worden: regeling art. 26 toevoegen] |

## Verwerkingen

### V1. Account en inloggen

| | |
|---|---|
| Doel | Account aanmaken, inloggen, ingelogd blijven, uitloggen op alle apparaten |
| Grondslag | Art. 6 lid 1b (overeenkomst); 16+-bevestiging en akkoordversie ook 1c/1f |
| Betrokkenen | Gebruikers met een account (16+) |
| Gegevens | Account-ID, gebruikersnaam, intern inlogadres (`<id>@users.focusblok.invalid`), bcrypt-hash van wachtwoord (niet bij Apple/Google-accounts), aanmaak- en inlogtijden, 16+-tijdstip, akkoordversie, tijdzone, instellingen, `last_active_at`, sessies (IP, user agent, tijden), refresh tokens. **Bij inloggen met Apple of Google (`private.social_identities`):** aanbieder en vaste gebruikers-ID (`sub`), en bij Apple een refresh token dat alleen dient om de toegang bij Apple in te trekken als het account wordt verwijderd (geen e-mail, geen naam) |
| Ontvangers | Supabase (verwerker) |
| Doorgifte buiten EER | Mogelijk toegang door Supabase Pte. Ltd. (Singapore) en Supabase, Inc. (VS) voor beheer en support; waarborg: SCC's (module 2) in de Supabase-DPA |
| Bewaartermijn | Tot verwijderen, of 24 maanden na laatste activiteit; sessies 180 dagen zonder verversen; auth-auditlog 30 dagen |
| Bron | De gebruiker (app) |

### V2. Vrienden en leaderboard

| | |
|---|---|
| Doel | Vrienden toevoegen en een leaderboard tonen met de cijfers die de gebruiker deelt |
| Grondslag | Art. 6 lid 1b |
| Betrokkenen | Gebruikers met een account |
| Gegevens | Vriendschappen, vriendverzoeken, uitnodigingscode (hash), blokkades; opt-in: focusminuten per dag, totaal, focus-XP, streak. **Geen** Schermtijd-gegevens, gekozen apps of pogingen |
| Ontvangers | Supabase; andere gebruikers zien alleen gebruikersnaam (en vrienden de gedeelde cijfers) |
| Doorgifte buiten EER | Als V1 |
| Bewaartermijn | Dagcijfers 62 dagen; overige cijfers tot delen uit; open verzoeken 30 dagen; uitnodiging 7 dagen; rest tot verwijderen |

### V2b. Samen: studiegroepjes

| | |
|---|---|
| Doel | Samen studeren in een groepje van maximaal 4 plekken met een gezamenlijk weekdoel |
| Grondslag | Art. 6 lid 1b (overeenkomst) |
| Betrokkenen | Gebruikers met een account (16+) die een groepje maken of erin zitten |
| Gegevens | Groepsnaam (door dezelfde filter als gebruikersnamen), weekdoel, leden en uitnodigingen met rol en status, per groepje de keuze om live te delen, en "nu aan het studeren" (begin en verwachte eindtijd; geen taak, vak of apps; `public.study_groups`, `study_group_members`, `study_presence`) |
| Ontvangers | Supabase (verwerker); andere leden van het groepje zien gebruikersnaam en de cijfers die jij deelt |
| Bewaartermijn | Tot het groepje of account verwijderd wordt; "studeert nu" weg bij stoppen en uiterlijk een uur na de eindtijd; open uitnodigingen 30 dagen (`private.cleanup_samen`, elk kwartier) |
| Export | `export_my_data` bevat `studyGroups` en `studyPresence` |

### V3. Moderatie en misbruik tegengaan

| | |
|---|---|
| Doel | Melden, blokkeren, ongepaste namen vervangen, accounts verbannen; rate limiting |
| Grondslag | Art. 6 lid 1f (veilige dienst, App Store-richtlijn 1.2); afweging in de privacyverklaring §4 |
| Betrokkenen | Melders, gemelde gebruikers |
| Gegevens | Melding (melder-ID, gemelde ID, gebruikersnaam op dat moment, reden, toelichting ≤500 tekens, tijden, afhandeling), verbanningstijdstip, rate-limit-sleutels (account-ID of SHA-256 van IP-adres) |
| Ontvangers | Supabase; beheerder(s) **[namen]**; optioneel webhookdienst **[naam, bijv. Discord]** (alleen reden + gebruikersnaam) |
| Doorgifte buiten EER | Als V1; webhookdienst: **[land + waarborg, of "niet gebruikt"]** |
| Bewaartermijn | Meldingen 180 dagen na afhandeling; tellers 2 dagen |

### V4. Beveiligingslogs van de hosting

| | |
|---|---|
| Doel | Beveiliging, storingen onderzoeken |
| Grondslag | Art. 6 lid 1f |
| Gegevens | IP-adres, tijdstip, aangeroepen pad, statuscode |
| Ontvangers | Supabase |
| Bewaartermijn | 1 dag (Free) / 7 dagen (Pro), door Supabase |

### V5. Contact en AVG-verzoeken per e-mail

| | |
|---|---|
| Doel | Vragen, klachten, meldingen en AVG-verzoeken beantwoorden |
| Grondslag | Art. 6 lid 1c (AVG-verzoeken), 1f (overige vragen) |
| Gegevens | E-mailadres, naam (zoals de afzender opgeeft), inhoud van de mail, gebruikersnaam als genoemd |
| Ontvangers | E-mailprovider **[naam, bijv. Gmail/Proton/Outlook]** |
| Doorgifte buiten EER | **[afhankelijk van e-mailprovider]** |
| Bewaartermijn | 12 maanden na afhandeling; register van verzoeken 2 jaar |

### Niet in dit register: gegevens op de iPhone

Studieblokken, taken, parkeerlijst, pogingen, blokkeerlijsten en voortgang blijven op het toestel van de gebruiker en
worden niet naar ons verstuurd. Wij verwerken ze dus niet. App Store-statistieken en crashrapporten van Apple: Apple
is daarvoor zelf verantwoordelijk.

## Verwerkers

| Verwerker | Wat | Locatie data | Overeenkomst | Waar bewaard |
|---|---|---|---|---|
| Supabase (Supabase Pte. Ltd. / Supabase, Inc.) | Database, Auth, Edge Functions, logs | AWS eu-central-1 (Frankfurt); toegang vanuit SG/VS | [DPA](https://supabase.com/legal/dpa), onderdeel van de Terms; SCC's; [subverwerkers](https://supabase.com/legal/customer-resources/subprocessor-list) (abonneer je op wijzigingen) | **[pad naar pdf-kopie, gedownload op datum]** |
| **[Webhookdienst of "geen"]** | Moderatienotificatie | | | |
| **[E-mailprovider]** | Contact | | | |

## Technische en organisatorische maatregelen (art. 32)

- HTTPS voor alle verbindingen; wachtwoorden als bcrypt-hash (Supabase Auth); JWT 15 minuten, roterende refresh tokens.
- Row Level Security op alle tabellen, schrijven via functies met eigen controle; moderatietabellen niet bereikbaar via
  de API; publishable key in de app, secret key alleen op de server.
- Rate limits per gebruiker en per IP-hash; filter voor gebruikersnamen.
- Dataminimalisatie: geen e-mail, naam of geboortedatum; delen standaard uit; geen Schermtijd-gegevens van het toestel.
- Automatisch opschonen (pg_cron, zie [bewaartermijnen.md](bewaartermijnen.md)).
- Beheer: alleen **[namen]** hebben toegang tot het Supabase-dashboard, met tweestapsverificatie. **[Bevestigen]**
- Tests: pgTAP voor RLS en cascade, end-to-end-tests, fase 2-tests op IDOR/BOLA.
- Datalekken: [datalekprocedure.md](datalekprocedure.md).

## Wijzigingslog

| Datum | Wat | Door |
|---|---|---|
| 2026-12-05 | Eerste versie (Supabase-backend, PR 10) | Claude (concept), te controleren door [naam] |

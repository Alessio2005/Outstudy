# Securitytest 2 en bugjacht (14 december 2026)

Opdracht van Alessio voor de eigen app. Aanpak: statische review van de hele repo (Edge Functions, alle 13
migraties, iOS-netwerk- en tokenlaag, URL-schema, CI-workflows) en het live Supabase-project **alleen lezend**
(advisors, catalogus, rechten, cron, logs). Er is niets op productie geschreven en er is geen aanval of load
uitgevoerd. Vervolg op `security-test-rapport.md` (5 december); de punten daaruit zijn niet herhaald.

## Samenvatting

Geen kritieke of hoge lekken. RLS staat op alle tabellen, `anon` mag alleen `resolve_login`, `authenticated` heeft
geen schrijfrechten op tabellen behalve de vier instellingskolommen, elke `SECURITY DEFINER`-functie heeft een
lege `search_path`, en er staan geen geheimen in de repo (alleen de bedoelde publishable key). De Samen-tabellen
(studiegroepen) zijn dicht voor de app en alles loopt via RPC's met eigen controles. Security-advisor: één
waarschuwing (zie B-6). Postgres-logs: geen fouten.

| # | Bevinding | Ernst | Status |
|---|---|---|---|
| B-1 | `focusblok://invite/CODE` voegt zonder bevestiging een vriend toe | Middel | Opgelost in deze PR (bevestigingsalert) |
| B-2 | `focusblok://repeat` start (ook strikte) blokken vanuit elke link of app | Middel/laag | Opgelost in deze PR (bevestigingsalert) |
| B-3 | Een tijdelijke fout bij token verversen (429, netwerkfout) logt de gebruiker uit | Middel (bug) | Opgelost in deze PR |
| B-4 | Prod-migratielijst loopt achter op de repo (5 migraties niet geregistreerd) | Laag | Open (andere thread) |
| B-5 | Registratielimieten (globaal 200/uur) zijn te leegtrekken met ±20 IP's | Laag (beschikbaarheid) | Open |
| B-6 | Leaked-password-bescherming staat uit | Laag | Open (Pro-plan) |
| B-7 | `register` verraadt anoniem of een gebruikersnaam bezet is | Laag | Open |
| B-8 | Moderatie-webhook: gebruikersnaam `everyone` of `here` kan een `@`-ping geven | Laag | Migratie in PR, nog niet op productie |
| B-9 | Geen limiet op wachtwoord-pogingen per account | Laag | Open |
| B-10 | Groepsnaam laat onzichtbare/bidi-tekens en lookalike-letters door | Laag | Onzichtbare tekens: migratie in PR; lookalikes open |

## Details

**B-1 Uitnodigingslink zonder bevestiging.** `onOpenURL` roept `SocialStore.handle(url:)` aan, en die roept bij een
ingelogde gebruiker meteen `redeemInvite` aan. Elke webpagina, mail of app kan zo een link naar `focusblok://invite/<code>`
tonen: wie tikt, wordt vriend van de eigenaar van de code (die ziet dan gedeelde cijfers en kan Samen-uitnodigingen sturen).
Ook `pendingInviteCode` wordt na inloggen automatisch ingewisseld. Het schema is bovendien niet exclusief: een andere app
kan `focusblok://` ook claimen. Opgelost: een alert vraagt eerst om bevestiging (`inviteToConfirm`, ook na inloggen). Origineel advies: eerst een bevestiging ("Vrienden worden met @naam?") en bij voorkeur Universal
Links (`https://…/i/CODE` wordt al herkend) in plaats van het eigen schema. Dat vraagt een alert en nieuwe tekst in alle
7 talen, daarom niet blind meegenomen in deze PR.

**B-2 `focusblok://repeat`.** Start `repeatLastBlock()` met de instellingen van het vorige blok, inclusief `strict`. Een
link kan dus zonder tik in de app een blok starten dat apps blokkeert. Fix: bevestiging, of alleen uitvoeren als het
vorige blok niet strikt was, of de iOS 16-widgetroute via een App Group-vlag laten lopen (zoals `takeRepeatRequest` al doet).

**B-3 Uitloggen bij tijdelijke fout (bug, gefixt).** In `SupabaseSocialAPI.refresh` werd de sessie gewist bij elke fout
behalve offline en server. Dus ook bij 429 (te veel verzoeken), een onverwacht antwoord of een TLS-fout. Het refresh
token is dan niet verbrand, maar de gebruiker is wel uitgelogd en moet opnieuw inloggen. Nu wist alleen een echte
afwijzing (`unauthorized`, `invalidCredentials`, `accountUnavailable`, `validation`, `forbidden`) de sessie.
Test: `testRateLimitedRefreshKeepsSession`.

**B-4 Migratiedrift.** Het project kent 8 migraties; de repo heeft er 13. `username_filter_v2`, `review_demo_refresh`,
`samen_study_groups`, `performance` en `export_linked_identity` ontbreken in de lijst (de objecten bestaan wel, dus ze
zijn buiten de migratiegeschiedenis om uitgevoerd) en `social_sign_in` staat onder een ander versienummer. Een `supabase
db push` zou ze opnieuw proberen te draaien. Oplossen met `supabase migration repair`. Hoort bij de migratietest-thread.

**B-5 Registratiecapaciteit.** `register:global` (200/uur) en `social_login:global` (2000/uur) beschermen tegen massaal
aanmaken, maar wie ~20 IP's heeft, kan nieuwe gebruikers uur na uur buitensluiten. Past bij het open punt App Attest uit
rapport 1. Zolang `cf-connecting-ip` niet bevestigd aankomt, zijn alle clients zonder die header één emmer ("onbekend").

**B-6 Leaked passwords.** Advisor `auth_leaked_password_protection`. Alleen op het Pro-plan; de eigen regels
(12+ tekens, makkelijk-te-raden-filter) vangen het meeste.

**B-7 Naam-enumeratie via `register`.** `username_taken` (409) is anoniem te vragen, 10 per uur per IP. `resolve_login`
lekt niets (S-1), dus dit is nu de enige anonieme route. Laag, want gebruikersnamen zijn bedoeld om gevonden te worden.

**B-8 Webhook-ping.** `notify_moderation` zet `@<gebruikersnaam>` in een Discord/Slack-bericht. Een account met naam
`everyone` of `here` kan na een melding een server-brede ping geven. Fix: `allowed_mentions: {parse: []}` meesturen
(nieuwe migratie, daarom niet meegenomen).

**B-9 Wachtwoordpogingen (bewust niet gefixt).** Supabase Auth limiteert per IP, niet per account. Een vaste gebruikersnaam is makkelijk
te vinden. Tegenmaatregelen: Pro-plan attack protection (captcha) of loginpogingen via een eigen functie tellen.

**B-10 Groepsnamen.** `clean_group_name` weigert alleen `[[:cntrl:]]`; zero-width en RTL-override (U+200B, U+202E) en
Cyrillische lookalikes passeren het woordfilter. Cosmetisch en melden werkt, dus laag.

## Wat is nagekeken en goed bevonden

- Alle `private.*`-functies met `auth.uid()`-controle en `require_user()` (verbannen accounts), rate limits met
  `soft_error` waar tellers moeten blijven, uitnodigingscode (40 bit, 30 pogingen per uur).
- Samen: invite alleen aan vrienden, blokkade werkt door in groepen, presence alleen bij `share_live`, max 4 plekken
  met rij-lock, `group_json` is niet aanroepbaar voor `authenticated`.
- Edge Functions: body-limiet 4 KB, onbekende velden geweigerd, ID-token met issuer/audience/nonce/RS256, wachtwoord
  nooit gelogd, verwijderen vraagt vers wachtwoord of vers ID-token.
- iOS: tokens in Keychain (`ThisDeviceOnly`), ephemeral URLSession, TLS 1.2+, exportbestand met file protection.
- CI: acties vastgepind op SHA, minimale `permissions`, geen `inputs` in `run:`, gitleaks en npm audit.
- Live: cronjobs actief, 5 gebruikers, geen DB-fouten in de logs.

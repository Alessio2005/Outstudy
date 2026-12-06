# Securitytest FocusBlok-backend (fase 2)

Datum: 5 december 2026. Getest: de Supabase-backend uit PR 10 (branch `claude/project-thread-mtdfh0`) en de
iOS-kant van de vriendenfunctie uit PR 7. Fixes staan in de PR van deze branch (`claude/project-thread-134e4b`).

## Samenvatting

De basis is goed: RLS staat op elke tabel, de app-rollen hebben alleen de rechten die nodig zijn, er staat geen
`SECURITY DEFINER`-functie in het exposed schema, elke functie heeft een vaste `search_path`, en de security-
advisor van Supabase geeft 0 meldingen. In 30 IDOR/BOLA-pogingen met vier testgebruikers kwam de aanvaller nergens
bij gegevens of objecten van anderen.

Er zijn zeven bevindingen die ertoe doen. Vier daarvan zijn in deze PR opgelost (S-1 t/m S-5, met S-3 aan de
serverkant). Drie liggen bij de bouwthread of bij Alessio (S-3 iOS-kant, S-6, S-7).

| # | Bevinding | Ernst | Status |
|---|---|---|---|
| S-1 | Zonder account uitzoeken welke gebruikersnamen bestaan (`resolve_login`) | Middel | Opgelost |
| S-2 | Scores vrij te kiezen: 100 miljoen minuten, morgen al gefocust, XP hoger dan minuten | Hoog (integriteit leaderboard) | Opgelost |
| S-3 | Tijdzone wordt verstuurd en opgeslagen terwijl delen volledig uit staat | Middel (AVG, dataminimalisatie) | Server opgelost, iOS open |
| S-4 | Bewaartermijn wist actieve gebruikers na 24 maanden | Middel (dataverlies) | Opgelost (in PR 10) |
| S-5 | Registratielimiet per IP te omzeilen met een zelfgekozen `X-Forwarded-For` | Middel | Opgelost (vangnet), header nog verifiëren |
| S-6 | Migratie met weigerpolicies staat op het project maar niet in de repo | Laag | Opgelost (in PR 10) |
| S-7 | Geen wachtwoordherstel: wie het wachtwoord kwijt is, kan het account ook niet verwijderen | Middel (AVG art. 17) | Open (keuze Alessio) |
| S-8 | `functions`-blok in `config.jsonc` stond binnen `storage` (lokaal golden de functie-instellingen niet) | Laag | Opgelost |

Kleinere punten staan onder "Overige observaties".

## Hoe er getest is

- **Statische review** van alle migraties, policies, functies, Edge Functions en de iOS-code die stats uploadt.
- **Live project, alleen lezen**: catalogusqueries via de Supabase-MCP (RLS, policies, grants, functierechten,
  extensies, opslag, publicaties, logging-instellingen) en de security-advisor. Het project had 0 gebruikers;
  er is geen enkele schrijfactie op het project gedaan.
- **pgTAP** (`supabase/tests/database/security.test.sql`, 53 tests) met vier testgebruikers (Anna, Bram, Cato en
  aanvaller Mallory). Draait naast de bestaande 48 tests van `rls.test.sql`.
- **End-to-end** (`supabase/tests/security_e2e.py`) tegen echte Supabase Auth, REST en Edge Functions in een lokale
  stack: tokenrotatie, wachtwoord wijzigen, account verwijderen, foutmeldingen. Het script weigert elke URL die
  niet lokaal is.
- **CI**: `.github/workflows/supabase-security.yml` start de hele stack in GitHub Actions en draait beide. Geen
  secrets, geen verbinding met het echte project. Handmatig starten:
  `gh workflow run supabase-security.yml --ref <branch>`.

Alle 101 pgTAP-tests en alle 33 end-to-end-controles slagen in CI op de echte Supabase-stack. Zonder de fix-migratie falen 12 van de 53 nieuwe
tests. Dat bewijst dat de tests de lekken echt vangen.

---

## 1. RLS en serverautorisatie

**Test.** Catalogus van het live project: tabellen zonder RLS in `public`/`private`, alle policies, tabel- en
kolomrechten voor `anon`/`authenticated`, `SECURITY DEFINER` in `public`, functies zonder `search_path`, wat `anon`
mag uitvoeren, storage buckets en policies, realtime-publicaties, extensies, en `get_advisors` (security).

**Resultaat.**
- RLS staat aan op alle 13 tabellen. De 6 tabellen in `private` hebben een restrictieve weigerpolicy.
- `authenticated` heeft alleen `SELECT` op de eigen tabellen, `DELETE` op verzoeken/vriendschappen/blokkades, en
  `UPDATE` op 4 kolommen van `account_settings` (tijdzone en de drie deelschakelaars). Geen `INSERT` ergens.
- `anon` mag alleen `resolve_login` uitvoeren.
- Geen `SECURITY DEFINER` in `public`, en geen functie zonder vaste `search_path`.
- Geen storage buckets, geen realtime-publicaties. `pg_graphql` is niet geïnstalleerd, dus `/graphql/v1` geeft
  niets prijs.
- Security-advisor: 0 meldingen.

**Bevinding.** Geen lek. Wel S-6: de migratie `20261205185319_private_deny_policies` staat wel op het project maar
niet in `supabase/migrations/`. Een `supabase db reset` of een nieuw project mist die policies dan.

**Fix.** S-6 gaat naar de bouwthread: de migratie aan de repo toevoegen. Het effect is klein, want de tabellen in
`private` hebben ook zonder die policies geen grants voor de app-rollen.

## 2. IDOR/BOLA met meerdere gebruikers

**Test.** Mallory (geen relatie met de anderen) probeert als `authenticated`:
het verzoek van Bram aan Cato te accepteren of te verwijderen, de vriendschap Anna-Bram te verbreken, andermans
instellingen en cijfers te wijzigen, `banned_at` te wissen, haar gebruikersnaam via de tabel te wijzigen, een
verzoek namens Anna aan te maken, `private.invites`, `private.rate_limits` en moderatie- of service-functies te
gebruiken, en via leaderboard, export, `get_friends` en `get_friend_requests` iets van anderen te zien. Ook
geblokkeerd-gedrag (onzichtbaar, niet vindbaar, uitnodiging werkt niet) en raden van uitnodigingscodes.
Anon probeert profielen, instellingen en `lookup_user`.

**Resultaat.** Alle 30 pogingen worden geweigerd of geven een lege lijst. Raden van een uitnodigingscode stopt na
30 pogingen per uur. Ook de juiste code werkt daarna niet meer, dus brute force is niet haalbaar
(8 tekens uit 32 = 2^40 mogelijkheden).

**Bevinding.** Geen IDOR/BOLA gevonden.

**Fix.** Niet nodig. De tests staan in `security.test.sql` zodat een latere wijziging die dit breekt opvalt.

## 3. Rate limiting

**Test.** Review van alle limieten en een test van het IP-limiet bij registreren.

| Actie | Limiet | Waar |
|---|---|---|
| Registreren | 10 per uur per IP, **nieuw: 200 per uur voor het hele project** | Edge Function `register` |
| Inloggen, token verversen | Supabase Auth, per IP (token bucket, standaard 1.800 per uur) | Supabase Auth |
| Wachtwoord wijzigen, account verwijderen | 10 per uur per gebruiker | Edge Functions |
| Opzoeken (`lookup_user`) | 30 per uur per gebruiker, ook mislukte pogingen | Database |
| Vriendverzoek en uitnodigingscode | 30 per uur per gebruiker, max. 50 open verzoeken, max. 200 vrienden | Database |
| Uitnodiging maken | 20 per dag | Database |
| Melden | 20 per dag | Database |
| Blokkeren | 60 per uur | Database |
| Stats uploaden | 60 per uur | Database |
| Leaderboard | 120 per uur | Database |
| Publieke `/auth/v1/signup` | dicht (signups uit, plus trigger die accounts zonder profiel weigert) | Auth + database |

**Bevinding S-5.** `clientIp()` nam de eerste waarde uit `X-Forwarded-For`. Die kan een client zelf meesturen,
want proxy's voegen hun waarde achteraan toe. Met elke keer een ander nep-IP kon je dus onbeperkt accounts
aanmaken. Ik kon dit niet live bevestigen (de sandbox kan `*.supabase.co` niet bereiken), maar het is het
standaardgedrag van `X-Forwarded-For`.

**Fix (in deze PR).** `register` heeft nu ook een plafond voor het hele project (200 registraties per uur). Dat
werkt ongeacht welke header klopt. `clientIp()` kijkt eerst naar `cf-connecting-ip`, dat Cloudflare zelf zet.
**Nog te verifiëren:** of die header de Edge Function bereikt. Als hij ontbreekt, valt de code terug op het oude
gedrag en blijft het plafond het vangnet.

**Haalbaar op het gratis plan.** Alles hierboven werkt op Free. CAPTCHA (hCaptcha/Turnstile) is ook gratis, maar
de app heeft er geen scherm voor en Apple ziet liever geen CAPTCHA. Beter voor later: **App Attest** (DeviceCheck)
bij `register`, zodat alleen de echte app accounts kan aanmaken. Dat vraagt werk in de app en in de functie.

**Ontwerpnoot.** Een limiet in de database telt niet mee als de aanroep daarna met een fout (`private.fail`)
eindigt, omdat de hele transactie wordt teruggedraaid. Waar dat telt (opzoeken, uitnodigingscodes) gebruikt de
code bewust `soft_error`. Bij `change_username` kun je zo wel onbeperkt testen of een naam bezet is (409) zolang
je naam in 30 dagen nog niet gewijzigd is. Dat is laag risico, want `resolve_login` en `lookup_user` geven die
informatie ook al. Advies aan de bouwthread: `username_taken` als `soft_error` teruggeven en een limiet toevoegen.

## 4. Server-side validatie en gemanipuleerde scores

**Test.** Mallory deelt alles en uploadt via `upload_stats` 100.000.000 minuten, 10.000.000 XP en een streak van
10.000, plus 62 dagen van elk 1.440 minuten inclusief morgen. Daarna laat ze de cijfers dalen en weer stijgen,
en uploadt ze meer XP dan minuten.

**Resultaat vóór de fix.** Alles werd geaccepteerd. Mallory stond bovenaan het weekleaderboard van Anna met 10.080
minuten in één week, en "morgen" stond al in de database.

**Bevinding S-2.** De server controleerde alleen ruime absolute grenzen. Een gemanipuleerde client (of iemand met
`curl` en zijn eigen token) kon elke score kiezen. De `rank` zelf komt wel altijd van de server.

**Fix (in deze PR, migratie `20261206040000_security_hardening.sql`).**
- Dagen liggen niet in de toekomst, gemeten in de lokale tijdzone van de gebruiker, en hooguit 61 dagen terug.
- Vandaag kan niet meer minuten hebben dan er sinds middernacht lokaal voorbij zijn (5 minuten marge).
- Absolute grenzen volgen uit de startdatum van de app (1 januari 2026): niet meer minuten of XP dan er sindsdien
  minuten zijn, en geen langere streak dan het aantal dagen.
- **Groei per upload is begrensd door de verstreken tijd.** Er komen niet meer minuten of XP bij dan er minuten
  sinds de vorige upload voorbij zijn (+10 marge), opgeteld over alle dagen. De streak groeit hooguit één per dag.
- Als je zowel minuten als XP deelt: XP is nooit hoger dan je minuten (focus-XP is 1 per minuut, compliance C-1).
- Dalen mag altijd, bijvoorbeeld na een herinstallatie.
- Fouten geven `422 implausible_stats`. De app moet die stil negeren (zoals nu bij andere syncfouten).

**Rest-risico.** Wie delen uitzet en weer aanzet, begint zonder vorige waarde. Bij de eerste upload gelden dan
alleen de absolute grenzen. Dat is bewust: bij het intrekken van toestemming wissen we de cijfers, dus is er geen
basis meer om tegen te meten. Leaderboards zijn alleen voor vrienden en melden met reden "cheating" bestaat al.
Ook kan één account op twee toestellen met elk eigen lokale cijfers botsen met de groeiregel. De app ondersteunt
dat nu niet; als dat ooit komt, moeten de cijfers op de server worden opgeteld in plaats van overschreven.

## 5. Wachtwoordherstel, tokenrotatie en accountverwijdering

**Test.** `security_e2e.py` tegen echte Supabase Auth in CI:
- Publieke `/auth/v1/signup` geweigerd.
- Refresh geeft een nieuw refresh token. Het oude token hergebruiken na de reuse-interval (10 s) wordt geweigerd
  en trekt de hele tokenfamilie in.
- Wachtwoord wijzigen: fout huidig wachtwoord 401, zwak nieuw wachtwoord 400. Na wijzigen werkt het oude refresh
  token niet meer en het oude wachtwoord ook niet.
- Account verwijderen: zonder token, zonder of met fout wachtwoord 401. Daarna 204, inloggen en refresh
  geweigerd, gebruiker weg uit `auth.users`, en niets meer in `profiles`, `account_settings`, `user_stats`,
  `friend_requests` en `blocks`. Het open verzoek verdwijnt ook bij de ontvanger. Het oude access token kan
  niets meer opvragen.
- pgTAP (`rls.test.sql`) controleert ook de cascade naar vriendschappen, blokkades en meldingen.

**Resultaat.** Alle 33 controles slagen in CI tegen echte Supabase Auth
([run](https://github.com/Alessio2005/focus-ios/actions/runs/47606217739)). Goed om te weten over tokenrotatie:
het direct-vorige refresh token geeft bewust nog het actieve token terug (voor als een antwoord onderweg kwijtraakt).
Een ouder token na de reuse-interval hergebruiken trekt de hele familie in. Dat is het bedoelde gedrag van
Supabase Auth.

**Bevinding S-8 (configuratie).** In `supabase/config.jsonc` stond het blok `functions` per ongeluk binnen
`storage`. Lokaal gold `verify_jwt: false` daardoor niet en gaf `register` een 401 zonder Authorization-header.
Op het echte project staat `verify_jwt` wel uit (gezet bij het deployen), dus productie had hier geen last van.
Opgelost in deze PR.

**Bevinding S-4 (bewaartermijn).** `run_retention()` wist accounts met `last_sign_in_at` ouder dan 24 maanden.
Supabase Auth werkt `last_sign_in_at` alleen bij bij echt inloggen, niet bij het verversen van een token. Dat
blijkt uit de broncode: `RefreshTokenGrant` zet alleen `session.refreshed_at`, en alleen `IssueRefreshToken`
(inloggen) roept `UpdateLastSignInAt` aan. De app blijft ingelogd via refresh. Een trouwe dagelijkse gebruiker zou
dus na 24 maanden volledig gewist worden.

**Fix.** De bouwthread heeft dit inmiddels in PR 10 opgelost (`20261205231000_retention_sessions.sql`, met
`account_settings.last_active_at`). Mijn eigen fix is daarom vervallen; de test in `security.test.sql` controleert
nu hun versie en slaagt.

**Bevinding S-7 (geen wachtwoordherstel).** Accounts hebben geen e-mail, dus "wachtwoord vergeten" bestaat niet.
Wie het wachtwoord kwijt is, kan het account ook niet meer verwijderen, want `delete-account` vraagt het
wachtwoord. Het account blijft dan 24 maanden bestaan. Voor de AVG (recht op verwijdering) moet er een andere
route zijn.

**Advies (keuze voor Alessio, fase 3).** (a) Een verwijderverzoek via het supportadres, met een korte procedure:
de gebruiker toont bezit aan, bijvoorbeeld met een eenmalige code die de app op het toestel toont zolang de
sessie nog geldig is; daarna `delete from auth.users where id = …`. Of (b) optioneel e-mail toevoegen voor
herstel (open punt 1 in `supabase-backend.md`). Zet in elk geval in de privacyverklaring hoe het werkt.

**Overig.** Dashboardinstellingen controleren, want de MCP kan ze niet lezen: JWT-verloop 900 s, refresh token
rotation aan, reuse interval 10 s, signups uit, "Secure password change" aan. Dat staat ook in
`supabase-backend.md`.

## 6. Logs en foutmeldingen

**Test.** `query_logs` op het live project (postgres, auth, edge, postgrest), de loginstellingen
(`log_statement`, `log_min_error_statement`, pgaudit), en de foutafhandeling in alle Edge Functions en
SQL-functies.

**Resultaat.**
- `log_statement = ddl`, `pgaudit.log = none`: gewone queries met gebruikersdata worden niet gelogd.
  `log_min_error_statement = error` logt wel de SQL van een mislukte query. Bij RPC's via PostgREST zijn dat
  geparametriseerde statements zonder waarden.
- Auth-logs bevatten geen echte e-mailadressen, want het inlogadres is `<uuid>@users.focusblok.invalid`
  (pseudoniem).
- Edge Functions loggen alleen `e.message` bij onverwachte fouten. Er komen geen wachtwoorden, tokens of bodies
  in de logs. De CI-workflow controleert dat de testwachtwoorden en JWT's niet in de functielogs staan.
- Foutmeldingen aan de app zijn vaste Nederlandse teksten met een code, zonder SQL, stacktrace of gegevens van
  anderen.
- In de postgres-logs staat een rooktest van 5 december met testnamen (`zz_smoke_*`). Dat zijn geen echte
  gebruikers; ze verdwijnen vanzelf met de logbewaartijd.

**Bevinding.** Geen lek. Drie aandachtspunten:
1. Er is nog geen echt verkeer geweest. Herhaal deze controle na de eerste TestFlight-week:
   `select timestamp, event_message from logs where source = 'function_logs' or source = 'postgres_logs' …`.
2. Supabase logt zelf per verzoek IP-adres en locatie (`cf_connecting_ip`, stad, land) in de edge-logs. Dat kunnen
   we niet uitzetten; het moet in de privacyverklaring staan (staat al als punt in `supabase-backend.md`).
3. De moderatie-webhook stuurt de gebruikersnaam van de gemelde persoon naar een externe dienst (bijvoorbeeld
   Discord). Neem die dienst op in het verwerkingsregister of stuur alleen het meldingsnummer (fase 3).

**Fix.** Niet nodig in code. Advies: plak nooit een wachtwoord in de SQL Editor (bijvoorbeeld bij
`seed_demo.sql`), want een fout in dat script logt de hele statement.

## 7. Tijdzone niet verzenden als delen volledig uit staat

**Test.** iOS (PR 7): `StatsUpload` en `SocialStore.syncStats`. Server: `upload_stats` en
`PATCH account_settings` met alle drie schakelaars uit.

**Resultaat vóór de fix.**
- **iOS:** `syncStats(force: true)` slaat de controle "niets gedeeld" over en verstuurt dan toch een upload met
  `timeZone` (de andere velden zijn `null`). Dat gebeurt na het inloggen (`AuthView`) en na elke wijziging van de
  deelinstellingen (`updateSharing`), dus ook als je alles uitzet. Registreren en andere verzoeken sturen geen
  tijdzone en er is geen tijdzoneheader.
- **Server:** `upload_stats` sloeg de meegestuurde tijdzone altijd op (getest: Bob deelt niets, upload met
  `Asia/Tokyo`, opgeslagen). Ook direct `PATCH account_settings` kon een tijdzone zetten.

**Fix server (in deze PR).** Zonder delen wordt de tijdzone niet opgeslagen. Zodra alle drie schakelaars uit
staan, gaat de opgeslagen tijdzone terug naar de standaard `Europe/Amsterdam`, ook bij een directe PATCH.
Getest in `security.test.sql`.

**Fix iOS (open, voor wie PR 7 naar Supabase omzet).** In `SocialStore.syncStats`: als
`!me.sharing.sharesAnything`, niets versturen, ook niet met `force`. Het wissen gebeurt al op de server zodra
delen uitgaat (trigger op `account_settings`). Een test in `SocialTests`: met alles uit doet `syncStats(force: true)`
geen `uploadStats`-aanroep.

---

## Overige observaties (laag, geen actie nodig nu)

- **Verbannen gebruikers** kunnen hun eigen rijen nog lezen tot hun access token verloopt (max. 15 minuten), want
  `ban_user` wist de sessies maar een JWT blijft geldig tot de vervaltijd. Alle RPC's controleren `banned_at` wel.
- **`verifyPassword`** in `change-password` en `delete-account` logt in vanaf het IP van de Edge Function. Alle
  gebruikers delen dan het IP-limiet van Supabase Auth. Iemand met veel accounts zou zo wachtwoord wijzigen en
  verwijderen tijdelijk kunnen blokkeren. Oplossing als het ooit nodig is: de secret key gebruiken met de header
  `Sb-Forwarded-For` en "IP Address Forwarding" aanzetten in Auth → Rate Limits.
- **Profielen** van vrienden en van wie een verzoek met je open heeft, tonen ook `created_at`. Dat is weinig
  gevoelig, maar `id` en `username` zijn genoeg; overweeg een kolomgrant zonder `created_at`.
- **`net.http_post`** mag door `authenticated` worden aangeroepen (standaard bij Supabase). Het schema `net` is
  niet via de API bereikbaar, dus er is geen SSRF-route. Laten zo.
- **Rate-limit-sleutels** bevatten de user-id en blijven tot 2 dagen na verwijderen van een account staan. Ze zijn
  pseudoniem en kort bewaard, dus prima.

## Wat waar ligt

| Wie | Wat |
|---|---|
| Deze PR | S-1, S-2, S-3 (server), S-4, S-5, S-8, tests en CI-workflow |
| Bouwthread (PR 10) | S-6 (deny-migratie in repo), `change_username`-limiet, deze PR in PR 10 opnemen en de nieuwe migratie op het project zetten |
| iOS (PR 7) | S-3: niets uploaden als niets gedeeld wordt, en `implausible_stats` stil negeren |
| Alessio | Dashboardinstellingen controleren (sectie 5), keuze voor verwijderen zonder wachtwoord (S-7), na de eerste testweek de logs nog eens laten nakijken |

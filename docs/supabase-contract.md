# Outstudy op Supabase: API- en datacontract (v2)

Vervangt het REST-contract van de eigen FastAPI-backend (PR 8, `backend/docs/api.md`). De iOS-app praat
rechtstreeks met Supabase: **Auth** voor inloggen, **PostgREST-RPC** voor alles wat met vrienden en cijfers te maken
heeft, en vier **Edge Functions** voor wat een server nodig heeft (`register`, `social-login`, `change-password`, `delete-account`). Alle regels (wie wat mag zien, limieten, validatie) zitten in de database en Edge Functions, niet in de app.

## Verbinding

| | |
|---|---|
| Project | `focusblok`, regio `eu-central-1` (Frankfurt) |
| URL | `https://efrcliycffavngstleqh.supabase.co` |
| Sleutel in de app | **alleen** de publishable key (`sb_publishable_…`). Nooit de secret/service-role key |
| Client | De app gebruikt **geen** SDK: `SupabaseSocialAPI` (`Sources/FocusApp/Social/`) spreekt rechtstreeks HTTPS met `URLSession` (geen packages in `project.yml`). Een SDK is mogelijk, maar zou een eigen privacy manifest meebrengen |
| Headers bij rechtstreeks HTTPS | `apikey: <publishable key>` en, na inloggen, `Authorization: Bearer <access token>` |

De publishable key mag in de app (hij geeft zonder ingelogde gebruiker alleen toegang tot `resolve_login` en de
Edge Function `register`). URL en sleutel staan in `project.yml` als build settings (`FOCUSBLOK_SUPABASE_URL`, `FOCUSBLOK_SUPABASE_KEY`) en komen via `Info.plist` in
`SocialConfig`. Zonder geldige waarden (en zonder demo) is de Vrienden-functie verborgen; met waarden, zoals nu in `project.yml`, is hij ook in
Release aan.

## Sessies en tokens

- Supabase Auth geeft een **access token (JWT, 15 minuten)** en een **refresh token** dat bij elk gebruik roteert;
  hergebruik van een oud refresh token trekt de sessie in. De app ververst zelf via `grant_type=refresh_token`.
- De sessie staat in de Keychain met `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` (`KeychainTokenStore`). Geen iCloud-sync.
- Uitloggen: alleen dit apparaat of alle apparaten, via Supabase Auth.

## Account

### Registreren

`POST /functions/v1/register` (alleen `apikey`-header)

```json
{ "username": "sam_studeert", "password": "…", "isAtLeast16": true, "acceptedPrivacyVersion": "2026-12" }
```

`201 { "userId": "uuid", "username": "sam_studeert", "loginEmail": "<uuid>@users.focusblok.invalid" }`.
Log daarna meteen in met `auth.signIn(email: loginEmail, password: password)`.

Fouten: `400 validation_failed` (veld in `field`), `400 age_requirement`, `409 username_taken`,
`422 username_not_allowed`, `429 rate_limited` (10 per uur per IP).

Regels: gebruikersnaam 3-20 tekens `a-z 0-9 _ .`, niet beginnen met `_`/`.` of eindigen op `.`, geen `..`; de server
maakt er kleine letters van; gereserveerde en aanstootgevende namen (ook l33t) worden geweigerd. Wachtwoord 12-128
tekens, geen samenstellingseisen, niet makkelijk te raden (toetsenbord- en alfabetreeksen, herhaling, veelgebruikte woorden),
minstens 4 verschillende tekens, mag de gebruikersnaam niet bevatten. `isAtLeast16` moet `true` zijn (AVG art. 8). Onbekende velden geven 400.

### Inloggen met Apple of Google

`POST /functions/v1/social-login` (alleen `apikey`-header). De app stuurt het ID-token van Apple of Google plus een nonce mee; de functie
controleert het token en geeft een gewone Supabase-sessie terug. Onbekend token: `404 signup_required`; de app vraagt dan een gebruikersnaam,
16+ en akkoord met de privacyverklaring en stuurt hetzelfde token opnieuw. `get_me` geeft `signInMethod` (`password`, `apple` of `google`).
Het volledige ontwerp, de bewaarde gegevens en wat je moet instellen staan in [social-login.md](social-login.md); migratie
`20261211130000_social_sign_in.sql`.

### Inloggen met gebruikersnaam

1. `POST /rest/v1/rpc/resolve_login` `{ "p_username": "sam_studeert" }` → `"<uuid>@users.focusblok.invalid"`
2. `auth.signIn(email: <dat adres>, password: …)`

Voor een onbekende naam geeft stap 1 ook een adres (nep), zodat dit niet verraadt of een naam bestaat. Een fout
wachtwoord en een onbekende naam geven dus dezelfde fout uit Supabase Auth (`invalid_credentials`). Supabase Auth
beperkt inlogpogingen per IP. Laat de gebruiker in de app alleen de gebruikersnaam zien, nooit het interne adres.

**E-mail:** in v2 is er (nog) geen e-mailadres. Gevolg: "wachtwoord vergeten" bestaat nog niet; zonder wachtwoord
is het account kwijt (de app werkt gewoon lokaal door). Zie `docs/supabase-backend.md`, open punt 1.

### Ik

`POST /rest/v1/rpc/get_me` → `Me`

```json
{ "id": "uuid", "username": "sam_studeert", "createdAt": "…", "timeZone": "Europe/Amsterdam",
  "sharing": { "focusMinutes": false, "xp": false, "streak": false },
  "usernameChangedAt": null, "acceptedPrivacyVersion": "2026-12" }
```

| Wat | Aanroep | Antwoord |
|---|---|---|
| Delen aan/uit, tijdzone | `PATCH /rest/v1/account_settings?user_id=eq.<mijn id>` met `{share_focus_minutes?, share_xp?, share_streak?, time_zone?}` | `204`. **Delen uitzetten wist die cijfers direct.** Onbekende tijdzone: `400` |
| Gebruikersnaam wijzigen | `rpc/change_username {p_username}` | `200 Me`; `409 username_taken` (body `{code, message}`), `409 username_change_limit` (1× per 30 dagen), `422 username_not_allowed`, `429 rate_limited` (10 pogingen per uur) |
| Wachtwoord wijzigen | `POST /functions/v1/change-password {currentPassword, newPassword}` (Bearer) | `200 {status:"changed"}`. **Alle** sessies stoppen; log opnieuw in met het nieuwe wachtwoord. `401 invalid_credentials` bij fout huidig wachtwoord |
| Account verwijderen | `POST /functions/v1/delete-account {password}` (Bearer), of voor een Apple/Google-account `{provider, idToken, nonce}` met een verse login | `204`. Wist alles definitief (zie hieronder). Daarna lokale sessie wissen |
| Gegevens exporteren | `rpc/export_my_data` | `200` JSON met alles wat de server over je heeft (AVG art. 15/20), ook `account.lastActiveAt` en `sessions` (tijden, IP-adres, user agent) |

Gebruik **niet** `auth.update(user: .init(password:))` rechtstreeks: de Edge Function controleert ook het huidige
wachtwoord en de wachtwoordregels.

## Statistieken (opt-in)

`POST /rest/v1/rpc/upload_stats` → `204`

```json
{ "p_time_zone": "Europe/Amsterdam",
  "p_days": [ { "date": "2026-12-05", "focusMinutes": 120 } ],
  "p_total_focus_minutes": 4210, "p_xp": 1234, "p_streak": 6 }
```

- Alle parameters optioneel; `null` laat de oude waarde staan.
- `p_days` max 62 items, unieke datums binnen de laatste 62 dagen (+1 dag speling), 0-1440 minuten.
- `p_total_focus_minutes ≥` som van `p_days`; `p_xp ≤ 10.000.000`; `p_streak ≤ 10.000`. Anders `400 validation_failed`.
- Wat je niet deelt wordt genegeerd (niet opgeslagen). Dagcijfers ouder dan 62 dagen wist de server.
- Alleen focusminuten van afgeronde blokken, focus-XP en streak. **Nooit** Schermtijd-gegevens, app-keuzes, profiel-XP,
  level of pogingen (compliance C-1 / DPLA Family Controls).
- Max 60 per uur.

## Vrienden

| Wat | Aanroep | Antwoord |
|---|---|---|
| Naam opzoeken | `rpc/lookup_user {p_username}` | `200 PublicUser` of `404 not_found` (ook voor jezelf, geblokkeerd, verbannen). 30/uur |
| Vrienden | `rpc/get_friends` | `200 {friends: [Friend]}` |
| Verzoeken | `rpc/get_friend_requests` | `200 {incoming: [FriendRequest], outgoing: [FriendRequest]}` |
| Verzoek sturen | `rpc/send_friend_request {p_username}` **of** `{p_invite_code}` | `201 {status:"pending", request: FriendRequest}` of `200 {status:"friends", friend: Friend}` (uitnodigingscode, of de ander stuurde jou al een verzoek). `404`, `409 already_friends / request_exists / friend_limit / request_limit`. 30/uur |
| Accepteren | `rpc/accept_friend_request {p_request_id}` | `200 Friend` (alleen ontvanger, anders `404`) |
| Weigeren of intrekken | `rpc/delete_friend_request {p_request_id}` | `204` (ontvanger of verzender) |
| Vriend verwijderen | `rpc/remove_friend {p_user_id}` | `204` |
| Uitnodigingscode | `rpc/create_invite` | `201 {code: "K7Q2-M9XD", expiresAt, maxUses: 20}`. 7 dagen geldig, nieuwe code maakt de oude ongeldig. 20/dag. De app bouwt zelf de deeltekst; er is (nog) geen weblink |

Max 200 vrienden en 50 openstaande uitgaande verzoeken.

```json
// PublicUser
{ "id": "uuid", "username": "sam_studeert" }
// Friend
{ "user": PublicUser, "since": "…" }
// FriendRequest
{ "id": "uuid", "from": PublicUser, "to": PublicUser, "createdAt": "…" }
```

## Blokkeren en melden

| Wat | Aanroep | Antwoord |
|---|---|---|
| Blokkeren | `rpc/block_user {p_user_id}` | `204`; beëindigt vriendschap en verzoeken in beide richtingen. 60/uur |
| Blokkadelijst | `rpc/get_blocks` | `200 {blocked: [PublicUser]}` |
| Deblokkeren | `rpc/unblock_user {p_user_id}` | `204` |
| Melden | `rpc/report_user {p_user_id, p_reason: username\|cheating\|harassment\|other, p_details?: ≤500}` | `202 {status:"accepted"}`. 20/dag |

Geblokkeerd ziet er voor beide kanten uit als "bestaat niet" (404). Meldingen komen in een moderatietabel die de app
niet kan lezen; de beheerder krijgt een korte notificatie (zonder toelichting) als er een webhook is ingesteld.

## Leaderboard

`POST /rest/v1/rpc/get_leaderboard {p_period: week|month|all, p_metric: focusMinutes|xp|streak}`

```json
{ "period": "week", "metric": "focusMinutes", "startsOn": "2026-11-30",
  "entries": [ { "rank": 1, "user": PublicUser, "value": 340, "isMe": false } ], "updatedAt": "…" }
```

Jij plus geaccepteerde vrienden, alleen wie dat cijfer deelt, nooit geblokkeerden of verbannen accounts. Gelijke
score = gedeelde plaats (1, 1, 3). Week begint maandag, week/maand in jouw `timeZone`. `xp` en `streak` negeren
`period` (`startsOn` is dan `null`). 120/uur.

## Fouten

Altijd JSON met minstens `code` en `message` (Nederlands, toonbaar). Edge Functions voegen soms `field` toe.

| HTTP | `code` | Wanneer |
|---|---|---|
| 400 | `validation_failed`, `age_requirement` | Ongeldige invoer |
| 401 | `unauthorized`, `invalid_credentials`, of PostgREST `42501`/`PGRST301` | Niet (meer) ingelogd, of wachtwoord fout. Bij `401` op een RPC: sessie verversen, daarna uitloggen |
| 403 | `account_unavailable` | Verbannen account |
| 404 | `not_found` | Bestaat niet of je mag het niet zien |
| 409 | `username_taken`, `username_change_limit`, `already_friends`, `request_exists`, `friend_limit`, `request_limit` | Conflicten |
| 413 | `payload_too_large` | Body te groot (Edge Functions, 4 KB) |
| 422 | `username_not_allowed` | Gereserveerde of aanstootgevende naam |
| 429 | `rate_limited` | Header `Retry-After` (seconden) |
| 5xx | `server_error` of PostgREST-code | Overig: "Probeer het later opnieuw" |

Supabase Auth zelf geeft fouten als `{ "code": 400, "error_code": "invalid_credentials", "msg": "…" }`;
`supabase-swift` zet die om naar `AuthError`.

## Formaat

- Sleutels in antwoorden: `camelCase`. RPC-parameters: `p_snake_case` (zo heten ze in de database).
- Tijdstippen: ISO 8601 met microseconden en offset (`2026-12-05T18:41:03.285302+00:00`): gebruik
  `ISO8601DateFormatter` met `.withFractionalSeconds`. Datums: `"2026-12-05"`.
- RPC's altijd met **POST** aanroepen (standaard in `supabase-swift`); rate limits werken niet op GET.

## Verschillen met v1 (PR 8)

1. Inloggen via Supabase Auth (JWT 15 min + roterend refresh token) in plaats van eigen opake tokens.
2. Geen e-mailadres en dus geen wachtwoordherstel in v2 (open punt). `email`, `pendingEmail`, `emailVerified`,
   `hasPassword`, `appleLinked` vervallen in `Me`.
3. Sign in with Apple valt voorlopig weg (was standaard uit). Kan later via Supabase Auth's Apple-provider.
4. Paden: `/auth/register` → `functions/v1/register`; `/me/password` → `functions/v1/change-password` (geeft
   geen nieuwe tokens: opnieuw inloggen); `DELETE /me` → `functions/v1/delete-account`; overige endpoints → RPC's
   hierboven. `PUT /me/stats` → `rpc/upload_stats`. `PATCH /me` → tabel `account_settings` + `rpc/change_username`.
5. Uitnodiging geeft geen `url` meer (geen eigen domein/webpagina's).
6. Fouten zonder `{"error": …}`-omhulsel: direct `{code, message}`.

## Samen (studiegroepjes)

Migratie `20261207180000_samen_study_groups.sql`, ontwerp in `docs/samen-ontwerp.md`. Alleen voor ingelogde accounts.
Schrijfacties samen max. 60 per uur, `get_samen` max. 240 per uur.

| Wat | Aanroep | Antwoord |
|---|---|---|
| Overzicht | `rpc/get_samen` | `200 {groups: [StudyGroup], invites: [GroupInvite], updatedAt}` |
| Groepje maken | `rpc/create_study_group {p_name, p_weekly_goal_minutes?, p_share_live?}` | `201 StudyGroup`. `400 validation_failed` (naam 1-30, doel 60-6720 min), `422 name_not_allowed`, `409 group_limit` (max. 3) |
| Naam of doel aanpassen | `rpc/update_study_group {p_group_id, p_name?, p_weekly_goal_minutes?}` | `200 StudyGroup`; alleen beheerder, anders `404` |
| Vriend uitnodigen | `rpc/invite_to_study_group {p_group_id, p_user_id}` | `201 StudyGroup`. `404` (geen vriend, geblokkeerd, geen lid), `409 already_member`, `409 group_full` (4 plekken) |
| Uitnodiging beantwoorden | `rpc/respond_study_group_invite {p_group_id, p_accept, p_share_live?}` | `200 {status: "joined", group}` of `{status: "declined"}`; `409 group_limit` |
| Weggaan / intrekken / verwijderen | `rpc/remove_from_study_group {p_group_id, p_user_id?}` | `204`. Zonder `p_user_id` ga je zelf weg; intrekken mag wie uitnodigde, verwijderen alleen de beheerder |
| "Nu aan het studeren" per groepje | `rpc/set_study_group_live {p_group_id, p_share_live}` | `204` |
| Blok begint / stopt | `rpc/set_studying {p_minutes: 1-240}` / `rpc/stop_studying` | `204`. Zonder groepje met `share_live` bewaart de server niets |

```json
// StudyGroup
{ "id": "uuid", "name": "Bieb-crew", "weeklyGoalMinutes": 2400, "weekStartsOn": "2026-12-07", "weekMinutes": 130,
  "hiddenMembers": 0, "createdAt": "…",
  "members": [ { "user": PublicUser, "role": "owner|member", "status": "active|invited",
                 "weekMinutes": 130 /* null = deelt geen focustijd */, "studyingUntil": "…" /* of null */,
                 "shareLive": true /* alleen bij jezelf, anders null */, "isMe": false } ] }
// GroupInvite
{ "group": { "id": "uuid", "name": "…", "weeklyGoalMinutes": 2400, "memberCount": 2 },
  "invitedBy": PublicUser, "createdAt": "…" }
```

Week = maandag t/m zondag in de tijdzone van de kijker. Wie elkaar geblokkeerd heeft, ziet elkaar niet in een groepje
en telt voor de ander niet mee in `weekMinutes` (`hiddenMembers` zegt hoeveel). Nooit gedeeld: Schermtijd-gegevens,
apps, taken, vakken of gezondheidsgegevens.

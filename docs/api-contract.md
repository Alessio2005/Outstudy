# FocusBlok API v1: definitief contract

Machine-leesbaar: [`openapi.json`](openapi.json) (kopie van de backend; de backend genereert het uit de code). Bron: de backendthread, `/mnt/project-files/backend/`.
Dit document volgt het voorstel van de iOS-kant (`docs/api-contract.md` op de iOS-branch) en noemt
onderaan precies waar en waarom de backend afwijkt.

## Algemeen

| | |
|---|---|
| Basis-URL | `https://<host>/v1`, alleen HTTPS (TLS 1.2+, HSTS). Standaard ATS, geen uitzonderingen nodig |
| Formaat | JSON, UTF-8, sleutels in `camelCase`. Onbekende velden in een request geven `400` |
| Body | maximaal 16 KB (`413 payload_too_large`) |
| Datums | `date` = `"2026-12-05"`, `dateTime` = ISO 8601 UTC |
| ID's | UUID-strings |
| Auth | `Authorization: Bearer <accessToken>` op alles behalve `/auth/*` (en ook op `/auth/logout-all`, `/auth/email/resend`) |

### Foutformaat

```json
{ "error": { "code": "username_taken", "message": "Deze gebruikersnaam is al bezet.", "field": "username" } }
```

| HTTP | `code` | Wanneer |
|---|---|---|
| 400 | `validation_failed` | Veld ontbreekt/ongeldig, `field` noemt het veld (camelCase) |
| 400 | `age_requirement` | `isAtLeast16` is niet `true` |
| 401 | `invalid_credentials` | Login mislukt (zelfde fout voor onbekend account en fout wachtwoord), of huidig wachtwoord fout |
| 401 | `token_expired` | Access token verlopen: één keer `/auth/refresh`, dan opnieuw |
| 401 | `unauthorized` | Geen/ongeldig token of sessie ingetrokken: uitloggen |
| 404 | `not_found` | Bestaat niet, of je mag het niet zien (geblokkeerd ziet er hetzelfde uit) |
| 409 | `username_taken`, `username_required`, `already_friends`, `request_exists`, `friend_limit`, `request_limit` | Conflicten |
| 413 | `payload_too_large` | Body > 16 KB |
| 422 | `username_not_allowed` | Gereserveerde of aanstootgevende naam |
| 429 | `rate_limited` | Header `Retry-After` (seconden) |
| 502 | `apple_unavailable` | Apple niet bereikbaar bij verwijderen van een Apple-account |
| 5xx | `server_error` | Overig |

### Velden

- **Gebruikersnaam:** 3-20 tekens, kleine letters, cijfers, `_` en `.`; begint met letter/cijfer, eindigt niet op `.`,
  geen `..`. Server maakt er kleine letters van. Woordfilter (NL/EN, ook l33t-varianten) en gereserveerde namen.
- **Wachtwoord:** **12**-128 tekens, geen samenstellingseisen; geweigerd als het in een lijst met ~9.000 veelgebruikte
  wachtwoorden staat, te weinig verschillende tekens heeft of de gebruikersnaam bevat. Argon2id op de server.
- **E-mail:** optioneel, max 254 tekens. Wordt pas gekoppeld na klikken op de verificatielink (`pendingEmail` tot dan).

## Tokens

`accessToken` opaak, 15 minuten. `refreshToken` opaak, 30 dagen, roteert bij elke refresh; hergebruik van een oud
refresh token trekt de hele sessie in. Bewaar beide in de Keychain (`AfterFirstUnlockThisDeviceOnly`, geen iCloud).

```json
// AuthResponse
{ "accessToken": "…", "refreshToken": "…", "tokenType": "Bearer", "expiresIn": 900, "user": { /* Me */ } }

// Me
{ "id": "uuid", "username": "sam_studeert", "email": "sam@example.com", "pendingEmail": null,
  "emailVerified": true, "hasPassword": true, "appleLinked": false, "createdAt": "…",
  "timeZone": "Europe/Amsterdam", "sharing": { "focusMinutes": false, "xp": false, "streak": false } }

// PublicUser
{ "id": "uuid", "username": "sam_studeert" }
// Friend
{ "user": PublicUser, "since": "…" }
// FriendRequest
{ "id": "uuid", "from": PublicUser, "to": PublicUser, "createdAt": "…" }
// LeaderboardEntry (rank: gedeelde plaats bij gelijke score, 1, 1, 3)
{ "rank": 1, "user": PublicUser, "value": 340, "isMe": false }
```

## Endpoints

### Account

| Methode | Pad | Body | Antwoord |
|---|---|---|---|
| POST | `/auth/register` | `{username, password, email?, acceptedPrivacyVersion, isAtLeast16}` | `201 AuthResponse` |
| POST | `/auth/login` | `{email, password}` of `{username, password}` (in `email` mag ook een gebruikersnaam) | `200 AuthResponse` |
| POST | `/auth/apple` | `{identityToken, nonce, username?, isAtLeast16?, acceptedPrivacyVersion?}` | `200` bestaand, `201` nieuw, `409 username_required` eerste keer zonder naam. `404` zolang SIWA uit staat |
| POST | `/auth/refresh` | `{refreshToken}` | `200 AuthResponse` |
| POST | `/auth/logout` | `{refreshToken?}` (+ optioneel Bearer) | `204` |
| POST | `/auth/logout-all` | – (Bearer) | `204`, alle apparaten |
| POST | `/auth/password-reset` | `{email}` | altijd `202 {"status":"accepted"}`; mail met link naar webpagina (alleen naar geverifieerd adres) |
| POST | `/auth/email/resend` | – (Bearer) | `202`, nieuwe verificatielink naar `pendingEmail` |
| GET | `/me` | | `200 Me` |
| PATCH | `/me` | `{username?, email?, sharing?: {focusMinutes?, xp?, streak?}}` | `200 Me`. Delen uitzetten **wist** die cijfers. Naam wijzigen max 1x per 30 dagen. Nieuw e-mailadres krijgt een link |
| POST | `/me/password` | `{currentPassword, newPassword}` | `200 AuthResponse`: **alle** sessies ingetrokken, dit apparaat krijgt nieuwe tokens |
| DELETE | `/me` | `{password}` en/of `{appleAuthorizationCode}` | `204`. Wist alles direct; Apple-tokens worden ingetrokken |
| GET | `/me/export` | | `200` JSON met alles wat de server over je heeft |
| POST | `/me/invite` | | `201 {code: "K7Q2-M9XD", url: "https://<host>/i/K7Q2M9XD", expiresAt}`. 7 dagen, max 20 keer, nieuwe code maakt oude ongeldig |

### Statistieken

`PUT /me/stats` → `204`

```json
{ "timeZone": "Europe/Amsterdam",
  "days": [ { "date": "2026-12-05", "focusMinutes": 120 } ],
  "totalFocusMinutes": 4210, "xp": 1234, "streak": 6 }
```

- `days` max 62 items, unieke datums, binnen de laatste 62 dagen (+1 dag speling), `0-1440` minuten.
- `totalFocusMinutes ≥` som van `days`, `xp ≤ 10.000.000`, `streak ≤ 10.000`. Anders `400`.
- `null` laat de oude waarde staan; waarden voor iets wat je niet deelt worden genegeerd (niet opgeslagen).
- Dagen ouder dan 62 dagen wist de server automatisch.

### Vrienden

| Methode | Pad | Body / query | Antwoord |
|---|---|---|---|
| GET | `/users/lookup?username=` | exacte naam | `200 PublicUser` of `404` (ook voor jezelf/geblokkeerd) |
| GET | `/friends` | | `200 {friends: [Friend]}` |
| DELETE | `/friends/{userId}` | | `204` |
| GET | `/friends/requests` | | `200 {incoming: [FriendRequest], outgoing: [FriendRequest]}` |
| POST | `/friends/requests` | `{username}` **of** `{inviteCode}` | `201 FriendRequest`; `200 Friend` bij uitnodigingscode of als de ander jou al een verzoek stuurde |
| POST | `/friends/requests/{id}/accept` | | `200 Friend` (alleen ontvanger) |
| POST | `/friends/requests/{id}/decline` | | `204` (alleen ontvanger) |
| DELETE | `/friends/requests/{id}` | | `204` (alleen verzender) |

Max 200 vrienden, 50 openstaande uitgaande verzoeken.

### Blokkeren en melden

| Methode | Pad | Body | Antwoord |
|---|---|---|---|
| GET | `/blocks` | | `200 {blocked: [PublicUser]}` |
| POST | `/blocks` | `{userId}` | `204`; beëindigt vriendschap en verzoeken in beide richtingen |
| DELETE | `/blocks/{userId}` | | `204` |
| POST | `/reports` | `{userId, reason: username\|cheating\|harassment\|other, details?: ≤500}` | `202` |

### Leaderboard

`GET /leaderboard?period=week|month|all&metric=focusMinutes|xp|streak`

```json
{ "period": "week", "metric": "focusMinutes", "startsOn": "2026-11-30", "entries": [LeaderboardEntry], "updatedAt": "…" }
```

Jij plus geaccepteerde vrienden, alleen wie dat cijfer deelt, nooit geblokkeerden. Week (maandag) en maand in jouw
`timeZone` (laatst gestuurd via `/me/stats`). `xp` en `streak` negeren `period`; `startsOn` is dan `null`.

### Webpagina's (geen API, voor links uit e-mails)

`GET/POST /account/verify?token=`, `GET/POST /account/reset?token=`, `GET /i/{code}`. Geen JavaScript, geen cookies.

## Rate limits

| Wat | Limiet |
|---|---|
| Login | 30/uur per IP, 10/uur per gebruikersnaam of e-mailadres (werkt als lockout, ook voor onbekende accounts) |
| Registreren | 10/uur per IP |
| Wachtwoord vergeten | 10/uur per IP, 5/uur per adres |
| Lookup | 30/uur per gebruiker; vriendverzoeken 30/uur |
| Meldingen | 20/dag; blokkeren 60/uur |
| Stats | 60/uur; leaderboard 120/uur; uitnodigingscodes 20/dag |

## Afwijkingen van het iOS-voorstel (met reden)

1. **Wachtwoord minimaal 12 i.p.v. 10 tekens.** Zonder tweede factor adviseren OWASP/NIST langer; 12 is een compromis.
2. **`isAtLeast16: true` verplicht bij registreren.** AVG art. 8 (NL: 16 jaar). Jonger: app werkt zonder account.
3. **E-mail optioneel en pas gekoppeld na verificatie.** Registreren met een bezet adres geeft hetzelfde antwoord
   (`201`) als met een vrij adres; de eigenaar krijgt een waarschuwingsmail. Zo verraadt registreren niet wie
   een account heeft. Daarom bestaat `email_taken` niet. Nieuw in `Me`: `pendingEmail`, `emailVerified`.
4. **Inloggen kan ook met gebruikersnaam** (`username` of gebruikersnaam in `email`).
5. **`POST /me/password` geeft `200 AuthResponse` i.p.v. `204`.** Alle sessies (ook deze) worden ingetrokken;
   de app krijgt meteen nieuwe tokens.
6. **Foutcode `age_requirement`, `username_required`, `friend_limit`, `request_limit`, `payload_too_large`,
   `apple_unavailable`** zijn toegevoegd.
7. **Sign in with Apple (`/auth/apple`)** toegevoegd, standaard uit. Niet verplicht (geen andere third-party login,
   richtlijn 4.8), maar klaar voor gebruik. App stuurt `sha256(nonce)` naar Apple en de ruwe `nonce` naar ons.
   Verwijderen van zo'n account vraagt een verse `appleAuthorizationCode` (TN3194).
8. **`POST /auth/email/resend`, `POST /auth/logout-all`** toegevoegd.
9. **Meldingen anonimiseren** de melder bij accountverwijdering; meldingen *over* een verwijderd account worden gewist.

# API-contract FocusBlok Vrienden (voorstel v1)

Status: **voorstel van de iOS-kant**, december 2026. De backend legt dit vast in OpenAPI; wijzigingen graag
in beide documenten tegelijk. De iOS-app bouwt hier nu tegen een mock (`MockSocialAPI`) tegenaan.

## Uitgangspunten

- **Optioneel.** FocusBlok werkt volledig zonder account. Inloggen is alleen nodig voor vrienden en het leaderboard.
- **Dataminimalisatie.** De server krijgt alleen: e-mailadres, gebruikersnaam, wachtwoord (alleen bij registreren
  en inloggen, via TLS) en de **geaggregeerde** cijfers die de gebruiker zelf kiest te delen.
  Nooit: Schermtijd-gegevens, gekozen apps of blokkeerlijsten, taaknamen, vakken, parkeerlijst, pogingen,
  tijdstippen van blokken.
- **Wat niet gedeeld wordt, wordt niet verstuurd.** Zet iemand een cijfer uit, dan stuurt de app `null` en
  **verwijdert** de server dat cijfer (niet alleen verbergen).
- **Account verwijderen** kan in de app (Apple 5.1.1(v)) en verwijdert alles direct en definitief.
- **Blokkeren en rapporteren** van andere gebruikers (Apple 1.2), gebruikersnamen worden gefilterd.

## Algemeen

| | |
|---|---|
| Basis-URL | `https://<host>/v1` (alleen HTTPS, TLS 1.2+, HSTS; de app gebruikt standaard ATS zonder uitzonderingen) |
| Formaat | JSON, UTF-8, `Content-Type: application/json` |
| Sleutels | `camelCase` |
| Datums | `date` = `"2026-12-05"` (kalenderdag van de gebruiker), `dateTime` = ISO 8601 UTC `"2026-12-05T14:00:00Z"` |
| ID's | UUID-strings |
| Authenticatie | `Authorization: Bearer <accessToken>` op alles behalve `/auth/*` |
| Taal | Header `Accept-Language: nl` (foutteksten mogen Nederlands zijn; de app toont bij voorkeur eigen teksten op basis van `code`) |
| Versie | Header `X-Client-Version: 1.0.0 (12)` ter informatie |

### Foutformaat

```json
{ "error": { "code": "username_taken", "message": "Deze gebruikersnaam is al bezet." } }
```

| HTTP | `code` | Wanneer |
|---|---|---|
| 400 | `validation_failed` | Veld ontbreekt of is ongeldig. Optioneel `"field": "password"` in het error-object |
| 401 | `invalid_credentials` | Login mislukt (zelfde fout voor onbekend e-mailadres en fout wachtwoord) |
| 401 | `token_expired` | Access token verlopen: app ververst en probeert opnieuw |
| 401 | `unauthorized` | Geen of ongeldig token, of refresh token ingetrokken: app logt uit |
| 403 | `forbidden` | Bijvoorbeeld een geblokkeerde gebruiker |
| 404 | `not_found` | Gebruiker, verzoek of uitnodiging bestaat niet (of is geblokkeerd: zelfde antwoord) |
| 409 | `username_taken`, `email_taken`, `already_friends`, `request_exists` | Conflicten |
| 422 | `username_not_allowed` | Gebruikersnaam valt door het woordfilter |
| 429 | `rate_limited` | Te veel pogingen; header `Retry-After` in seconden |
| 5xx | `server_error` | Overig |

`email_taken` mag om privacyredenen ook als generieke `validation_failed` terugkomen; de app kan met beide overweg.

### Regels voor velden

- **Gebruikersnaam:** 3–20 tekens, `^[a-z0-9_.]+$` (de app maakt er kleine letters van), uniek zonder hoofdletter-
  verschil, niet beginnen of eindigen met `.`, woordfilter op de server.
- **Wachtwoord:** 10–128 tekens, geen andere samenstellingseisen (NIST 800-63B). Server checkt tegen lijst van
  gelekte wachtwoorden (bijvoorbeeld HIBP k-anonymity). Server hasht met **Argon2id**; nooit loggen.
- **E-mail:** max 254 tekens, alleen voor inloggen en wachtwoordherstel. Nooit zichtbaar voor andere gebruikers.

## Tokens

- `accessToken`: kort geldig (15 minuten), opaak of JWT, de app kijkt er niet in.
- `refreshToken`: 30 dagen, **roterend**: elke `/auth/refresh` levert een nieuw paar en maakt het oude ongeldig.
  Hergebruik van een oud refresh token trekt de hele sessie in.
- De app bewaart beide in de **Keychain** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, geen iCloud-sync).

```json
// AuthResponse
{
  "accessToken": "…",
  "refreshToken": "…",
  "expiresIn": 900,
  "user": { /* Me */ }
}
```

## Objecten

```json
// Me (alleen voor de gebruiker zelf)
{
  "id": "uuid",
  "username": "sam_studeert",
  "email": "sam@example.com",
  "createdAt": "2026-12-05T14:00:00Z",
  "sharing": { /* SharingSettings */ }
}

// SharingSettings (standaard bij registreren: alles false; de app vraagt erna wat je wilt delen)
{
  "focusMinutes": true,   // focusminuten per dag en totaal
  "xp": false,            // XP en level
  "streak": true          // huidige streak in dagen
}

// PublicUser (wat anderen van je zien)
{ "id": "uuid", "username": "sam_studeert" }

// Friend
{ "user": { /* PublicUser */ }, "since": "2026-12-05T14:00:00Z" }

// FriendRequest
{
  "id": "uuid",
  "from": { /* PublicUser */ },
  "to": { /* PublicUser */ },
  "createdAt": "2026-12-05T14:00:00Z"
}

// LeaderboardEntry
{
  "rank": 1,              // gedeelde plaats bij gelijke score (1, 1, 3)
  "user": { /* PublicUser */ },
  "value": 340,           // focusminuten, XP of streak-dagen
  "isMe": false
}
```

## Endpoints

### Account

| Methode | Pad | Body | Antwoord |
|---|---|---|---|
| POST | `/auth/register` | `{ "email", "password", "username", "acceptedPrivacyVersion": "2026-12" }` | `201 AuthResponse` |
| POST | `/auth/login` | `{ "email", "password" }` | `200 AuthResponse` |
| POST | `/auth/refresh` | `{ "refreshToken" }` | `200 AuthResponse` |
| POST | `/auth/logout` | `{ "refreshToken" }` | `204` (trekt dit refresh token in) |
| POST | `/auth/password-reset` | `{ "email" }` | `202` altijd, ook bij onbekend adres. De server mailt een link naar een webpagina waar je een nieuw wachtwoord kiest; dat deel zit niet in de app |
| GET | `/me` | | `200 Me` |
| PATCH | `/me` | `{ "username"?, "sharing"?: SharingSettings }` | `200 Me`. Een gedeeld cijfer uitzetten **wist** de bijbehorende statistieken op de server |
| POST | `/me/password` | `{ "currentPassword", "newPassword" }` | `204`, trekt alle andere sessies in |
| DELETE | `/me` | `{ "password" }` | `204`. Verwijdert direct: account, statistieken, vriendschappen, verzoeken, uitnodigingen, blokkades die deze gebruiker maakte, sessies. Rapporten over anderen worden geanonimiseerd bewaard zolang nodig voor moderatie |
| GET | `/me/export` | | `200` JSON met alles wat de server over je heeft (AVG art. 15/20) |

### Statistieken (alleen wat gedeeld wordt)

`PUT /me/stats` — de app stuurt dit na elk afgerond blok en bij openen van de app (hooguit één keer per 5 minuten).

```json
{
  "timeZone": "Europe/Amsterdam",
  "days": [                          // alleen als sharing.focusMinutes; anders null
    { "date": "2026-12-01", "focusMinutes": 95 },
    { "date": "2026-12-05", "focusMinutes": 120 }
  ],
  "totalFocusMinutes": 4210,         // alleen als sharing.focusMinutes; anders null
  "xp": 1234,                        // alleen als sharing.xp; anders null
  "streak": 6                        // alleen als sharing.streak; anders null
}
```

- `days`: de laatste **62 dagen** met minuten > 0 (genoeg voor week en maand). De server vervangt per datum.
- Validatie op de server: `0 ≤ focusMinutes ≤ 1440` per dag, `date` niet in de toekomst (+1 dag speling voor
  tijdzones), `totalFocusMinutes ≥` som van `days`, `xp ≤ 10_000_000`, `streak ≤ 10_000`. Anders `400`.
- Een veld dat `null` is terwijl het gedeeld wordt: server laat de oude waarde staan. Een veld met waarde terwijl
  het niet gedeeld wordt: server negeert het.
- Antwoord `204`.

### Vrienden

| Methode | Pad | Body / query | Antwoord |
|---|---|---|---|
| GET | `/users/lookup?username=sam_studeert` | exacte naam (geen zoeken op deel, tegen het afstruinen van namen) | `200 PublicUser` of `404` |
| GET | `/friends` | | `200 { "friends": [Friend] }` |
| DELETE | `/friends/{userId}` | | `204` (beide kanten zijn geen vrienden meer, zonder melding) |
| GET | `/friends/requests` | | `200 { "incoming": [FriendRequest], "outgoing": [FriendRequest] }` |
| POST | `/friends/requests` | `{ "username" }` **of** `{ "inviteCode" }` | `201 FriendRequest`. Met een geldige `inviteCode` worden jullie direct vrienden: `200 Friend` |
| POST | `/friends/requests/{id}/accept` | | `200 Friend` |
| POST | `/friends/requests/{id}/decline` | | `204` (de ander ziet geen verschil met "nog niet beantwoord") |
| DELETE | `/friends/requests/{id}` | | `204` (eigen verzoek intrekken) |
| POST | `/me/invite` | | `201 { "code": "K7Q2-M9XD", "url": "https://<host>/i/K7Q2M9XD", "expiresAt": "…" }`. Code 8 tekens uit `23456789ABCDEFGHJKMNPQRSTUVWXYZ`, 7 dagen geldig, maximaal 20 keer te gebruiken; een nieuwe code maakt de vorige ongeldig |

- Maximaal 200 vrienden en 50 openstaande uitgaande verzoeken.
- Verzoek naar iemand die jou blokkeerde of die jij blokkeerde: `404` (geen verschil zichtbaar).
- Tot de backend een domein met Universal Links heeft, opent de app links als `focusblok://invite/K7Q2M9XD`
  en kan je de code ook overtypen. Liefst levert `https://<host>/i/<code>` een webpagina met de code en een
  App Store-link, en later een `apple-app-site-association` voor Universal Links.

### Blokkeren en rapporteren

| Methode | Pad | Body | Antwoord |
|---|---|---|---|
| GET | `/blocks` | | `200 { "blocked": [PublicUser] }` |
| POST | `/blocks` | `{ "userId" }` | `204`. Beëindigt de vriendschap en verwijdert openstaande verzoeken in beide richtingen |
| DELETE | `/blocks/{userId}` | | `204` |
| POST | `/reports` | `{ "userId", "reason": "username" \| "cheating" \| "harassment" \| "other", "details"?: string ≤ 500 }` | `202`. De server bevestigt; moderatie binnen 24 uur (Apple 1.2) |

### Leaderboard

`GET /leaderboard?period=week|month|all&metric=focusMinutes|xp|streak`

```json
{
  "period": "week",
  "metric": "focusMinutes",
  "startsOn": "2026-11-30",          // null bij "all"
  "entries": [ /* LeaderboardEntry, gesorteerd op rank */ ],
  "updatedAt": "2026-12-05T14:00:00Z"
}
```

- Alleen jijzelf en je vrienden, en alleen wie dat cijfer deelt. Deel je het zelf niet, dan sta je er niet in
  (en zie je wel de anderen; de app legt uit dat jij er niet in staat).
- `week` = maandag t/m zondag, `month` = kalendermaand, beide in de `timeZone` van de opvrager.
- `xp` en `streak` hebben geen periode: de server negeert `period` en geeft de huidige waarde.
- Geblokkeerde gebruikers komen nooit voor.

## Rate limits (voorstel)

- `/auth/login`, `/auth/register`, `/auth/password-reset`: 10 per uur per IP en per e-mailadres.
- `/users/lookup`, `POST /friends/requests`: 30 per uur per gebruiker.
- `/reports`: 20 per dag per gebruiker.
- Overige: 120 per minuut per gebruiker.

## Wat de app doet bij fouten

- `401 token_expired` → één keer `/auth/refresh`, dan het oorspronkelijke verzoek opnieuw.
- `401 unauthorized` of refresh mislukt met `401` → tokens uit de Keychain, terug naar het welkomstscherm
  van Vrienden. Lokale gegevens blijven altijd staan.
- Geen netwerk → de rest van de app werkt gewoon; het leaderboard toont de laatst geladen stand met een melding.

# Threat model FocusBlok backend

Methode: STRIDE per onderdeel, met de maatregel en waar die getest wordt. Laatst bijgewerkt: december 2026.

## Wat beschermen we

| Bezit | Waarom gevoelig |
|---|---|
| Wachtwoorden | hergebruik op andere sites door studenten |
| E-mailadressen | PII, phishing |
| Sessietokens | overname account |
| Vriendschappen, blokkades, meldingen | sociale gegevens, intimidatie |
| Focuscijfers (geaggregeerd, opt-in) | gedrag; laag risico maar wel persoonsgegeven |

**Bewust niet opgeslagen** (kan dus ook niet lekken): Schermtijd-gegevens, gekozen apps/blokkeerlijsten, taaknamen,
vakken, notities, tijdstippen van blokken, geboortedatum, IP-adressen (alleen als HMAC in rate-limit-tellers, 2 dagen),
apparaat-ID's, tracking/analytics.

## Vertrouwensgrenzen

```
iPhone-app ──TLS──▶ Caddy (TLS, HSTS) ──▶ API-container (geen root, read-only) ──▶ Postgres (alleen intern netwerk)
     ▲                                          │
     └── Apple (Sign in with Apple, optioneel) ◀┘ ──▶ SMTP-provider (EU)
```

## Dreigingen en maatregelen

| # | Dreiging (STRIDE) | Maatregel | Test |
|---|---|---|---|
| 1 | **S** Wachtwoord raden / credential stuffing | Rate limit 30/uur per IP en 10/uur per account-identifier (ook voor onbestaande); lijst ~9k veelgebruikte wachtwoorden; min. 12 tekens | `test_login_rate_limit_per_identifier`, `test_weak_passwords_rejected` |
| 2 | **I** Database-lek → wachtwoorden kraken | Argon2id m=19 MiB, t=2, p=1 (OWASP), unieke salt; optionele pepper (HMAC) buiten DB; automatisch rehashen bij strengere parameters | `test_password_stored_as_argon2id_with_owasp_params`, `test_rehash_on_login_when_pepper_added` |
| 3 | **I** Database-lek → sessies overnemen | Tokens 256 bit random, alleen SHA-256 in DB; access 15 min | `test_password_stored_as_argon2id…` (hashlengte) |
| 4 | **S** Gestolen refresh token | Rotatie bij elk gebruik; hergebruik trekt de hele sessie in; Keychain `ThisDeviceOnly` | `test_refresh_rotates_and_reuse_revokes_session` |
| 5 | **S** Sessie blijft geldig na uitloggen/wachtwoordwissel/verwijderen | Server-side sessies (opaak, geen JWT): direct intrekbaar; wachtwoordwissel en reset trekken alle sessies in | `test_logout_revokes_session_only`, `test_change_password_revokes_other_sessions`, `test_password_reset_flow…` |
| 6 | **I** Account-enumeratie | Zelfde fout en (dummy-hash) timing bij login; reset altijd 202; registreren met bezet e-mailadres geeft zelfde 201 + waarschuwingsmail aan eigenaar; geblokkeerd = onbekend (404) | `test_login_with_username_and_wrong_password_same_error`, `test_register_with_taken_email_does_not_enumerate`, `test_block_hides_everything…` |
| 7 | **E** IDOR: andermans verzoek accepteren, vriend verwijderen, cijfers zien | Elke query filtert op `cur.user.id`; verzoek alleen door ontvanger accepteren/weigeren, alleen door verzender intrekken; leaderboard alleen jij + vrienden met opt-in | `test_no_idor_on_requests`, `test_leaderboard_friends_only_and_sharing` |
| 8 | **T** SQL-injectie | Alleen SQLAlchemy ORM/Core met parameters; geen string-SQL met invoer | code review, ruff `S` |
| 9 | **D** Grote/veel verzoeken | Body max 16 KB (app én Caddy), limieten op lijsten (62 dagen, 200 vrienden, 50 verzoeken), rate limits per endpoint | `test_body_limit`, `test_friend_request_rate_limit` |
| 10 | **D** Argon2 als DoS-versterker | Rate limits vóór hashing; wachtwoord max 128 tekens | `test_login_rate_limit…` |
| 11 | **T** Valsspelen op leaderboard | Grenzen per veld (1440 min/dag, totaal ≥ som), dagen alleen laatste 62; melden met reden `cheating`; ban via admin | `test_stats_validation` |
| 12 | **R** Ontkennen van acties / misbruik onderzoeken | Auditlog (login, wijzigingen, meldingen) met pseudonieme HMAC-ID, zonder PII, 90 dagen | `test_audit_log_has_no_pii` |
| 13 | **I** Gevoelige data in logs | Alleen methode, route-sjabloon, status, duur; geen query, body, headers, IP; SQL-parameters verborgen; Caddy-access-log uit | `test_logs_contain_no_secrets` |
| 14 | **S** Phishing via maillinks / mailscanner gebruikt link | GET-pagina voert niets uit, alleen POST; eenmalige tokens (verificatie 24 u, reset 30 min); geen JS, strikte CSP, `Referrer-Policy: no-referrer` | `test_email_verification_flow`, `test_html_pages_have_strict_csp` |
| 15 | **S** Vervalst Apple-token | PyJWT met Apple JWKS, RS256, `aud`=bundle-ID, `iss`, `exp`, nonce (sha256) vergeleken in constante tijd | `test_apple_token_verification_rejects_bad_tokens` |
| 16 | **I** Onderschepping | Alleen HTTPS (Caddy, Let's Encrypt), HSTS 2 jaar, app weigert niet-HTTPS achter proxy | `test_https_required_behind_proxy` |
| 17 | **E** Aanstootgevende namen / intimidatie (Apple 1.2) | Woordfilter + gereserveerde namen; blokkeren; melden; moderatie-CLI (rename/ban), contactadres | `test_username_rules_and_filter`, `test_report`, `test_admin_ban_and_reports` |
| 18 | **E** Onveilige productieconfig | App start niet in productie met dev-geheimen, zonder HTTPS-afdwinging of met mail naar bestand; `/docs` uit in productie | `test_production_config_refuses_insecure_defaults` |
| 19 | **T** Supply chain | Exact vastgepinde dependencies met hashes, `pip-audit` in CI, images en Actions op digest/SHA, container als non-root, read-only, `cap_drop: ALL` | CI |
| 20 | **I** Gegevens langer bewaard dan nodig | Bewaartermijnen afgedwongen door `jobs` (zie privacy-backend.md); accountverwijdering wist alles via `ON DELETE CASCADE` | `test_retention…`, `test_delete_account_wipes_all_data` |

## Bekende restrisico's

- **Lockout-DoS:** iemand kan met foute pogingen een gebruikersnaam 1 uur blokkeren. Bewuste afweging tegen
  wachtwoord raden; bij misbruik IP-limiet verlagen of CAPTCHA overwegen.
- **Gebruikersnamen zijn vindbaar** via exacte lookup (nodig om vrienden toe te voegen); beperkt tot 30/uur per account.
- **Geen tweede factor.** Passkeys zijn de logische volgende stap (Associated Domains en een eigen domein nodig).
- **Back-ups** bevatten verwijderde accounts nog maximaal 14 dagen.
- **Woordfilter** is nooit volledig; moderatie via meldingen vangt de rest op.
- **Rate limits** zitten in Postgres; bij grote schaal liever Redis of limieten in Caddy.

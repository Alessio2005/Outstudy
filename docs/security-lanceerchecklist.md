# Lanceerchecklist beveiliging (20 punten)

Getoetst op 11 december 2026 aan de lijst "20 things to have Claude do before launching your app".
Bronnen: deze repository (alle branches), de live Supabase-database (alleen gelezen) en
[security-test-rapport.md](security-test-rapport.md).

Uitkomst: **17 gedaan, 1 nu opgelost in deze PR (20), 1 deels (12), 1 niet van toepassing (9)**.
Punten 16 en 18 gelden maar half voor een iOS-app; wat wél geldt is in orde.

| # | Punt | Uitkomst | Hoe / bewijs |
|---|------|----------|--------------|
| 1 | API-sleutels verbergen | Gedaan | De app bevat alleen de publishable key. De service-role-sleutel staat alleen in de omgeving van de Edge Functions; App Store Connect-sleutels alleen als GitHub-secret. `SocialConfig` weigert `sb_secret_`-sleutels en service-role-JWT's. |
| 2 | Geheimen uit Git-geschiedenis | Gedaan | gitleaks over alle 112 commits van alle branches: niets gevonden (alleen testwachtwoorden en de publieke sleutel). Demo-wachtwoord van App Review staat niet in Git. Push protection staat aan. **Nieuw:** gitleaks draait nu bij elke push (`beveiligingsscan.yml`). |
| 3 | Publieke DB-sleutel gebruiken | Gedaan | `sb_publishable_…` in `project.yml`; dat is de bedoelde publieke sleutel. |
| 4 | RLS aan | Gedaan | Live: RLS aan op alle 13 tabellen in `public` en `private`. De drie Samen-tabellen (nog niet live) hebben RLS in het SQL-bestand. Geen storage-buckets. |
| 5 | Gevoelige data versleutelen | Gedaan | Supabase versleutelt opslag (AES-256) en verkeer (TLS). Tokens in de Keychain (`AfterFirstUnlockThisDeviceOnly`). Health-data wordt niet bewaard of verstuurd. Back-ups met `age` versleuteld. |
| 6 | Auth server-side | Gedaan | Elke RPC leest `auth.uid()` in de database; Edge Functions controleren het JWT zelf en vragen bij wachtwoord wijzigen of account verwijderen het huidige wachtwoord. |
| 7 | Recordtoegang afsluiten | Gedaan | RLS-policies plus kolomrechten: `anon` kan geen enkele tabel lezen, alleen `resolve_login` aanroepen. pgTAP-tests in CI (`supabase-security.yml`). |
| 8 | Veldmanipulatie blokkeren | Gedaan | `authenticated` heeft op geen enkele tabel UPDATE-rechten; alles loopt via RPC's met controles (S-2: cijfers moeten fysiek mogelijk zijn). |
| 9 | Veilige sessiecookies | N.v.t. | Native app, geen cookies. Gelijkwaardig: tokens in de Keychain, JWT verloopt na 15 minuten, refresh-tokens roteren. |
| 10 | Wachtwoorden hashen | Gedaan | Supabase Auth (bcrypt). Eigen regels: 12-128 tekens, zwakke wachtwoorden geweigerd. |
| 11 | Rate limit op inlog | Gedaan | Supabase Auth: 30 inlog/registratiepogingen per 5 minuten per IP. Registratie: 10 per uur per IP, 200 per uur totaal. Ook limieten op wachtwoord wijzigen, verwijderen, vriendverzoeken, meldingen en ranglijst. `resolve_login` lekt niet of een naam bestaat (S-1). |
| 12 | Botbescherming | **Deels** | Wel: rate limits, naamfilter, geen e-mail of sms (dus geen spamkanaal). Niet: CAPTCHA of App Attest. Risico: een bot kan de globale limiet (200/uur) opmaken, zodat echte registraties een uur blokkeren. Advies hieronder. |
| 13 | Geparametriseerde queries | Gedaan | De app praat alleen met PostgREST/RPC (geparametriseerd). De twee dynamische `execute`-statements gebruiken `$1`-binding, geen tekstsamenvoeging met invoer. |
| 14 | Alle input valideren | Gedaan | In de database en Edge Functions, niet alleen in de app: naamfilter, lengtes, wachtwoordregels, plausibele cijfers. |
| 15 | Gebruikerscontent escapen | Gedaan | Er is geen vrije tekst behalve de gebruikersnaam (beperkte tekenset, gefilterd). SwiftUI toont tekst als platte tekst; geen webview. |
| 16 | Uploads beperken | N.v.t. | Geen uploads: geen storage-buckets, Storage niet gebruikt. |
| 17 | API-responses trimmen | Gedaan | Kolomrechten per tabel; RPC's geven alleen wat het scherm nodig heeft; foutmeldingen zonder interne details, `Cache-Control: no-store`. |
| 18 | Security headers | N.v.t. | Geen eigen webapp. Support- en privacypagina's zijn statisch (GitHub Pages, geen formulieren of scripts). |
| 19 | HTTPS afdwingen | Gedaan | App Transport Security staat aan zonder uitzonderingen; Supabase en GitHub Pages zijn alleen HTTPS. |
| 20 | Dependencies scannen | **Opgelost in deze PR** | Er zijn geen Swift-pakketten; de Edge Functions gebruiken alleen `@supabase/supabase-js@2.120.0` (vast). Nieuw: `npm audit` daarop in CI (nu 0 kwetsbaarheden), wekelijks opnieuw, en Dependabot voor de GitHub Actions. Alle Actions zijn nu vastgepind op een commit. |

## Nog te doen (niet in deze PR)

1. **Botbescherming bij registratie (punt 12).** Advies: Apple App Attest in de register-functie
   (alleen echte iPhones met de echte app kunnen dan registreren). Dat is een middelgrote klus
   (app + Edge Function). Alternatief: Cloudflare Turnstile, maar dat vraagt een webview in de app.
   Tot die tijd: houd de logs van `register` in de gaten na de lancering.
2. **Gelekte-wachtwoordcheck (HIBP).** De enige melding van de Security Advisor; alleen op Supabase Pro.
   Bij overstap naar Pro aanzetten in Authentication > Sign In / Providers > Password.
3. **Auth-rate-limits controleren** in het dashboard (Authentication > Rate Limits); de waarden hierboven
   zijn de standaard en kunnen niet via SQL worden gelezen.

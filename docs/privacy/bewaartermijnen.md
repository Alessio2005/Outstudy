# Bewaartermijnen Outstudy (Supabase-versie)

*Vastgesteld als concept op 5 december 2026. Bron van waarheid voor de privacyverklaring (§4 en §6) en het
verwerkingsregister. Verandert een termijn, pas dan alle drie aan.*

## Overzicht

| Gegeven | Waar | Termijn | Hoe uitgevoerd | Status |
|---|---|---|---|---|
| Account (profiel, instellingen, cijfers, vrienden, blokkades, uitnodiging, sessies) | `auth.users` + cascade | Tot verwijderen door gebruiker, of **24 maanden** na laatste activiteit | `delete-account` (direct); `private.run_retention()` elk uur | ✅ PR 10, **fout in activiteitsmeting**, zie A |
| Dagcijfers focusminuten | `public.daily_focus` | **62 dagen**; direct weg bij delen uit | `run_retention` + trigger op `account_settings` + `upload_stats` | ✅ PR 10 |
| Totaal, focus-XP, streak | `public.user_stats` | Tot delen uit (direct gewist) of account weg | trigger `account_settings_after_update` | ✅ PR 10 |
| Open vriendverzoeken | `public.friend_requests` | **30 dagen** | `run_retention` | ➕ voorstel B |
| Uitnodigingscode (hash) | `private.invites` | **7 dagen** | `run_retention` | ✅ PR 10 |
| Meldingen | `private.reports` | **180 dagen** na afhandeling; meldingen over een verwijderd account direct (cascade); melder wordt `null` als die zijn account verwijdert | `run_retention` + FK's | ✅ PR 10 |
| Open (onafgehandelde) meldingen | `private.reports` | Tot afgehandeld. **Proces:** binnen 24 uur afhandelen (fase 4) | handmatig | 👤 |
| Tellers tegen misbruik | `private.rate_limits` | **2 dagen** | `run_retention` | ✅ PR 10 |
| Inlogsessies (IP, user agent) en refresh tokens | `auth.sessions`, `auth.refresh_tokens` | Tot uitloggen of **180 dagen** zonder verversen | `run_retention` | ➕ voorstel C |
| Auth-auditlog (IP) | `auth.audit_log_entries` | **30 dagen** | `run_retention` | ➕ voorstel D |
| Verbannen account | `account_settings.banned_at`, `auth.users.banned_until` | Valt onder de 24 maanden (verbannen accounts loggen niet meer in, dus worden na 24 maanden gewist) | `run_retention` | ✅ |
| API- en databaselogs van Supabase (IP) | Supabase-platform | **1 dag** (Free) / **7 dagen** (Pro) | Supabase, niet instelbaar | ✅ (afhankelijk van plan) |
| Back-ups | Supabase-platform | Free: **geen** automatische back-ups. Pro: **7 dagen** | Supabase; eigen back-ups (fase 1) moeten zelf een termijn krijgen | 👤 keuze fase 1 |
| pg_cron-logboek (geen persoonsgegevens) | `cron.job_run_details` | 30 dagen | `run_retention` | ➕ voorstel |
| Moderatienotificatie (webhook) | externe dienst (bijv. Discord) | Volgens die dienst; bevat reden en gebruikersnaam | handmatig opruimen, of geen webhook gebruiken | 👤 |
| Studiegroepjes (Samen) | `public.study_groups`, `study_group_members` | Tot het groepje of het account verwijderd wordt; open uitnodigingen **30 dagen**; laatste lid weg = groepje weg | RPC's + `private.cleanup_samen()` (pg_cron `outstudy-samen-cleanup`, elk kwartier) | ✅ migratie `20261207180000` |
| "Nu aan het studeren" | `public.study_presence` | Weg bij stoppen, uiterlijk **1 uur** na de eindtijd | `private.cleanup_samen()` | ✅ migratie `20261207180000` |
| Koppeling Apple/Google (aanbieder, `sub`, bij Apple refresh token) | `private.social_identities` | Tot het account verwijderd wordt (cascade); bij Apple wordt het token bij verwijderen ingetrokken | `delete-account` | ✅ migratie `20261211130000` |
| Gegevens op de iPhone | App Group | Tot de gebruiker ze wist of de app verwijdert | app | ✅ |

Legenda: ✅ werkt in de code · ➕ voorstel in [`bewaartermijnen-voorstel.sql`](bewaartermijnen-voorstel.sql) · 👤 actie
voor een mens.

## Bevindingen bij de controle van PR 10

**A. Actieve gebruikers kunnen na 24 maanden gewist worden (fout).** `run_retention` kijkt naar
`auth.users.last_sign_in_at`. Supabase zet dat alleen bij echt inloggen, niet bij het verversen van een token. Wie met
supabase-swift ingelogd blijft, logt nooit opnieuw in en wordt dus 24 maanden na de eerste inlog gewist, ook als die
persoon de app elke dag gebruikt. **Voorstel:** kolom `account_settings.last_active_at`, die de opruimtaak eerst bijwerkt
uit `auth.sessions` (laatste verversing), en de 24 maanden laten rekenen vanaf de laatste van: aanmaken, inloggen,
verversen, upload van cijfers.

**B. Open vriendverzoeken bleven onbeperkt staan.** De eerdere privacytekst noemde 30 dagen. Voorstel: 30 dagen.

**C. Sessies met IP-adres en user agent bleven onbeperkt staan.** Refresh tokens van Supabase verlopen niet vanzelf (de
instellingen voor een maximale sessieduur zijn een Pro-functie). Voorstel: sessies die 180 dagen niet ververst zijn
verwijderen. Gevolg voor de gebruiker: na een half jaar niet openen moet je opnieuw inloggen.

**D. Auth-auditlog.** Supabase Auth kan inlog-, uitlog- en wachtwoordgebeurtenissen met IP-adres in
`auth.audit_log_entries` schrijven. Voorstel: na 30 dagen verwijderen (alleen als de tabel bestaat).

**E. Back-ups (tekstfout in `docs/supabase-backend.md`).** Daar staat "Free: dagelijks, 7 dagen bewaard". Volgens de
[prijspagina](https://supabase.com/pricing) en [docs](https://supabase.com/docs/guides/platform/backups) heeft het
Free-plan **geen** automatische back-ups; Pro bewaart dagelijkse back-ups 7 dagen. De privacyverklaring heeft daarom
twee varianten (§6); kies er één als fase 1 beslist over het plan en eigen back-ups.

**F. Verwerker en doorgifte (tekstfout in `docs/supabase-backend.md`).** Daar staat het EU-VS Data Privacy Framework.
Supabase's eigen [FAQ over doorgifte](https://supabase.com/legal/privacy-resources/data-residency-and-transfers-faq)
noemt de standaardcontractbepalingen (SCC's) in de DPA als grondslag, en Supabase Pte. Ltd. (Singapore) als
hoofdverwerker naast Supabase, Inc. (VS). De DPA maakt automatisch deel uit van de voorwaarden ("acceptance of the
Agreement shall have the same effect as signing the SCCs"); los ondertekenen is niet nodig, wel een kopie (pdf)
bewaren bij het verwerkingsregister.

## Uitvoering

1. De Supabase-thread neemt [`bewaartermijnen-voorstel.sql`](bewaartermijnen-voorstel.sql) over als nieuwe migratie,
   met de pgTAP-tests die onderaan dat bestand staan. Ik heb de functie getest tegen een nagebootst `auth`-schema in
   gewone Postgres 16: actieve gebruiker met oude inlog blijft, oude gebruiker verdwijnt, demo-account blijft, sessie
   van 200 dagen verdwijnt en `last_active_at` blijft bewaard, verzoek van 31 dagen verdwijnt. **Niet** getest tegen een
   echte Supabase-stack (rechten van `postgres` op `auth.sessions` en `auth.audit_log_entries` daar nog controleren).
2. Controleren in productie (eens per maand, of na een wijziging):
   `select * from cron.job_run_details where command like '%run_retention%' order by start_time desc limit 5;`
   en de uitkomst van `select private.run_retention();` bekijken.
3. Een termijn wijzigen = deze tabel, de privacyverklaring §4 en het verwerkingsregister tegelijk aanpassen, en de
   privacyversie ophogen als de verandering voor gebruikers nadelig is.

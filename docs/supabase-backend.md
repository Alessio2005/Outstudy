# Outstudy-backend op Supabase

Vervangt de eigen FastAPI + Postgres-backend voor Hetzner (PR 8, gesloten zonder te mergen). Zelfde functies en eisen, maar zonder eigen
server: Supabase (Postgres, Auth, Edge Functions) in de EU-regio Frankfurt. Contract voor de app:
[`supabase-contract.md`](supabase-contract.md).

## Wat waar staat

| Pad | Inhoud |
|---|---|
| `supabase/migrations/` | Schema, RLS, functies, woordfilter, bewaartermijnen (pg_cron) |
| `supabase/functions/register`, `social-login`, `change-password`, `delete-account` | Edge Functions (Deno, `supabase-js` 2.120.0 gepind) |
| `supabase/functions/_shared/` | Gedeelde code en de wachtwoordcontrole (`passwords.ts`) |
| `supabase/tests/database/rls.test.sql` | 48 pgTAP-tests: RLS, rechten, cascade bij verwijderen |
| `supabase/tests/e2e_api.py` | 55 controles van begin tot eind tegen de lokale stack (Auth + REST + Edge Functions) |
| `supabase/scripts/seed_demo.sql` | Demo-accounts voor App Review (elke nacht ververst door `private.refresh_review_demo`) |
| `supabase/filters/` | Bron en testset van het gebruikersnaamfilter; `scripts/username_filter.py` genereert migratie, Swift-lijsten en tests |
| `supabase/tests/database/block_report.test.sql` | Blokkeren en melden van begin tot eind (34 pgTAP-tests) |
| `supabase/tests/database/samen.test.sql`, `social_sign_in.test.sql`, `retention.test.sql`, `security.test.sql`, `performance.test.sql`, `change_username.test.sql`, `username_filter.test.sql` | Overige pgTAP-tests: studiegroepjes, Apple/Google-login, bewaartermijnen, beveiliging, indexen, naamwijziging, naamfilter. De aantallen in deze tabel zijn niet opnieuw geteld; draai `supabase test db` voor de actuele stand |
| `supabase/config.jsonc` | Lokale instellingen; spiegelt wat in het dashboard moet staan |

## Ontwerpkeuzes

**Inloggen met gebruikersnaam.** Supabase Auth werkt met e-mail of telefoon. Elk account krijgt daarom een intern
adres `<user-id>@users.focusblok.invalid` (`.invalid` is een gereserveerd domein: er kan nooit mail heen). De app
vraagt via `resolve_login` het adres bij een gebruikersnaam op en logt dan normaal in. Voor onbekende namen komt er
een nep-adres uit, dus dit verraadt niet of een naam bestaat. Wachtwoorden hasht Supabase Auth (bcrypt); wij doen
geen eigen crypto. Gekozen boven "e-mail = gebruikersnaam@…" omdat een naamswijziging dan het inlogadres zou breken,
en boven inloggen via een Edge Function omdat alle gebruikers dan het IP-limiet van Supabase Auth delen.

**Registreren alleen via een Edge Function.** Openbare signups staan uit. `register` controleert naam, wachtwoord
en 16+, en maakt het account aan met de service-role-sleutel (die alleen op de server bestaat). Een trigger maakt
profiel en instellingen aan; een uitgestelde constraint-trigger weigert elk account zonder profiel, dus ook als
signups per ongeluk aan zouden staan.

**RLS overal, schrijven via functies.** Alle tabellen in `public` hebben RLS en alleen de rechten die nodig zijn
(meestal alleen `SELECT` op eigen rijen). Schrijven gaat via RPC-functies die de regels afdwingen. Functies die RLS
moeten omzeilen (vriendencijfers lezen, opzoeken, melden) zijn `SECURITY DEFINER` in het niet-bereikbare schema
`private`, met vaste `search_path` en een eigen `auth.uid()`-controle; de app roept een dunne `SECURITY INVOKER`-
wrapper in `public` aan. Moderatie, uitnodigingen en rate limits staan in `private` en zijn voor de app onzichtbaar; de tabellen daar
hebben RLS plus een restrictieve `using (false)`-policy voor `anon` en `authenticated` (migratie
`20261205185319_private_deny_policies.sql`), dus ook bij een per ongeluk gegeven grant komt er niets uit.

**Rate limiting** in de database (`private.rate_limits`, vaste vensters) per gebruiker voor opzoeken, verzoeken,
melden, blokkeren, stats, leaderboard en uitnodigingen; per IP (SHA-256) voor registreren. Inlogpogingen beperkt
Supabase Auth zelf per IP.

**Account verwijderen** wist de gebruiker hard uit `auth.users`; `ON DELETE CASCADE` haalt profiel, instellingen,
cijfers, vriendschappen, verzoeken, blokkades, uitnodiging en meldingen óver dat account weg. Meldingen die het
account zelf deed blijven geanonimiseerd. Let op: het Free-plan van Supabase maakt
**geen** automatische back-ups (Pro: dagelijks, 7 dagen bewaard; PITR kost extra). Eigen back-ups en de hersteltest
regelt de productiethread (fase 1). Daarin blijven verwijderde gegevens staan tot de back-up verloopt; die
bewaartermijn hoort in de privacyverklaring.

**Bewaartermijnen** (pg_cron, elk uur, `private.run_retention`): dagcijfers 62 dagen, rate-limit-tellers 2 dagen,
verlopen uitnodigingen, afgehandelde meldingen 180 dagen, open vriendverzoeken 30 dagen, sessies (IP-adres, user
agent) 180 dagen na de laatste verversing, Auth-auditlog 30 dagen, pg_cron-logboek 30 dagen, accounts 24 maanden
niet gebruikt (behalve de demo-accounts). "Gebruikt" is de laatste van: inlog, sessieverversing
(`account_settings.last_active_at`, elk uur bijgewerkt uit `auth.sessions`) of upload van cijfers; de laatste inlog
alleen telt niet, want die verandert niet bij het verversen van een token.

**Moderatie.** Meldingen komen in `private.reports`. Als er in Vault een secret `moderation_webhook_url` staat
(bijvoorbeeld een Discord-webhook of ntfy-onderwerp), stuurt een trigger een korte melding zonder de toelichting.
Afhandelen in de SQL-editor: `select * from private.open_reports();`, `select private.resolve_report(id, 'tekst');`,
`select private.force_rename(user_id);`, `select private.ban_user(user_id);`.

## Instellingen in het dashboard (eenmalig, door Alessio)

De MCP-koppeling kan Auth-instellingen niet zetten. In het Supabase-dashboard van project `focusblok`:

1. **Authentication → Sign In / Providers → Email**: *Allow new users to sign up* **uit**; *Confirm email* uit
   (adressen zijn intern); *Secure password change* en *Require current password* **aan**;
   *Minimum password length* **12**.
2. **Authentication → Sessions**: *Access token (JWT) expiry* **900** seconden; refresh token rotation aan (standaard).
3. **Authentication → Attack Protection**: zet CAPTCHA niet aan (app heeft er geen UI voor); limieten standaard laten.
4. **API → Data API**: alleen `public` en `graphql_public` exposed (standaard). Overweeg GraphQL uit te zetten
   (wordt niet gebruikt).
5. **Project Settings → API Keys**: gebruik de publishable key in de app. Deel de secret key met niemand.
6. Optioneel: **Vault** → secret `moderation_webhook_url` met je webhook-URL.

## AVG en App Store

- **Verwerker:** Supabase (Supabase Pte. Ltd., Singapore, en Supabase Inc., VS) met datacenter in Frankfurt
  (AWS eu-central-1). Gegevens staan in de EU, maar toegang vanuit Singapore en de VS (support, subverwerkers) is
  doorgifte buiten de EER. Die loopt via de standaardcontractbepalingen (SCC's) in de DPA van Supabase, niet via het
  EU-VS Data Privacy Framework. **Actie:** de DPA van Supabase ondertekenen (dashboard →
  Organization → Legal Documents, of via supabase.com/legal/dpa) en bewaren. Neem Supabase op in het
  verwerkingsregister.
- **Privacyverklaring bijwerken** (`docs/privacy.md`): Supabase als verwerker, EU-opslag (Frankfurt), wat we opslaan
  (gebruikersnaam, bcrypt-hash van het wachtwoord via Supabase Auth, opt-in focusminuten/XP/streak, vrienden,
  blokkades, meldingen, tijdzone, laatste login), bewaartermijnen (zie boven), hoe lang back-ups bewaard blijven (volgt uit fase 1), rechten
  (export via de app, verwijderen via de app), geen tracking, analytics of advertenties. Hetzner en Scaleway vervallen.
- **Supabase logt** API-verzoeken met IP-adres (Free: korte bewaartijd). Noem dat in de verklaring
  (gerechtvaardigd belang: beveiliging).
- **App Store-privacylabels** zodra accounts live gaan: *Identifiers → User ID* en *Usage Data → Product Interaction*
  (opt-in cijfers), beide *gekoppeld aan de gebruiker*, *niet voor tracking*. Geen contactgegevens meer zolang er
  geen e-mail is. Account verwijderen kan in de app (richtlijn 5.1.1(v)). Moderatie: melden + blokkeren (1.2).
- **Leeftijd:** 16+-bevestiging bij registreren (AVG art. 8/UAVG); zonder account werkt de app volledig lokaal.
- **Free-plan:** een project pauzeert na 7 dagen zonder verkeer en heeft geen PITR. Voor de echte lancering is Pro
  ($25/maand) verstandig; dat is een aparte beslissing.

## Lokaal ontwikkelen en testen

```sh
supabase start                      # Docker nodig
supabase db reset                   # migraties opnieuw
supabase functions serve            # Edge Functions lokaal
supabase test db                    # pgTAP (of: psql "$DB_URL" -f supabase/tests/database/rls.test.sql)
python3 supabase/tests/e2e_api.py   # end-to-end
psql "$DB_URL" -v demo_password='…' -f supabase/scripts/seed_demo.sql
```

## Open punten

1. **E-mail en wachtwoord vergeten.** v2 heeft geen e-mail. Toevoegen kan met een eigen SMTP-dienst in de EU
   (bijv. Scaleway TEM of Brevo) en een Edge Function die een herstellink stuurt. Kies of dat vóór de lancering moet.
2. **Sign in with Apple en Google** zijn gebouwd via de Edge Function `social-login` (geen Auth-provider; zie [social-login.md](social-login.md)).
3. **Uitnodigingslink** (`https://…/i/CODE`) vraagt een eigen domein met Universal Links; nu alleen een code.

## Wat er van PR 8 (Hetzner) weg kan (stand 12 december 2026: de map `backend/` staat niet in `main`)

Alles in `backend/` (FastAPI-code, Alembic, Docker, Caddy, `deploy/`, `HETZNER.md`) en de kopie
`/mnt/project-files/backend/HETZNER-stappenplan.md`. Herbruikt en hierheen verhuisd: datamodel, woordfilter,
wachtwoordregels, limieten, leaderboard- en privacyregels, demo-accounts en bewaartermijnen. Het threat model van
PR 8 blijft als achtergrond nuttig; de Supabase-specifieke maatregelen staan hierboven. Voorstel: PR 8 sluiten
zonder mergen zodra deze PR is goedgekeurd. (Gedaan: PR 8 is gesloten zonder te mergen.)

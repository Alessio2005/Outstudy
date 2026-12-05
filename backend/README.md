# FocusBlok backend

Accounts, vrienden en een vriendenleaderboard voor de FocusBlok iOS-app. De app werkt volledig zonder account;
de backend is alleen voor wie vrienden wil toevoegen en cijfers wil vergelijken.

- **Contract:** [docs/api.md](docs/api.md) (leesbaar) en [docs/openapi.json](docs/openapi.json) (machine)
- **Threat model:** [docs/threat-model.md](docs/threat-model.md)
- **Privacy en bewaartermijnen:** [docs/privacy-backend.md](docs/privacy-backend.md)

Status: werkt lokaal en in CI. **Nog niet gehost**: daar is eerst een keuze en een account nodig (zie Hosting).

## Stack en waarom

**Python 3.13 + FastAPI + PostgreSQL 17**, één kleine container achter **Caddy** (TLS), op een EU-VPS.

| | Eigen kleine service (gekozen) | Supabase (beheerd, EU-regio) | Scaleway Serverless + Managed Postgres |
|---|---|---|---|
| Kosten | ca. € 4-6 p/m (VPS) | gratis tier; pauzeert na 7 dagen zonder verkeer, Pro $25 p/m | ca. € 10-20 p/m |
| EU / AVG | Hetzner (DE/FI) of Scaleway (FR), EU-bedrijf, DPA standaard | data in Frankfurt, maar Amerikaans bedrijf (doorgifte, SCC's/DPF) | Frans bedrijf, DPA standaard |
| Auth | zelf gebouwd met bewezen bibliotheken (argon2-cffi, PyJWT) | beheerde auth: minder eigen code, minder risico | zelf gebouwd |
| Logica | alles in één codebase, goed te testen | vrienden/leaderboard in Row Level Security-policies + SQL; IDOR-fouten zitten dan in policies | als links |
| Lock-in | geen (Docker + Postgres) | gemiddeld | laag |

Afweging: beheerde auth (Supabase) haalt het wachtwoordrisico weg, maar de app-logica (blokkades, alleen
vrienden met opt-in, niets verraden) moet dan in RLS-policies, wat lastiger te testen en makkelijker fout te doen is,
en het is een Amerikaanse verwerker. Een eigen kleine service met **alleen gestandaardiseerde crypto uit bekende
bibliotheken** houdt alles in de EU en volledig getest. Geen eigen crypto: Argon2id via argon2-cffi, tokens via
`secrets`, Apple-tokens via PyJWT.

## Lokaal draaien

Met Docker:

```bash
cd backend
cp .env.example .env
docker compose up --build        # migraties draaien automatisch
open http://localhost:8000/docs  # interactieve API (alleen buiten productie)
```

Mails (verificatie, reset) komen lokaal als tekstbestand in de container (`/tmp/dev-mail`).

Zonder Docker (Postgres lokaal):

```bash
uv sync
export FOCUSBLOK_DATABASE_URL=postgresql+psycopg://focusblok:devpassword@localhost:5432/focusblok
uv run alembic upgrade head
uv run uvicorn focusblok_api.main:app --reload
```

## Tests en CI

```bash
createdb focusblok_test   # eenmalig, eigenaar focusblok
uv run pytest             # unit + integratie tegen echte Postgres
uv run ruff check . && uv run ruff format --check .
uv run python -m focusblok_api.export_openapi --check
```

CI (`.github/workflows/backend.yml`): lockfile-check, lint, migraties + `alembic check`, tests, OpenAPI actueel,
`pip-audit`, Docker-build. Pushes vanaf Claude-sessies starten CI niet vanzelf:
`gh workflow run backend.yml --ref <branch>` (werkt pas zodra de workflow op `main` staat).

Afhankelijkheden zijn exact vastgepind (`uv.lock`, `requirements.txt` met hashes, Docker-images en Actions op digest/SHA).
Bijwerken: `uv lock --upgrade && uv export --no-dev --format requirements-txt --no-emit-project -o requirements.txt`.

## Database-migraties

```bash
uv run alembic revision --autogenerate -m "wat er verandert"   # nieuwe migratie
uv run alembic upgrade head                                     # toepassen (in Docker: service "migrate")
```

## Runbook

| Situatie | Wat te doen |
|---|---|
| Deploy | `git pull && docker compose -f docker-compose.yml -f deploy/docker-compose.prod.yml up -d --build`. `migrate` draait eerst. |
| Health | `curl https://<host>/healthz` → `{"status":"ok"}` |
| Logs | `docker compose logs api` (bevat geen IP's, tokens, e-mail of bodies; alleen methode, route, status, duur, request-ID) |
| Melding binnen (Apple 1.2: binnen 24 uur bekijken) | Mail komt binnen op `FOCUSBLOK_MODERATION_EMAIL`. Dan `docker compose exec api python -m focusblok_api.admin reports`, en `resolve`, `rename` of `ban` |
| Demo-account voor App Review | `docker compose exec api python -m focusblok_api.admin seed-demo` maakt `review_demo` + vrienden `demo_lisa`, `demo_noah` met cijfers en print het wachtwoord. Zet dat in App Store Connect > App Review Information. Demo-accounts worden nooit automatisch opgeruimd. |
| Account gehackt / gebruiker vraagt uitloggen overal | gebruiker: Wachtwoord vergeten; beheerder: `admin ban` + `unban` trekt alle sessies in |
| Lek vermoed van database | 1) `FOCUSBLOK_AUDIT_KEY` roteren, 2) alle sessies wissen: `delete from sessions;`, 3) bij lek pepper: nieuwe pepper + iedereen wachtwoord laten resetten, 4) AVG: binnen 72 uur melden bij Autoriteit Persoonsgegevens, betrokkenen informeren bij hoog risico |
| Back-up | dagelijks `pg_dump` versleuteld naar EU-opslag (bijv. Hetzner Storage Box), 14 dagen bewaren. Na accountverwijdering verdwijnt de data uiterlijk na die 14 dagen ook uit back-ups (vermelden in privacyverklaring) |
| Herstellen | `pg_restore` naar nieuwe database, `alembic upgrade head`, daarna `python -m focusblok_api.admin purge` zodat verlopen data meteen weer weg is |
| Bewaartermijnen | service `jobs` draait elk uur `focusblok_api.jobs`; handmatig: `admin purge` |
| Sleutels genereren | `python -c "import secrets; print(secrets.token_urlsafe(48))"` voor `FOCUSBLOK_AUDIT_KEY` en (optioneel) `FOCUSBLOK_PASSWORD_PEPPER` |

## Hosting: Hetzner (gekozen)

Alessio koos Hetzner (Duitsland/Finland). Stappenplan voor de console, DNS, mail, monitoring en de
serverinrichting: **[deploy/HETZNER.md](deploy/HETZNER.md)**. Nog niet live.

| Bestand | Wat |
|---|---|
| `deploy/cloud-init.yaml` | serverbasis: gebruiker `deploy`, SSH alleen met sleutel, ufw, fail2ban, auto-updates, Docker |
| `deploy/docker-compose.prod.yml` | productie-overlay: Caddy (TLS), restart-policies, healthcheck, loglimieten, API niet direct bereikbaar |
| `deploy/Caddyfile` | HTTPS met Let's Encrypt, HSTS, geen access logs, body-limiet |
| `deploy/env.production.example` | alle instellingen; kopie als `.env` (chmod 600) op de server |
| `deploy/deploy.sh` | nieuwe versie uitrollen (`deploy.sh main`) |
| `deploy/backup.sh`, `restore.sh` | dagelijkse versleutelde back-up met restic naar Hetzner Storage Box, 14 dagen; herstel |
| `deploy/focusblok-*.timer` | systemd: back-up 03:30, health-ping elke 5 minuten naar healthchecks.io |

Let op: `POSTGRES_PASSWORD` geldt alleen bij de eerste start van de database. Later wijzigen kan alleen met
`ALTER USER` in Postgres én in `.env`.

## Projectindeling

```
focusblok_api/
  main.py          app, security headers, foutformaat, logging zonder PII
  auth.py          sessies, token-rotatie, huidige gebruiker
  security/        Argon2id-wachtwoorden, tokens
  routers/         auth, me (profiel/stats/export/verwijderen), social (vrienden/blokkeren/melden/leaderboard), web (maillinks)
  ratelimit.py     rate limits in Postgres
  usernames.py     regels + woordfilter (data/blocked_words.txt)
  jobs.py          bewaartermijnen
  admin.py         moderatie-CLI
migrations/        Alembic
tests/             pytest (integratie tegen Postgres)
```

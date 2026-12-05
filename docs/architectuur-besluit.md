# Architectuurbesluit 1: backend op Supabase

- **Status:** besloten door Alessio op 5 december 2026
- **Vervangt:** eigen FastAPI-backend op Hetzner (PR 8, branch `claude/project-thread-coyrtz`)
- **Uitwerking:** PR 10 (`supabase/`, `docs/supabase-backend.md`, `docs/supabase-contract.md`)

## Besluit

De online functies van FocusBlok (account, vrienden, ranglijst, melden en blokkeren) draaien op **Supabase**:
Postgres met Row Level Security, Supabase Auth en drie Edge Functions, in project `focusblok` in regio
**eu-central-1 (Frankfurt)**. We draaien geen eigen server. De app werkt zonder account volledig lokaal;
de online functies blijven optioneel.

## Waarom

| | Supabase (gekozen) | Eigen FastAPI op Hetzner |
|---|---|---|
| Beheer | Geen server, OS-updates, TLS of Docker | Zelf patchen, monitoren, certificaten, back-ups |
| Beveiliging | RLS in de database, Auth door Supabase (bcrypt, tokenrotatie) | Alles zelf bouwen en testen (Argon2id, tokens, rate limits) |
| Kosten | Free-plan nu; Pro $25/maand voor lancering | Circa €5 tot €10/maand + domein + mail |
| HTTPS | Standaard op `https://<ref>.supabase.co` | Caddy + eigen domein nodig |
| Back-ups | Free: geen; Pro: dagelijks 7 dagen | Restic naar Storage Box (zelf regelen) |
| Afhankelijkheid | Supabase Inc. (VS) als verwerker | Hetzner (DE) als hostingpartij |
| Werk voor een studentenproject | Klein | Groot, met doorlopend onderhoud |

Doorslaggevend: een team van studenten kan geen eigen server 24/7 veilig houden. Supabase neemt het
beheer, TLS en de authenticatie over, en RLS dwingt toegangsregels af in de database zelf.

## Gevolgen voor de AVG

- **Rol:** Alessio (of het projectteam) is verwerkingsverantwoordelijke; Supabase Inc. is verwerker.
- **Opslag in de EU:** database, Auth en back-ups staan in Frankfurt (AWS eu-central-1). Dat is gecontroleerd
  op 5 december 2026 via de Supabase-koppeling: regio `eu-central-1`, status `ACTIVE_HEALTHY`.
- **Doorgifte buiten de EU:** Supabase is een Amerikaans bedrijf en gebruikt subverwerkers (onder meer AWS en
  diensten voor support en monitoring) die ook buiten de EU kunnen zitten. Daarvoor dekt de DPA van Supabase de
  **standaardcontractbepalingen (SCC's, besluit 2021/914, module 2 en 3)**. Supabase publiceert ook een Transfer
  Impact Assessment. Volgens de DPA geldt het accepteren van de voorwaarden als ondertekening van de SCC's.
- **Amerikaanse wetgeving (CLOUD Act/FISA 702):** een Amerikaans bedrijf kan in theorie verplicht worden gegevens
  te verstrekken, ook uit de EU. We beperken het risico door **dataminimalisatie**: geen e-mail, geen echte naam,
  geen Schermtijd-gegevens; alleen gebruikersnaam, wachtwoord-hash, opt-in focuscijfers, vriendschappen,
  blokkades en meldingen. Dat staat in de privacyverklaring.
- **Verplicht te regelen:** DPA bewaren, Supabase in het verwerkingsregister, subverwerkerslijst volgen
  (Supabase meldt wijzigingen 30 dagen vooraf), privacyverklaring noemt Supabase en de doorgifte.

Zie [productie-fase1.md](productie-fase1.md) voor de stappen.

## Wat er met de FastAPI-backend gebeurt

- **PR 8 sluiten zonder mergen** zodra PR 10 in `main` staat. De branch blijft bestaan als referentie
  (datamodel, threat model, tests); niets uit `backend/` komt in `main`.
- **Projectbestanden** `backend/HETZNER-stappenplan.md`, `backend/api-contract-v1.md` en `backend/openapi.json`
  verplaatsen naar een map `archief/` (pas na akkoord van Alessio). Het nieuwe contract is
  `docs/supabase-contract.md`.
- **De app** spreekt in PR 7 nog het FastAPI-contract (`HTTPSocialAPI`). Dat moet om naar Supabase
  (supabase-swift of directe REST/RPC-aanroepen met de publishable key). Tot die tijd staat Vrienden in Release
  uit, dus de App Store-versie heeft geen halve functie.

## Wanneer we dit besluit herzien

- Als het Free-plan niet volstaat: overstap naar Pro (aparte beslissing, kosten $25/maand).
- Als een school of opdrachtgever eist dat er geen Amerikaanse verwerker is: dan alsnog een Europese host
  (bijvoorbeeld de Hetzner-route uit PR 8).

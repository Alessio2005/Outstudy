# Architectuurbesluit 1: backend op Supabase

*Stand 12 december 2026: het besluit is uitgevoerd. Onderaan staat wat daarvan nu in de code staat en wat niet opnieuw is gecontroleerd.*

- **Status:** besloten door Alessio op 5 december 2026
- **Vervangt:** eigen FastAPI-backend op Hetzner (PR 8, branch `claude/project-thread-coyrtz`)
- **Uitwerking:** PR 10 (`supabase/`, `docs/supabase-backend.md`, `docs/supabase-contract.md`)

## Besluit

De online functies van Outstudy (account, vrienden, ranglijst, melden en blokkeren) draaien op **Supabase**:
Postgres met Row Level Security, Supabase Auth en vier Edge Functions (`register`, `social-login`, `change-password`, `delete-account`), in project `focusblok` in regio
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

- **PR 8 (FastAPI) is gesloten zonder te mergen** en PR 10 (Supabase) is gemerged. Er is geen `backend/`-map in `main`; de branch van PR 8
  is alleen nog referentie (datamodel, threat model, tests).
- **De app** praat nu met Supabase: `Sources/FocusApp/Social/SupabaseSocialAPI.swift` (rechtstreeks HTTPS met `URLSession`, **geen**
  `supabase-swift`-SDK en geen andere dependency in `project.yml`), met de publishable key en URL uit `project.yml`. `HTTPSocialAPI`
  bestaat niet meer.
- **Vrienden staat in Release aan.** `SocialConfig.mode` is `.live` zodra URL en publishable key zijn ingevuld, en `project.yml` vult die in
  voor alle builds. De eerdere zin "tot die tijd staat Vrienden in Release uit" geldt dus niet meer. Gevolg voor de privacylabels en het
  privacy manifest: zie [app-store-privacy.md](app-store-privacy.md).
- Sinds het besluit zijn toegevoegd: studiegroepjes (Samen, migratie `20261207180000`) en inloggen met Apple of Google (Edge Function
  `social-login`, migratie `20261211130000`, zie [social-login.md](social-login.md)).
- Het kernprincipe is niet veranderd: de app werkt zonder account volledig lokaal en zonder netwerk; online functies zijn optioneel.

## Wat niet opnieuw is gecontroleerd (12 december 2026)

De regio (Frankfurt, `eu-central-1`), de status van het project, het plan (Free of Pro), back-ups, de ondertekende DPA, de
subverwerkerslijst en tweestapsverificatie op het Supabase-dashboard zijn op 5 december vastgesteld of staan niet in de repository. Deze
documentatie heeft ze niet opnieuw bij Supabase nagekeken. 👤 Zie [release-checklist.md](release-checklist.md) §D.

## Wanneer we dit besluit herzien

- Als het Free-plan niet volstaat: overstap naar Pro (aparte beslissing, kosten $25/maand).
- Als een school of opdrachtgever eist dat er geen Amerikaanse verwerker is: dan alsnog een Europese host
  (bijvoorbeeld de Hetzner-route uit PR 8).

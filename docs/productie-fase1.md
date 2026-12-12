> **Historisch document (stand 5 december 2026).** Dit plan en de PR-nummers zijn uitgevoerd of vervallen (Supabase is gekozen en gemerged, PR 8 is gesloten).
> Wat nu geldt: [architectuur-besluit.md](architectuur-besluit.md), [release-checklist.md](release-checklist.md). Verwijzingen naar `FOCUSBLOK_API_BASE_URL`
> betekenen nu `FOCUSBLOK_SUPABASE_URL` en `FOCUSBLOK_SUPABASE_KEY`.

# Productie fase 1: architectuur en backend

Stand van zaken op 5 december 2026. Legenda: **gedaan** (afgerond en gecontroleerd), **klopt** (al in orde,
alleen gecontroleerd), **open** (nog te doen, met wie).

| # | Punt | Status |
|---|---|---|
| 1 | Definitief kiezen tussen Supabase en FastAPI | **Gedaan.** Supabase; vastgelegd in [architectuur-besluit.md](architectuur-besluit.md) |
| 2 | Sociale featurebranch en backend samenbrengen in main | **Deels.** App-PR's 4, 5, 6, 9 en 7 samengevoegd (zie Mergeplan). PR 10 (Supabase) volgt als de backend af is; de app moet nog naar het Supabase-contract |
| 3 | Productiebackend online met HTTPS | **Klopt voor de backend, open voor de app.** Zie HTTPS |
| 4 | Credentials en geheime sleutels veilig beheren | **Gedaan** (inventaris + regels), twee acties voor Alessio. Zie Sleutels |
| 5 | EU-regio en verwerkersovereenkomst | **Regio klopt** (Frankfurt). DPA: actie Alessio |
| 6 | Dagelijkse back-ups en hersteltests | **Gebouwd**, wacht op instellen door Alessio. Zie [backups-en-herstel.md](backups-en-herstel.md) |

## Mergeplan

Volgorde (elke stap bouwt op de vorige):

1. **PR 4** iPhone-build, installatielink, buildnummer, iPad-fix
2. **PR 5** security- en privacyaudit
3. **PR 6** App Store-compliance (bouwt op PR 5)
4. **PR 9** design in Apple-stijl. Conflict in `MoreView.swift` (Over-scherm): opgelost door de lijststijl van
   PR 9 te houden met de privacy- en supportlinks van PR 6
5. **PR 7** vrienden en ranglijst. Conflict in dezelfde tekst: de zin "Een vriendenaccount is optioneel" uit PR 7
   overgenomen
6. **PR 10** Supabase-backend, **later**: na deploy en tests op het Frankfurt-project, en samen met (of vóór) de
   omzetting van de app naar het Supabase-contract. Proef-merge bovenop stap 5 gaf één conflict in
   `.gitignore` (beide blokken houden)

Niet mergen: **PR 8** (FastAPI, vervalt: sluiten zodra PR 10 erin zit) en **PR 3** (gratis versie zonder betaald
account; botst met PR 5 en is overbodig sinds het betaalde account: voorstel sluiten).

Stap 1 t/m 5 gaan samen via één integratie-PR, zodat GitHub PR 4, 5, 6, 9 en 7 automatisch als gemerged markeert.
CI (`ios-build.yml`: build, privacymanifest-controle, unit tests) moet op die commit groen zijn.

Vrienden is veilig in `main`: zolang `FOCUSBLOK_API_BASE_URL` leeg is, verbergt Release (TestFlight/App Store)
de functie; Debug toont een demo met nepvrienden.

## HTTPS en app-configuratie

- **Backend:** `https://efrcliycffavngstleqh.supabase.co` (geldig certificaat van Supabase, alleen HTTPS). Een
  eigen domein (custom domain) kost $10/maand bij Pro en is niet nodig; pas zinvol voor uitnodigingslinks met
  Universal Links.
- **ATS:** de app heeft geen `NSAppTransportSecurity`-uitzonderingen, dus iOS staat alleen HTTPS met TLS 1.2+ toe.
  `SocialConfig` weigert bovendien elke URL die niet met `https` begint. Klopt.
- **Export compliance:** `ITSAppUsesNonExemptEncryption = false` blijft juist: alleen standaard-HTTPS van iOS.
- **Open (app):** voor Supabase heeft de app naast de URL ook de **publishable key** nodig. Voorstel bij de
  omzetting: build settings `FOCUSBLOK_SUPABASE_URL` en `FOCUSBLOK_SUPABASE_PUBLISHABLE_KEY` in `project.yml`
  (alleen Release ingevuld), in plaats van `FOCUSBLOK_API_BASE_URL`. De publishable key is openbaar bedoeld; RLS
  beschermt de data.

## Sleutels en secrets

| Sleutel | Waar | Wie mag hem zien | Rotatie |
|---|---|---|---|
| Supabase **publishable key** (`sb_publishable_…`) | In de app (`project.yml`) | Openbaar | Bij misbruik |
| Supabase **secret / service-role key** | Alleen automatisch in Edge Functions (`SUPABASE_SERVICE_ROLE_KEY`) | Niemand; nooit in app, repo of chat | Direct bij lek: dashboard → API Keys → nieuwe secret key, oude intrekken |
| **Databasewachtwoord** | Wachtwoordmanager Alessio; GitHub-secret `SUPABASE_DB_URL` (back-up) | Alessio | Jaarlijks en bij lek: dashboard → Database → Reset password, daarna secret bijwerken |
| Vault `moderation_webhook_url` | Supabase Vault | Alessio | Bij lek: nieuwe webhook |
| age-privésleutel back-ups | Wachtwoordmanager + USB-stick Alessio | Alessio | Bij lek: nieuw paar, publieke sleutel in repo vervangen |
| `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (Admin-sleutel) | GitHub-secrets | Alessio | Jaarlijks en bij lek: App Store Connect → Users and Access → Integrations → sleutel intrekken + nieuwe |
| `APPLE_TEAM_ID` | GitHub-secret | Niet geheim | n.v.t. |

Gecontroleerd:
- De hele git-geschiedenis (alle branches) bevat geen privésleutels, `sb_secret_`-sleutels of service-role-JWT's.
- `.gitignore` sluit `.env*`, `*.p8`, `*.p12`, `*.jks`, `*.mobileprovision`, `Secrets.xcconfig` en lokale
  Supabase-bestanden uit. De wachtwoorden in de diff zijn testdata in unit tests.
- Workflows: `permissions: contents: read`, actions op SHA gepind, `persist-credentials: false`.
- Supabase security advisor: geen meldingen (5 december 2026).
- Opmerking voor PR 10: `verifierClient()` in `supabase/functions/_shared/common.ts` valt terug op de
  service-role-key als `SUPABASE_ANON_KEY` ontbreekt. Liever geen fallback (fout gooien), zodat de secret key
  nooit voor een gebruikersactie wordt gebruikt.

**Actie Alessio: secret scanning aanzetten.** GitHub → repository → Settings → *Advanced Security* (of *Code
security*) → **Secret Protection / Secret scanning** aan en **Push protection** aan. Gratis voor openbare
repositories. Push protection blokkeert een push met een herkende sleutel (ook Supabase-sleutels).

Geen pre-commit-hook toegevoegd: de app wordt alleen door GitHub Actions gebouwd en push protection dekt dit
centraal, ook voor Claude-sessies.

## EU-regio en verwerkersovereenkomst

- **Regio:** project `focusblok`, regio `eu-central-1` (Frankfurt), Postgres 17. Gecontroleerd via de
  Supabase-koppeling. Kies bij een eventueel nieuw project (herstel, Pro) opnieuw Frankfurt.
- **DPA:** de Data Processing Addendum van Supabase (supabase.com/legal/dpa) is onderdeel van de voorwaarden en
  bevat de SCC's (module 2 en 3) plus het Britse en Zwitserse addendum. Volgens artikel 12.2 geldt het accepteren
  van de voorwaarden als ondertekening.

**Actie Alessio (10 minuten):**
1. Ga in het Supabase-dashboard naar **Organization settings → Legal documents** (staat die er niet: open
   supabase.com/legal/dpa). Download de DPA als pdf; teken hem als dat wordt aangeboden (via een
   PandaDoc-formulier), anders volstaat de pdf met datum als bewijs van acceptatie.
2. Download ook de **Transfer Impact Assessment** en de **subverwerkerslijst**
   (supabase.com/legal/customer-resources/subprocessor-list) en bewaar alle drie in een map *Privacy/Verwerkers*.
3. Abonneer je op wijzigingen van de subverwerkerslijst (formulier op die pagina). Bezwaar maken kan binnen 5
   dagen na een aankondiging.
4. Neem Supabase op in het verwerkingsregister (fase 3): verwerker Supabase Inc., opslag Frankfurt, doorgifte
   VS op basis van SCC's, categorieën gegevens zoals in [architectuur-besluit.md](architectuur-besluit.md).

## Wat Alessio zelf moet doen

1. DPA, TIA en subverwerkerslijst downloaden en bewaren (zie boven).
2. Secret scanning en push protection aanzetten.
3. Back-ups: age-sleutelpaar maken, publieke sleutel aanleveren, secret `SUPABASE_DB_URL` zetten, workflow één
   keer handmatig starten ([backups-en-herstel.md](backups-en-herstel.md)).
4. Beslissen over **Pro ($25/maand)** vóór de publieke lancering.
5. Akkoord geven om PR 8 en PR 3 te sluiten en de Hetzner-bestanden in de projectmap te archiveren.

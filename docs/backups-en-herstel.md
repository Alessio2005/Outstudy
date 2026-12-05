# Back-ups en hersteltest (Supabase)

## Wat Supabase zelf doet

Gecontroleerd op 5 december 2026 op supabase.com/pricing en de docs (Database Backups):

| Plan | Automatische back-ups | Pauzeren | Kosten |
|---|---|---|---|
| **Free** (nu) | **Geen.** Supabase raadt aan zelf regelmatig te exporteren | Na 7 dagen zonder verkeer | $0 |
| **Pro** | Dagelijks, 7 dagen bewaard; herstellen via het dashboard | Nooit | vanaf $25/maand (incl. $10 compute-tegoed) |
| PITR (add-on bij Pro) | Herstel tot op de seconde, 7 dagen | | ~$100/maand extra |

Advies: tijdens testen en TestFlight het Free-plan met onze eigen back-up hieronder. **Vóór de publieke
lancering naar Pro** (geen pauze, dagelijkse back-ups, 7 dagen logs). PITR is voor deze app niet nodig.
Pro afsluiten is een betaalde beslissing van Alessio; Claude schaft niets aan.

## Onze eigen back-up (werkt ook op Free)

Workflow `.github/workflows/supabase-backup.yml`, elke nacht 02:40 UTC (en handmatig te starten):

1. `scripts/backup/supabase-backup.sh` dumpt de gebruikersdata (tabellen in `scripts/backup/tabellen.txt`)
   met `pg_dump` 17 via de Session pooler, en telt de rijen per tabel.
2. **Hersteltest bij elke run:** de dump gaat in een lege lokale Supabase-stack op de runner (met de migraties
   uit deze repository) via `scripts/backup/hersteltest.sh`. De aantallen per tabel moeten gelijk zijn en elk
   account moet een profiel hebben, anders faalt de run (en krijgt Alessio een mail van GitHub).
3. De dump wordt met **age** versleuteld met de publieke sleutel in `scripts/backup/age-ontvangers.txt` en 14
   dagen bewaard als artifact van de run. De repository is openbaar: iedereen met een GitHub-account kan
   artifacts downloaden, maar zonder de privésleutel zijn ze onleesbaar. De privésleutel staat niet op GitHub.

Het **schema** (tabellen, RLS, functies, cron-jobs, woordfilter) zit niet in de back-up: dat staat in
`supabase/migrations/` in git. Niet in de back-up: rate-limit-tellers, sessies (iedereen logt opnieuw in) en
het Vault-secret `moderation_webhook_url` (opnieuw instellen).

Bijvangst: de nachtelijke verbinding houdt het Free-project actief, zodat het niet na 7 dagen pauzeert.

Bewaartermijn en AVG: een back-up bevat gegevens van verwijderde accounts nog tot hij verloopt (maximaal 14
dagen). Dat moet in de privacyverklaring staan.

## Eenmalig instellen (Alessio)

1. Installeer age op je computer (Windows: `winget install FiloSottile.age`).
2. Maak een sleutelpaar: `age-keygen -o focusblok-backup.key`. Bewaar dat bestand in je wachtwoordmanager én
   op een USB-stick. **Kwijt = back-ups onbruikbaar.** Nooit committen of in GitHub zetten.
3. Zet de regel `age1…` (de publieke sleutel uit de uitvoer) in `scripts/backup/age-ontvangers.txt` (of stuur
   hem in de projectthread; die mag openbaar).
4. Supabase-dashboard → project focusblok → **Connect** → *Session pooler*: kopieer de URI
   (`postgresql://postgres.<ref>:[WACHTWOORD]@aws-…-eu-central-1.pooler.supabase.com:5432/postgres`) en vul het
   databasewachtwoord in. (De directe host `db.<ref>.supabase.co` werkt niet vanaf GitHub: alleen IPv6.)
5. GitHub → repository → Settings → Secrets and variables → Actions → **New repository secret**
   `SUPABASE_DB_URL` met die URI.
6. Actions → *Supabase-back-up* → **Run workflow** en controleer dat de run groen is.

Zonder secret slaat de workflow alles over (groen, met een melding in de samenvatting).

## Herstellen bij een echt probleem

1. Download het artifact van de laatste groene run en controleer de hash: `sha256sum -c *.sha256`.
2. Test eerst lokaal: `supabase start` in de repo, dan
   `AGE_IDENTITY=focusblok-backup.key scripts/backup/hersteltest.sh focusblok-….tar.age`.
3. Herstel in productie alleen na overleg: maak een **nieuw** Supabase-project in Frankfurt, zet de migraties
   erop (`supabase link` + `supabase db push`) en zet de Edge Functions en secrets opnieuw, en laad dan
   `data.sql` met `psql` en `set session_replication_role = replica` (zoals in `hersteltest.sh`, maar met de
   URL van het nieuwe project; het script weigert cloud-URL's bewust). Daarna de app-URL en publishable key
   omzetten. Nooit terugzetten over een draaiend productieproject.

## Hersteltest-routine

- Automatisch: elke nacht (stap 2 hierboven).
- **Elk kwartaal handmatig** (Alessio): stap 1 en 2 van *Herstellen* met je eigen privésleutel. Zo weet je dat
  de sleutel nog werkt. Noteer datum en resultaat hieronder.

| Datum | Back-up | Resultaat | Door |
|---|---|---|---|
| | | | |

## Getest

De scripts zijn op 5 december 2026 getest tegen een lokale Postgres met dezelfde tabelnamen: back-up,
versleuteling, ontsleuteling, terugzetten (triggers uit) en vergelijken slagen; het script weigert een
`supabase.co`-doel. De volledige workflow (pg_dump via de pooler, lokale Supabase-stack op de runner) kan pas
draaien als hij in `main` staat en `SUPABASE_DB_URL` is ingesteld; de hersteltest heeft de migraties uit PR 10
nodig.

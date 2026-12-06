#!/usr/bin/env bash
# Maakt een versleutelde back-up van de gebruikersdata van het Supabase-project.
#
# Nodig:
#   SUPABASE_DB_URL   verbindings-URL (Session pooler, poort 5432) uit Supabase → Connect.
#                     Komt uit een GitHub-secret; nooit in de repository zetten.
#   docker            voor pg_dump 17 (zelfde hoofdversie als de database)
#   age               voor versleuteling
# Optioneel:
#   BACKUP_DIR        uitvoermap (standaard ./backup-out)
#   RECIPIENTS_FILE   publieke age-sleutel(s) (standaard scripts/backup/age-ontvangers.txt)
#   KEEP_PLAINTEXT=1  laat de onversleutelde map staan (alleen voor de hersteltest in dezelfde job)
#
# Uitvoer: focusblok-<UTC-tijd>.tar.age + .sha256. Alleen de houder van de privésleutel kan hem openen.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
: "${SUPABASE_DB_URL:?SUPABASE_DB_URL ontbreekt}"
BACKUP_DIR="${BACKUP_DIR:-backup-out}"
RECIPIENTS_FILE="${RECIPIENTS_FILE:-$here/age-ontvangers.txt}"
PG_IMAGE="${PG_IMAGE:-postgres:17}"

if ! grep -q '^age1' "$RECIPIENTS_FILE" 2>/dev/null; then
  echo "Geen publieke age-sleutel in $RECIPIENTS_FILE (regel die begint met age1). Zie docs/backups-en-herstel.md." >&2
  exit 1
fi

stamp="$(date -u +%Y%m%dT%H%M%SZ)"
name="focusblok-$stamp"
work="$BACKUP_DIR/$name"
mkdir -p "$work"

tables=()
while IFS= read -r t; do
  [[ -z "$t" || "$t" == \#* ]] && continue
  tables+=("--table=$t")
done < "$here/tabellen.txt"

echo "Dump van ${#tables[@]} tabellen…"
docker run --rm -e PGCONNECT_TIMEOUT=20 "$PG_IMAGE" \
  pg_dump "$SUPABASE_DB_URL" --data-only --no-owner --no-privileges "${tables[@]}" > "$work/data.sql"

# Aantallen per tabel, om na herstel te vergelijken.
query=""
while IFS= read -r t; do
  [[ -z "$t" || "$t" == \#* ]] && continue
  query+="select '$t', count(*) from $t union all "
done < "$here/tabellen.txt"
query="${query% union all };"
docker run --rm "$PG_IMAGE" psql "$SUPABASE_DB_URL" -X -A -t -F $'\t' -v ON_ERROR_STOP=1 -c "$query" > "$work/aantallen.tsv"
git -C "$here" rev-parse HEAD > "$work/migraties-commit.txt" 2>/dev/null || true
ls "$here/../../supabase/migrations" > "$work/migraties.txt" 2>/dev/null || true

echo "Aantallen:"; cat "$work/aantallen.tsv"

tar -C "$BACKUP_DIR" -cf - "$name" | age --encrypt --recipients-file "$RECIPIENTS_FILE" > "$BACKUP_DIR/$name.tar.age"
(cd "$BACKUP_DIR" && sha256sum "$name.tar.age" > "$name.tar.age.sha256")

if [[ "${KEEP_PLAINTEXT:-0}" != "1" ]]; then
  rm -rf "$work"
fi
echo "Klaar: $BACKUP_DIR/$name.tar.age"

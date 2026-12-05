#!/usr/bin/env bash
# Hersteltest: zet een back-up terug in een LEGE lokale Supabase-stack (supabase start, met de
# migraties uit deze repository) en vergelijkt de aantallen per tabel met de back-up.
#
# Gebruik:
#   scripts/backup/hersteltest.sh <map-met-data.sql>                (onversleuteld, zoals in CI)
#   AGE_IDENTITY=~/focusblok-backup.key scripts/backup/hersteltest.sh <bestand.tar.age>
#
# Nodig: draaiende lokale stack (`supabase start` in de repo-root), docker, age (alleen bij .tar.age).
# Doel-URL standaard de lokale stack; zet RESTORE_DB_URL alleen op een database die je mag overschrijven.
# NOOIT de productie-URL gebruiken.
set -euo pipefail

src="${1:?geef een back-upmap of .tar.age-bestand}"
RESTORE_DB_URL="${RESTORE_DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}"
PG_IMAGE="${PG_IMAGE:-postgres:17}"

case "$RESTORE_DB_URL" in
  *supabase.co*|*pooler.supabase.com*)
    echo "Weigering: RESTORE_DB_URL wijst naar een Supabase-cloudproject. Gebruik een lokale stack." >&2
    exit 1;;
esac

tmp=""
if [[ -f "$src" ]]; then
  : "${AGE_IDENTITY:?AGE_IDENTITY (pad naar je privésleutel) ontbreekt}"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  age --decrypt --identity "$AGE_IDENTITY" "$src" | tar -C "$tmp" -xf -
  src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n1)"
fi
[[ -f "$src/data.sql" && -f "$src/aantallen.tsv" ]] || { echo "data.sql of aantallen.tsv ontbreekt in $src" >&2; exit 1; }

psql_() { docker run --rm -i --network host "$PG_IMAGE" psql "$RESTORE_DB_URL" -X -v ON_ERROR_STOP=1 "$@"; }

echo "Terugzetten in $RESTORE_DB_URL…"
# replica: triggers en FK-controles uit tijdens het laden (zoals Supabase het aanraadt), daarna weer normaal.
{ echo "begin;"; echo "set session_replication_role = replica;"; cat "$src/data.sql"; echo "commit;"; } | psql_ -q >/dev/null

query=""
while IFS=$'\t' read -r t _; do
  [[ -z "$t" ]] && continue
  query+="select '$t', count(*) from $t union all "
done < "$src/aantallen.tsv"
query="${query% union all };"
psql_ -A -t -F $'\t' -c "$query" > /tmp/hersteld-aantallen.tsv

if diff -u "$src/aantallen.tsv" /tmp/hersteld-aantallen.tsv; then
  echo "Hersteltest geslaagd: alle aantallen kloppen."
else
  echo "Hersteltest MISLUKT: aantallen wijken af (zie diff hierboven)." >&2
  exit 1
fi

# Extra controle: elk account heeft een profiel (zelfde eis als de constraint-trigger).
missing="$(psql_ -A -t -c "select count(*) from auth.users u left join public.profiles p on p.id = u.id where p.id is null;")"
if [[ "$missing" != "0" ]]; then
  echo "Hersteltest MISLUKT: $missing account(s) zonder profiel." >&2
  exit 1
fi
echo "Integriteit in orde."

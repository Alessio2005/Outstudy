#!/usr/bin/env bash
# Herstel de database uit de back-up. Gebruik: deploy/restore.sh [snapshot-id|latest]
# LET OP: overschrijft de huidige database. Daarna worden bewaartermijnen opnieuw toegepast,
# zodat accounts die na de back-up verwijderd zijn en verlopen data meteen weer weg zijn waar mogelijk.
set -euo pipefail
set -a; source /etc/focusblok/backup.env; set +a
cd /opt/focusblok/backend
SNAP="${1:-latest}"
COMPOSE="docker compose -f docker-compose.yml -f deploy/docker-compose.prod.yml"
read -r -p "Database overschrijven met snapshot ${SNAP}? Typ 'herstel': " ok
[ "$ok" = "herstel" ] || { echo "Afgebroken"; exit 1; }
$COMPOSE stop api jobs
restic dump "$SNAP" focusblok.dump | $COMPOSE exec -T db pg_restore -U focusblok -d focusblok --clean --if-exists
$COMPOSE run --rm migrate
$COMPOSE up -d api jobs
$COMPOSE exec -T api python -m focusblok_api.admin purge
echo "Hersteld. Controleer: curl https://\$API_DOMAIN/healthz"

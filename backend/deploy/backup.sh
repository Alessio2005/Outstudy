#!/usr/bin/env bash
# Dagelijkse back-up: pg_dump -> restic (versleuteld) -> Hetzner Storage Box (EU). 14 dagen bewaard.
# Configuratie in /etc/focusblok/backup.env (chmod 600):
#   RESTIC_REPOSITORY=sftp:uXXXXXX@uXXXXXX.your-storagebox.de:focusblok
#   RESTIC_PASSWORD=<lang wachtwoord, ook in je wachtwoordmanager: zonder dit is de back-up onleesbaar>
#   HEALTHCHECK_BACKUP_URL=https://hc-ping.com/<uuid>   (optioneel)
set -euo pipefail
set -a; source /etc/focusblok/backup.env; set +a
cd /opt/focusblok/backend

ping() { [ -n "${HEALTHCHECK_BACKUP_URL:-}" ] && curl -fsS -m 10 --retry 3 "${HEALTHCHECK_BACKUP_URL}$1" >/dev/null || true; }
trap 'ping /fail' ERR
ping /start

docker compose -f docker-compose.yml -f deploy/docker-compose.prod.yml exec -T db \
  pg_dump -U focusblok --format=custom focusblok \
  | restic backup --stdin --stdin-filename focusblok.dump --tag db --quiet

restic forget --tag db --keep-daily 14 --prune --quiet
restic check --quiet
ping ""

#!/usr/bin/env bash
# Nieuwe versie uitrollen op de server. Gebruik (als deploy): /opt/focusblok/backend/deploy/deploy.sh [git-ref]
set -euo pipefail
REF="${1:-main}"
cd /opt/focusblok
git fetch --quiet origin "$REF"
git checkout --quiet --detach FETCH_HEAD
cd backend
[ -f .env ] || { echo ".env ontbreekt (zie deploy/env.production.example)"; exit 1; }
[ "$(stat -c %a .env)" = "600" ] || { echo ".env moet chmod 600 zijn"; exit 1; }
COMPOSE="docker compose -f docker-compose.yml -f deploy/docker-compose.prod.yml"
$COMPOSE build --pull
$COMPOSE up -d --remove-orphans      # migrate draait eerst, dan api, jobs en caddy
sleep 5
$COMPOSE ps
curl -fsS "https://$(grep ^API_DOMAIN= .env | cut -d= -f2)/healthz" && echo " <- live"

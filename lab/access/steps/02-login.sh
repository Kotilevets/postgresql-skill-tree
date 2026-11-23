#!/usr/bin/env bash
# Правила шага 01 в силе: mer_app входит с верным паролем, и журнал сервера
# называет способ проверки и строку pg_hba.conf, которая сработала.
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

hba_clean
trap hba_clean EXIT

hba_top <<'EOF'
host    all    mer_app        all    scram-sha-256
host    all    mer_blocked    all    reject
EOF
reload

MARK="$(log_mark)"
echo "-- mer_app, верный пароль:"
docker exec -e PGPASSWORD=app-pass mer-access \
    psql "host=127.0.0.1 dbname=meridian user=mer_app sslmode=disable" \
    -X -t -A -c "SELECT 'вошёл как ' || current_user"
wait_log "$MARK" 'identity="mer_app"'
echo "-- журнал сервера:"
log_show "$MARK" 'mer_app'

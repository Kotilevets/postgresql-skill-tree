#!/usr/bin/env bash
# Кого называет журнал: подключившегося или действующего?
# Роль подключения в каждой строке журнала даёт префикс стенда (%u в '%m %u@%d ').
set -euo pipefail
# Роль, оставшуюся от оборванного запуска, молча убирают начало шага
# и ловушка на выходе (вывода у них нет).
leftovers() {
    docker exec mer-audit psql -U postgres -d meridian -q \
        -c "DROP OWNED BY mer_support" -c "DROP ROLE IF EXISTS mer_support" >/dev/null 2>&1 || true
}
leftovers
trap leftovers EXIT

docker exec mer-audit psql -U postgres -d meridian \
    -c "CREATE ROLE mer_support" \
    -c "GRANT USAGE ON SCHEMA public TO mer_support" \
    -c "GRANT SELECT ON clients TO mer_support" >/dev/null

T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian -q \
    -c "SET ROLE mer_support" \
    -c "SELECT current_user, session_user" \
    -c "SELECT count(*) FROM clients" \
    -c "RESET ROLE"
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

docker exec mer-audit psql -U postgres -d meridian \
    -c "DROP OWNED BY mer_support" -c "DROP ROLE IF EXISTS mer_support" >/dev/null

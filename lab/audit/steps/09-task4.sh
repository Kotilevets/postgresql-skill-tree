#!/usr/bin/env bash
# Решения 9.5, задача 4: класс role в сеансе — что журнал пишет о роли и праве.
set -euo pipefail
# Роль, оставшуюся от оборванного запуска, молча убирают начало шага
# и ловушка на выходе (вывода у них нет).
leftovers() {
    docker exec mer-audit psql -U postgres -d meridian -q \
        -c "DROP OWNED BY mer_audited" -c "DROP ROLE IF EXISTS mer_audited" >/dev/null 2>&1 || true
}
leftovers
trap leftovers EXIT

T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "SET pgaudit.log = 'read, write, ddl, role'" \
    -c "CREATE ROLE mer_audited" \
    -c "GRANT SELECT ON clients TO mer_audited" >/dev/null
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

docker exec mer-audit psql -U postgres -d meridian \
    -c "DROP OWNED BY mer_audited" -c "DROP ROLE IF EXISTS mer_audited" >/dev/null

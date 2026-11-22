#!/usr/bin/env bash
# Решения 9.5, задача 5: пообъектный аудит на orders вместо clients.
set -euo pipefail
# Настройку и роль, оставшиеся от оборванного запуска, молча убирают начало
# шага и ловушка на выходе (вывода у них нет): опыт, оборванный посередине,
# не оставит pgaudit.role стенду, и записи OBJECT не попадут в другие шаги.
leftovers() {
    docker exec mer-audit psql -U postgres -q \
        -c "ALTER SYSTEM RESET pgaudit.role" -c "SELECT pg_reload_conf()" >/dev/null 2>&1 || true
    docker exec mer-audit psql -U postgres -d meridian -q \
        -c "DROP OWNED BY mer_audited" -c "DROP ROLE IF EXISTS mer_audited" >/dev/null 2>&1 || true
}
leftovers
trap leftovers EXIT

docker exec mer-audit psql -U postgres -d meridian \
    -c "CREATE ROLE mer_audited" \
    -c "GRANT SELECT ON orders TO mer_audited" >/dev/null
docker exec mer-audit psql -U postgres -c "ALTER SYSTEM SET pgaudit.role = 'mer_audited'" >/dev/null
docker exec mer-audit psql -U postgres -c "SELECT pg_reload_conf()" >/dev/null
sleep 1

T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "SET pgaudit.log = 'none'" \
    -c "SELECT count(*) FROM clients" \
    -c "SELECT count(*) FROM orders" >/dev/null
docker exec mer-audit psql -U postgres -d meridian \
    -c "SELECT count(*) FROM clients" >/dev/null
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

docker exec mer-audit psql -U postgres -c "ALTER SYSTEM RESET pgaudit.role" >/dev/null
docker exec mer-audit psql -U postgres -c "SELECT pg_reload_conf()" >/dev/null
docker exec mer-audit psql -U postgres -d meridian \
    -c "DROP OWNED BY mer_audited" -c "DROP ROLE IF EXISTS mer_audited" >/dev/null

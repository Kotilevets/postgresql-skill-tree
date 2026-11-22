#!/usr/bin/env bash
# Журнал подключений: каждое приложение входит своей ролью, и запись о входе
# оно не отменит. log_connections стенду задаёт up.sh. Входы идут через сокет
# (без -h), как у любого docker exec psql.
set -euo pipefail
# Отказ psql печатается в stderr: в общий поток, в том порядке, в каком его
# видит читатель в терминале.
exec 2>&1
# Роли, оставшиеся от оборванного запуска, молча убирают начало шага
# и ловушка на выходе (вывода у них нет).
leftovers() {
    for r in mer_app_delivery mer_app_support; do
        docker exec mer-audit psql -U postgres -d meridian -q \
            -c "DROP OWNED BY $r" -c "DROP ROLE IF EXISTS $r" >/dev/null 2>&1 || true
    done
}
leftovers
trap leftovers EXIT

docker exec mer-audit psql -U postgres -d meridian \
    -c "CREATE ROLE mer_app_delivery LOGIN" -c "CREATE ROLE mer_app_support LOGIN" >/dev/null

# второй вход отвергнут, и psql выходит с кодом 2: это и есть опыт
set +e
T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U mer_app_delivery -d meridian -A -t -c "SHOW log_connections"
docker exec -e PGOPTIONS='-c log_connections=' mer-audit \
    psql -U mer_app_support -d meridian -A -t -c "SHOW log_connections"
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'mer_app_'
set -e

docker exec mer-audit psql -U postgres -d meridian \
    -c "DROP OWNED BY mer_app_delivery" -c "DROP ROLE IF EXISTS mer_app_delivery" \
    -c "DROP OWNED BY mer_app_support" -c "DROP ROLE IF EXISTS mer_app_support" >/dev/null

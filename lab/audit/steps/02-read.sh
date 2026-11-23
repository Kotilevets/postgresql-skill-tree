#!/usr/bin/env bash
# Чтение оставляет след: SELECT попадает в журнал сервера.
# Строки журнала — только с метки T0 из часов контейнера (часы демона Docker).
set -euo pipefail
T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "SELECT count(*) FROM clients" >/dev/null
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

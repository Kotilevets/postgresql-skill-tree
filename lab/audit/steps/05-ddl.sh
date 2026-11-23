#!/usr/bin/env bash
# DDL тоже попадает в журнал — и с указанием, что именно создано.
set -euo pipefail
T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "CREATE TABLE audit_probe (id integer)" \
    -c "DROP TABLE audit_probe" >/dev/null
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

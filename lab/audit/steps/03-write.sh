#!/usr/bin/env bash
# Запись и параметры: pgaudit.log_parameter показывает подставленные значения.
set -euo pipefail
T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "UPDATE drones SET status = 'maintenance' WHERE drone_id = 3" >/dev/null
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

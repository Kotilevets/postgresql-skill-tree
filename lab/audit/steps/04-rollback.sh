#!/usr/bin/env bash
# Аудит переживает откат: изменения нет, а запись о попытке есть.
# Один сеанс: обновление в транзакции, откат, чтение города; затем журнал.
set -euo pipefail
T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "BEGIN" \
    -c "UPDATE clients SET city = 'Тверь' WHERE client_id = 1" \
    -c "ROLLBACK" \
    -c "SELECT city FROM clients WHERE client_id = 1"
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

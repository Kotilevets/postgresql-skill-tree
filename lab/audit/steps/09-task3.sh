#!/usr/bin/env bash
# Решения 9.5, задача 3: три разных SELECT в одном сеансе — первые два числа записей.
set -euo pipefail
T0=$(docker exec mer-audit date -u +%Y-%m-%dT%H:%M:%S.%NZ)
docker exec mer-audit psql -U postgres -d meridian \
    -c "SELECT count(*) FROM clients" \
    -c "SELECT count(*) FROM orders" \
    -c "SELECT count(*) FROM drones" >/dev/null
sleep 1
docker logs --since "$T0" mer-audit 2>&1 | grep 'AUDIT:'

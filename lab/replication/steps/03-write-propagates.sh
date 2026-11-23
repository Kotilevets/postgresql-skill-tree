#!/usr/bin/env bash
# Запись на первичном появляется на реплике.
set -euo pipefail
docker exec mer-a psql -U postgres -d meridian -q -c "
INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (99, 1, 'KZN-NEW', 'Казань', 1200, DATE '2026-08-28')
ON CONFLICT (hub_id) DO NOTHING;"
sleep 1
docker exec mer-b psql -U postgres -d meridian -c "
SELECT hub_id, code, city FROM hubs WHERE hub_id = 99 ORDER BY hub_id;"

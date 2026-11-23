#!/usr/bin/env bash
# Слоты репликации: что сервер обещает хранить.
set -euo pipefail
docker exec mer-a psql -U postgres -d meridian -q -c "
SELECT pg_create_physical_replication_slot('slot_reserve')
WHERE NOT EXISTS (SELECT 1 FROM pg_replication_slots WHERE slot_name = 'slot_reserve');" >/dev/null
docker exec mer-a psql -U postgres -d meridian -c "
SELECT slot_name, slot_type, active, restart_lsn IS NULL AS never_used
FROM pg_replication_slots
ORDER BY slot_name;"

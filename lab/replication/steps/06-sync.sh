#!/usr/bin/env bash
# Одну реплику делаем синхронной: фиксация ждёт её подтверждения.
set -euo pipefail
. "$(dirname "$0")/../../resources.sh"
lab_replication_step
docker exec mer-a psql -U postgres -q -c "ALTER SYSTEM SET synchronous_standby_names = 'mer_c';"
docker exec mer-a psql -U postgres -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
sleep 2
docker exec mer-a psql -U postgres -d meridian -c "
SELECT application_name, state, sync_state
FROM pg_stat_replication
ORDER BY application_name;"

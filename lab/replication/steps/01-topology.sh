#!/usr/bin/env bash
# Кто с кем связан: первичный сервер видит обе реплики.
set -euo pipefail
. "$(dirname "$0")/../../resources.sh"
lab_replication_step
# шаг обязан быть независим от порядка запуска: возвращаем стенд к умолчанию
docker exec mer-a psql -U postgres -q -c "ALTER SYSTEM SET synchronous_standby_names = '';"
docker exec mer-a psql -U postgres -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
sleep 1
docker exec mer-a psql -U postgres -d meridian -c "
SELECT application_name,
       state,
       sync_state,
       sent_lsn = replay_lsn AS caught_up
FROM pg_stat_replication
ORDER BY application_name;"

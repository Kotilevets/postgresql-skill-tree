#!/usr/bin/env bash
# Одну реплику делаем синхронной: фиксация ждёт её подтверждения.
set -euo pipefail
# Временная реплика mer-d шагов 11–13: если такой шаг убили снаружи раньше его
# ловушки EXIT, она осталась бы в pg_stat_replication лишней строкой.
docker rm -fv mer-d >/dev/null 2>&1 || true
docker exec mer-a psql -U postgres -q -c "ALTER SYSTEM SET synchronous_standby_names = 'mer_c';"
docker exec mer-a psql -U postgres -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
sleep 2
docker exec mer-a psql -U postgres -d meridian -c "
SELECT application_name, state, sync_state
FROM pg_stat_replication
ORDER BY application_name;"

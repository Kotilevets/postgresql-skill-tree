#!/usr/bin/env bash
# Решения 8.4, задача 4: синхронной делают mer_b вместо mer_c — меняется одно
# имя в командах раздела 8.4.7. Шаг печатает обе реплики: mer_b sync,
# mer_c async, обе streaming.
#
# Стенд шаг возвращает таким, каким нашёл: синхронная mer_b подвесила бы
# вставку задачи 2 при остановленной mer-b. Ловушка EXIT возвращает
# synchronous_standby_names к прежнему значению (обычно — пустому, как после
# 01-topology; после 06-sync — 'mer_c'). Решения возвращают стенд к
# асинхронному умолчанию куском 01-topology#async.
set -euo pipefail
export MSYS_NO_PATHCONV=1

# Временная реплика mer-d шагов 11–13, если такой шаг убили снаружи, была бы
# лишней строкой в pg_stat_replication.
docker rm -fv mer-d >/dev/null 2>&1 || true

WAS="$(docker exec mer-a psql -U postgres -X -t -A -c "SHOW synchronous_standby_names")"
restore() {
    docker exec mer-a psql -U postgres -X -q \
        -c "ALTER SYSTEM SET synchronous_standby_names = '$WAS';" >/dev/null 2>&1 || true
    docker exec mer-a psql -U postgres -X -t -A -q -c "SELECT pg_reload_conf();" >/dev/null 2>&1 || true
}
trap restore EXIT

docker exec mer-a psql -U postgres -q -c "ALTER SYSTEM SET synchronous_standby_names = 'mer_b';"
docker exec mer-a psql -U postgres -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
sleep 2
docker exec mer-a psql -U postgres -d meridian -c "
SELECT application_name, state, sync_state
FROM pg_stat_replication
ORDER BY application_name;"

#!/usr/bin/env bash
# Решения 8.4, задача 2: реплику mer-b останавливают, на первичном пишут хаб 97
# и сорок тысяч строк телеметрии, реплику запускают снова — и она догоняет.
# Шаг печатает, сколько журнала записала вставка (wal_written: у читателя своё,
# число зависит от того, давно ли была контрольная точка), что обе реплики
# снова в streaming и догнали первичный (caught_up), и хаб 97, прочитанный
# на mer-b. Состояние catchup и caught_up = f живут секунду-другую, пока
# реплика проигрывает накопленное: шаг ждёт конца догона и печатает итог.
#
# Вывод pg_ctl в шаг не идёт (по точке в секунду, как в шаге 18), поэтому кусок
# gap выполняется молча; вставка идёт с -q.
#
# Стенд шаг возвращает таким, каким нашёл: уборка (её команды печатают решения)
# удаляет свои строки телеметрии и хаб 97 и возвращает счётчик телеметрии —
# иначе 8.4.8 насчитал бы 52 000 строк вместо 12 000. Тот же возврат стоит
# в начале шага (если прежний запуск прервали) и в ловушке EXIT, которая ещё
# и запускает сервер mer-b, если тот остановлен. В начале обе реплики
# асинхронные, как в 01-topology: после задачи 4 синхронной была бы mer_b,
# и вставка при остановленной mer-b повисла бы.
set -euo pipefail
export MSYS_NO_PATHCONV=1

DATA=/var/lib/postgresql/standby
running() { docker exec -u postgres mer-b pg_ctl -D "$DATA" status >/dev/null 2>&1; }
start_b() {
    docker exec -u postgres -d mer-b bash -c "
    postgres -D $DATA -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
}
# Сервер, который ещё не создал файл postmaster.pid, pg_ctl status видит
# остановленным, поэтому после запуска — пауза перед новой проверкой.
ensure_b() {
    running && return 0
    start_b
    for _ in $(seq 1 50); do running && return 0; sleep 0.2; done
    return 1
}
drop_rows() {
    docker exec mer-a psql -U postgres -d meridian -X -q -c "
DELETE FROM drone_telemetry WHERE recorded_at > TIMESTAMPTZ '2026-08-28 03:00:00+03';
DELETE FROM hubs WHERE hub_id = 97;
SELECT setval('drone_telemetry_telemetry_id_seq', max(telemetry_id)) FROM drone_telemetry;" >/dev/null
}
finish() { ensure_b >/dev/null 2>&1 || true; drop_rows >/dev/null 2>&1 || true; }
trap finish EXIT

# Ждать, пока запрос на сервере не вернёт ожидаемое (до 60 с).
wait_for() {  # $1 — контейнер, $2 — запрос, $3 — ожидаемый ответ, $4 — что ждём
    for _ in $(seq 1 300); do
        [ "$(docker exec "$1" psql -U postgres -d meridian -X -t -A -c "$2" 2>/dev/null || true)" = "$3" ] && return 0
        sleep 0.2
    done
    echo "не дождались: $4"
    exit 1
}

# Временная реплика mer-d шагов 11–13, если такой шаг убили снаружи, была бы
# лишней строкой в pg_stat_replication.
docker rm -fv mer-d >/dev/null 2>&1 || true
ensure_b
drop_rows
docker exec mer-a psql -U postgres -X -q -c "ALTER SYSTEM SET synchronous_standby_names = '';"
docker exec mer-a psql -U postgres -X -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
CAUGHT="SELECT count(*) FROM pg_stat_replication
        WHERE application_name IN ('mer_b', 'mer_c') AND state = 'streaming'
          AND sync_state = 'async' AND sent_lsn = replay_lsn"
wait_for mer-a "$CAUGHT" 2 "обе реплики асинхронные и догнали первичный перед опытом"

{
docker exec -u postgres mer-b pg_ctl -D /var/lib/postgresql/standby stop
START=$(docker exec mer-a psql -U postgres -t -A -c "SELECT pg_current_wal_lsn()")
docker exec mer-a psql -U postgres -d meridian -q -c "
INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (97, 1, 'KZN-GAP', 'Казань', 300, DATE '2026-08-28')
ON CONFLICT (hub_id) DO NOTHING;
INSERT INTO drone_telemetry (drone_id, recorded_at, battery_pct, altitude_m)
SELECT 1, TIMESTAMPTZ '2026-08-28 03:00:00+03' + g * INTERVAL '1 second',
       60, 120.0
FROM generate_series(1, 40000) AS g;"
docker exec -u postgres -d mer-b bash -c "
    postgres -D /var/lib/postgresql/standby -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
} >/dev/null

wait_for mer-a "$CAUGHT" 2 "mer_b вернулась в streaming и догнала первичный"
wait_for mer-b "SELECT count(*) FROM hubs WHERE hub_id = 97" 1 "хаб 97 на mer-b"

docker exec mer-a psql -U postgres -c "
SELECT pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), '$START')) AS wal_written;"
docker exec mer-a psql -U postgres -c "
SELECT application_name, state, sent_lsn = replay_lsn AS caught_up
FROM pg_stat_replication
ORDER BY application_name;"
docker exec mer-b psql -U postgres -d meridian -c "
SELECT hub_id, code, city FROM hubs WHERE hub_id = 97;"

docker exec mer-a psql -U postgres -d meridian -q -c "
DELETE FROM drone_telemetry WHERE recorded_at > TIMESTAMPTZ '2026-08-28 03:00:00+03';
DELETE FROM hubs WHERE hub_id = 97;
SELECT setval('drone_telemetry_telemetry_id_seq', max(telemetry_id)) FROM drone_telemetry;" >/dev/null

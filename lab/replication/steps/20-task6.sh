#!/usr/bin/env bash
# Решения 8.4, задача 6: что ещё меняется при повышении, кроме ответа
# pg_is_in_recovery(). Повышение идёт, как в шаге 12, на одноразовой реплике
# mer-d (она строится молча и в конце убирается — trap). Шаг печатает три
# признака на mer-d до и после повышения (in_recovery, no_receiver,
# receivers), строку mer_d в pg_stat_replication на первичном mer-a до и после
# и ответ повышенного сервера на повторный pg_promote(); напоследок — те же три
# признака после перезапуска бывшей реплики (no_receiver снова t).
#
# Запросы к mer-d идут от имени postgres: в одноразовом контейнере файла
# /root/.psqlrc нет, поэтому ключи вывода стоят в самих командах, а у
# повторного pg_promote() — VERBOSITY verbose, чтобы ошибка несла код.
# После повышения шаг ждёт, пока mer-a заметит, что mer_d отключилась:
# приёмник mer-d останавливается сразу, а процесс, который отдавал ей поток
# на mer-a, выходит через доли секунды.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1

cleanup() { docker rm -fv mer-d >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

docker run -d --name mer-d --network mer-net -e PGPASSWORD=replica \
  --entrypoint sleep postgres:18 infinity >/dev/null
docker exec -u postgres mer-d bash -c '
  pg_basebackup -h mer-a -U replicator -D /var/lib/postgresql/standby -Fp -Xs -R -c fast'
docker exec -u postgres -d mer-d bash -c '
  exec > /tmp/standby.log 2>&1
  postgres -D /var/lib/postgresql/standby -c cluster_name=mer_d'

on_a() { docker exec mer-a psql -U postgres -X -t -A -c "$1"; }
wait_a() {  # $1 — запрос, $2 — ожидаемый ответ, $3 — что ждём (до 60 с)
    for _ in $(seq 1 300); do
        [ "$(on_a "$1" 2>/dev/null || true)" = "$2" ] && return 0
        sleep 0.2
    done
    echo "не дождались: $3"
    exit 1
}
MER_D="SELECT count(*) FROM pg_stat_replication WHERE application_name = 'mer_d' AND state = 'streaming'"
wait_a "$MER_D" 1 "mer_d в streaming на mer-a"
# Приёмник mer-d уже принял поток: pg_last_wal_receive_lsn() не пуст.
for _ in $(seq 1 150); do
  r="$(docker exec -u postgres mer-d psql -d meridian -X -t -A \
        -c 'SELECT pg_last_wal_receive_lsn() IS NOT NULL' 2>/dev/null || true)"
  [ "$r" = "t" ] && break
  sleep 0.2
done

echo "-- mer-d до повышения:"
docker exec -u postgres mer-d psql -d meridian --pset border=2 --pset footer=off -c "
SELECT pg_is_in_recovery() AS in_recovery,
       pg_last_wal_receive_lsn() IS NULL AS no_receiver,
       (SELECT count(*) FROM pg_stat_wal_receiver) AS receivers;"
echo "-- что видит первичный mer-a:"
docker exec mer-a psql -U postgres -c "
SELECT application_name, state
FROM pg_stat_replication
WHERE application_name = 'mer_d';"

docker exec -u postgres mer-d psql -d meridian -X -t -A -q -c "SELECT pg_promote();" >/dev/null
wait_a "SELECT count(*) FROM pg_stat_replication WHERE application_name = 'mer_d'" 0 \
    "mer-a заметила, что mer_d отключилась"

echo "-- mer-d после повышения:"
docker exec -u postgres mer-d psql -d meridian --pset border=2 --pset footer=off -c "
SELECT pg_is_in_recovery() AS in_recovery,
       pg_last_wal_receive_lsn() IS NULL AS no_receiver,
       (SELECT count(*) FROM pg_stat_wal_receiver) AS receivers;"
echo "-- что видит первичный mer-a:"
docker exec mer-a psql -U postgres -c "
SELECT application_name, state
FROM pg_stat_replication
WHERE application_name = 'mer_d';"
echo "-- повторное повышение:"
docker exec -u postgres mer-d psql -d meridian -v VERBOSITY=verbose -c "SELECT pg_promote();" || true

# Перезапуск бывшей реплики: pg_last_wal_receive_lsn() помнит позицию только
# до перезапуска сервера.
docker exec -u postgres mer-d pg_ctl -D /var/lib/postgresql/standby -m fast -w stop >/dev/null
docker exec -u postgres -d mer-d bash -c '
  exec > /tmp/standby.log 2>&1
  postgres -D /var/lib/postgresql/standby -c cluster_name=mer_d'
for _ in $(seq 1 60); do
  r="$(docker exec -u postgres mer-d psql -d meridian -X -t -A -c 'SELECT pg_is_in_recovery()' 2>/dev/null || true)"
  [ "$r" = "f" ] && break
  sleep 0.5
done
echo "-- mer-d после перезапуска:"
docker exec -u postgres mer-d psql -d meridian --pset border=2 --pset footer=off -c "
SELECT pg_is_in_recovery() AS in_recovery,
       pg_last_wal_receive_lsn() IS NULL AS no_receiver,
       (SELECT count(*) FROM pg_stat_wal_receiver) AS receivers;"

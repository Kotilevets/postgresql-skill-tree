#!/usr/bin/env bash
# Реплика с нуля: временный контейнер mer-d в сети стенда снимает копию
# первичного mer-a командой pg_basebackup с ключом -R, запускается на ней и
# становится третьим получателем потока. Ключ -R сам оставляет в каталоге
# копии файл standby.signal и дописывает в postgresql.auto.conf строку
# primary_conninfo — куда подключаться (пароль в выводе скрыт).
#
# mer-d живёт только во время шага: шаг начинает с того, что убирает прежний
# (если предыдущий запуск прервали), и убирает свой при любом исходе (trap).
# Подпись mer_d в pg_stat_replication даёт cluster_name: строка primary_conninfo,
# записанная -R, остаётся нетронутой.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1

cleanup() { docker rm -fv mer-d >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

docker run -d --name mer-d --network mer-net -e PGPASSWORD=replica \
  --entrypoint sleep postgres:18 infinity >/dev/null

docker exec -u postgres mer-d bash -c '
pg_basebackup -h mer-a -U replicator -D /var/lib/postgresql/standby -Fp -Xs -R -c fast
'

echo "-- файл, который ключ -R оставил в каталоге копии:"
docker exec -u postgres mer-d bash -c 'cd /var/lib/postgresql/standby && ls -1 *.signal'
echo "-- строка, которую ключ -R дописал в postgresql.auto.conf:"
docker exec -u postgres mer-d bash -c \
  "grep '^primary_conninfo' /var/lib/postgresql/standby/postgresql.auto.conf" |
  sed -E 's/password=[^ ]+/password=***/'

docker exec -u postgres -d mer-d bash -c '
exec > /tmp/standby.log 2>&1
postgres -D /var/lib/postgresql/standby -c cluster_name=mer_d
'

for _ in $(seq 1 60); do
  n="$(docker exec -e PGOPTIONS='-c synchronous_commit=local' mer-a psql -U postgres -X -t -A -c \
        "SELECT count(*) FROM pg_stat_replication WHERE application_name = 'mer_d' AND state = 'streaming'")"
  [ "$n" = "1" ] && break
  sleep 0.5
done

echo "-- что видит первичный mer-a:"
docker exec -e PGOPTIONS='-c synchronous_commit=local' mer-a \
  psql -U postgres -d meridian -X --pset border=2 --pset footer=off -c "
SELECT usename, application_name, state, sync_state
FROM pg_stat_replication
WHERE application_name = 'mer_d';"

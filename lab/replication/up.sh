#!/usr/bin/env bash
# Стенд репликации «Меридиана»: первичный сервер и две реплики.
#
# Узел 8.4 — единственный в книге, который нельзя показать на одном сервере:
# репликация по определению требует второго. Поэтому здесь поднимается стенд
# из трёх контейнеров. Выводы команд, которые глава запускает на mer-a, mer-b
# и mer-c, получены на нём; остальные запросы главы идут к meridian-pg.
#
#   mer-a  — первичный сервер (порт 55440)
#   mer-b  — асинхронная реплика (порт 55441)
#   mer-c  — синхронная реплика (порт 55442)
#
# Ваш основной контейнер meridian-pg скрипт не трогает: остальные главы
# продолжают работать на нём как прежде.
#
#   bash lab/replication/up.sh          поднять стенд с нуля
#   bash lab/replication/down.sh        убрать за собой
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
IMAGE="postgres:18"
NET="mer-net"
PRIMARY="mer-a"
STANDBYS=("mer-b:55441:mer_b" "mer-c:55442:mer_c")
DATA="/var/lib/postgresql/standby"

say() { printf '\n== %s\n' "$1"; }

say "убираю прежний стенд"
# -v: вместе с контейнером уходит и его безымянный том с каталогом данных
# (образ объявляет VOLUME /var/lib/postgresql); mer-d — временная реплика
# шагов 11–13, если шаг убили раньше, чем он убрал её сам.
docker rm -fv "$PRIMARY" mer-b mer-c mer-d >/dev/null 2>&1 || true
docker network rm "$NET" >/dev/null 2>&1 || true

say "сеть и первичный сервер"
# summarize_wal=on — процесс сводок журнала для инкрементальных копий (шаг
# 09-incremental). Он работает с первой минуты: приращение требует сводок
# от начала полной копии, а журнал, ушедший из pg_wal до включения процесса
# сводок, свести уже нельзя. Реплики поднимаются без него: шаг 09 показывает
# отказ на mer-c.
docker network create "$NET" >/dev/null
docker run -d --name "$PRIMARY" --network "$NET" \
  -e POSTGRES_PASSWORD=meridian -e POSTGRES_DB=meridian \
  -p 127.0.0.1:55440:5432 "$IMAGE" \
  -c shared_buffers=32MB -c max_connections=30 \
  -c wal_level=replica -c max_wal_senders=10 -c max_replication_slots=10 \
  -c hot_standby=on -c wal_keep_size=64MB -c summarize_wal=on >/dev/null

# Готовность проверяется по TCP: при первом запуске образ поднимает временный
# сервер только на unix-сокете, и pg_isready отвечает ему раньше настоящего.
for _ in $(seq 1 60); do
  docker exec "$PRIMARY" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1 && break
  sleep 1
done

say "схема «Меридиана» на первичном"
for f in 001_schema.sql 002_seed.sql 003_streams.sql; do
  docker exec -i "$PRIMARY" psql -U postgres -d meridian -q -v ON_ERROR_STOP=1 \
    < "$ROOT/schema/$f" >/dev/null
done

say "роль репликации и доступ"
docker exec mer-a psql -U postgres -q \
  -c "CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD 'replica'" >/dev/null
HBA="$(docker exec mer-a psql -U postgres -t -A -c 'SHOW hba_file')"
docker exec mer-a bash -c \
  "printf 'host replication replicator all scram-sha-256\n' >> $HBA"
docker exec mer-a psql -U postgres -t -A -c 'SELECT pg_reload_conf()' >/dev/null

for entry in "${STANDBYS[@]}"; do
  name="${entry%%:*}"; rest="${entry#*:}"; port="${rest%%:*}"; appname="${rest##*:}"
  say "реплика $name (подпись $appname, порт $port)"
  docker run -d --name "$name" --network "$NET" -e PGPASSWORD=replica \
    -p 127.0.0.1:"$port":5432 --entrypoint sleep "$IMAGE" infinity >/dev/null
  docker exec -u postgres "$name" bash -c "
    mkdir -p $DATA &&
    pg_basebackup -h $PRIMARY -U replicator -D $DATA -Fp -Xs -R -c fast &&
    chmod 0700 $DATA &&
    sed -i \"s/^primary_conninfo = '/primary_conninfo = 'application_name=$appname /\" $DATA/postgresql.auto.conf
  " >/dev/null
  docker exec -u postgres -d "$name" bash -c "
    postgres -D $DATA -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
done

say "файл настроек psql в контейнерах"
# Кусок ниже объясняет README стенда. Это файл, который предисловие
# советует читателю (рамка без подвала, код ошибки), и четыре строки вокруг
# него: первые две запоминают, что сказал ключ -q, и не дают самим \pset
# печатать ответ, последние две возвращают QUIET таким, каким его оставил
# ключ: с -q psql молчит, без него печатает теги команд, как обычно.
# Файл ложится в домашний каталог root: его читает docker exec <контейнер>
# psql, а команды от имени postgres (docker exec -u postgres) — нет.
# Служебные вызовы выше идут до него и работают как прежде.
for c in mer-a mer-b mer-c; do
  docker exec -i "$c" sh -c 'cat > /root/.psqlrc' <<'PSQLRC'
\set PSQLRC_QUIET :QUIET
\set QUIET 1
\pset border 2
\pset footer off
\set VERBOSITY verbose
\set QUIET :PSQLRC_QUIET
\unset PSQLRC_QUIET
PSQLRC
done

say "жду, пока реплики догонят"
for _ in $(seq 1 30); do
  n="$(docker exec "$PRIMARY" psql -U postgres -X -t -A \
        -c "SELECT count(*) FROM pg_stat_replication WHERE state = 'streaming'")"
  [ "$n" = "2" ] && break
  sleep 1
done

say "стенд поднят"
docker exec "$PRIMARY" psql -U postgres -d meridian -X \
  -c "SELECT application_name, state, sync_state FROM pg_stat_replication ORDER BY application_name"

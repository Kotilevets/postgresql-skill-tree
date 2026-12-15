#!/usr/bin/env bash
# Стенд репликации «Меридиана»: первичный сервер и две реплики.
#
# Для репликации нужен второй сервер. В узлах 8.4 и 8.9 используется стенд
# из трёх контейнеров. Выводы команд, которые глава запускает на mer-a, mer-b
# и mer-c, получены на нём; остальные запросы главы идут к meridian-pg.
#
#   mer-a  — первичный сервер (порт 55440)
#   mer-b  — асинхронная реплика (порт 55441)
#   mer-c  — реплика (порт 55442), шаг 06 делает её синхронной
#
# Ваш основной контейнер meridian-pg скрипт не трогает: остальные главы
# продолжают работать на нём как прежде.
#
#   bash lab/replication/up.sh          поднять стенд с нуля
#   bash lab/replication/down.sh        убрать за собой
set -euo pipefail

IMAGE="postgres:18"
NET="mer-net"
PRIMARY="mer-a"
STANDBYS=("mer-b:55441:mer_b" "mer-c:55442:mer_c")
DATA="/var/lib/postgresql/standby"

say() { printf '\n== %s\n' "$1"; }

. "$(dirname "$0")/../resources.sh"
lab_begin replication

say "сеть и первичный сервер"
# summarize_wal=on — процесс сводок журнала для инкрементальных копий (шаг
# 09-incremental). Он работает с первой минуты: приращение требует сводок
# от начала полной копии, а журнал, ушедший из pg_wal до включения процесса
# сводок, свести уже нельзя. Реплики поднимаются без него: шаг 09 показывает
# отказ на mer-c.
lab_network >/dev/null
lab_container "$PRIMARY" --network "$NET" \
  -e POSTGRES_PASSWORD=meridian -e POSTGRES_DB=meridian \
  -p 127.0.0.1:55440:5432 "$IMAGE" \
  -c shared_buffers=32MB -c max_connections=30 \
  -c wal_level=replica -c max_wal_senders=10 -c max_replication_slots=10 \
  -c hot_standby=on -c wal_keep_size=64MB -c summarize_wal=on >/dev/null

# Готовность проверяется по TCP: при первом запуске образ поднимает временный
# сервер только на unix-сокете, и pg_isready отвечает ему раньше настоящего.
ready=
for _ in $(seq 1 60); do
  if docker exec "$PRIMARY" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1; then
    ready=1; break
  fi
  sleep 1
done
[ -n "$ready" ] || { echo "$PRIMARY не ответил за 60 с" >&2; exit 1; }

say "схема «Меридиана» на первичном"
lab_load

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
  lab_container "$name" --network "$NET" -e PGPASSWORD=replica \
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

say "жду подключения mer_b и mer_c"
for _ in $(seq 1 30); do
  missing="$(docker exec "$PRIMARY" psql -U postgres -X -t -A -v ON_ERROR_STOP=1 -c "
    SELECT coalesce(string_agg(name, ', ' ORDER BY name), 'ready')
    FROM (VALUES ('mer_b'), ('mer_c')) AS expected(name)
    WHERE NOT EXISTS (
      SELECT 1 FROM pg_stat_replication AS r
      WHERE r.application_name = expected.name AND r.state = 'streaming'
    );" | tr -d '\r')"
  [ "$missing" = ready ] && break
  sleep 1
done

docker exec "$PRIMARY" psql -U postgres -d meridian -X \
  -c "SELECT application_name, state, sync_state FROM pg_stat_replication ORDER BY application_name"
if [ "$missing" != ready ]; then
  echo "За 30 с не перешли в streaming — $missing. Стенд не поднят." >&2
  exit 1
fi
say "стенд поднят"
trap - EXIT

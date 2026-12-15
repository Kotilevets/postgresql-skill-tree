#!/usr/bin/env bash
# Вернуть строки, а не сервер: восстановление до точки и перенос строк.
#
# Тот же учебный кластер, что в шагах 14 и 16 (строится заново внутри mer-a,
# порты 5434 и 5435, убирается при любом исходе — trap). Перед уборкой
# на рабочем сервере ставится точка pg_create_restore_point('before_cleanup');
# уборка удаляет все хабы Санкт-Петербурга, а после неё рабочий сервер живёт
# дальше и открывает хаб в Казани — запись, которой до точки не было.
# Копия восстанавливается до точки с recovery_target_action = 'pause' и ждёт:
# переключить приложения на неё — значит потерять казанский хаб. Поэтому
# с восстановленного сервера забирают только пострадавшие строки: на паузе
# он отвечает на чтение (горячий резерв), и pg_dump -t hubs --data-only
# --inserts --on-conflict-do-nothing выгружает таблицу командами
# INSERT … ON CONFLICT DO NOTHING. На рабочем такие команды пропускают
# уцелевшие строки (конфликт по первичному ключу) и возвращают только
# недостающие. Восстановленный сервер не повышается — trap его останавливает.
# Журнал сервера шаг не читает.
set -euo pipefail
export MSYS_NO_PATHCONV=1
. "$(dirname "$0")/../../resources.sh"
lab_replication_step
exec 2>&1

cleanup() {
  docker exec -u postgres mer-a bash -c '
    for d in /tmp/mer-pitr/restored /tmp/mer-pitr/primary; do
      [ -f "$d/postmaster.pid" ] && pg_ctl -D "$d" -m fast -w stop >/dev/null 2>&1
    done
    rm -rf /tmp/mer-pitr' >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

docker exec -i -u postgres -e PGOPTIONS='-c synchronous_commit=local' mer-a bash -s <<'STEP'
set -euo pipefail
exec 2>&1
psql() { command psql -v ON_ERROR_STOP=1 "$@"; }
P=/tmp/mer-pitr
mkdir -p $P/archive

initdb --no-sync -D $P/primary > $P/initdb.log 2>&1
cat >> $P/primary/postgresql.conf <<'CONF'
archive_mode = on
archive_command = 'test ! -f /tmp/mer-pitr/archive/%f && cp %p /tmp/mer-pitr/archive/%f'
CONF
pg_ctl -D $P/primary -o '-p 5434' -l $P/primary.log -w start >/dev/null

psql -p 5434 -X -q -c 'CREATE TABLE hubs (hub_id integer PRIMARY KEY, parent_hub_id integer,
  code text NOT NULL, city text NOT NULL, capacity_units integer NOT NULL, opened_at date NOT NULL)'
psql -p 5432 -d meridian -X -q -c "\copy (SELECT hub_id, parent_hub_id, code, city, capacity_units, opened_at FROM hubs WHERE opened_at <= DATE '2026-08-25' ORDER BY hub_id) TO STDOUT" |
  psql -p 5434 -X -q -c '\copy hubs FROM STDIN'
pg_basebackup -p 5434 -D $P/base -c fast

# Сверяем содержимое каждой строки, в том числе нового хаба, записанного после аварии.
snapshot() {
    psql -p "$1" -X -qAt -c "SELECT row_to_json(h) FROM hubs h WHERE $2 ORDER BY hub_id"
}
before="$(snapshot 5434 true)"
[ "$(psql -p 5434 -X -qAt -c "SELECT count(*) = 9 AND count(DISTINCT code)
   FILTER (WHERE code IN ('SPB-NEVSKY', 'SPB-NORTH', 'SPB-VASILEO')) = 3 FROM hubs")" = t ] || {
    echo "проверьте исходные девять хабов" >&2; exit 1
}

{
psql -p 5434 -c "SELECT pg_create_restore_point('before_cleanup')"
psql -p 5434 -c "DELETE FROM hubs WHERE city = 'Санкт-Петербург'"
t0=$(date +%s%3N)
psql -p 5434 -c "INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
  VALUES (10, 1, 'KZN-CENTRAL', 'Казань', 120, DATE '2026-08-25')"
} >/dev/null
later="$(snapshot 5434 "code = 'KZN-CENTRAL'")"
[ "$(psql -p 5434 -X -qAt -c 'SELECT count(*) FROM hubs')" = 7 ] || {
    echo "после удаления и вставки ожидалось семь хабов" >&2; exit 1
}
[ -n "$later" ] || { echo "нет хаба KZN-CENTRAL" >&2; exit 1; }
SEG="$(psql -p 5434 -X -t -A -c 'SELECT pg_walfile_name(pg_switch_wal())')"
for _ in $(seq 1 150); do [ -f "$P/primary/pg_wal/archive_status/$SEG.done" ] && break; sleep 0.2; done

[ -f "$P/primary/pg_wal/archive_status/$SEG.done" ] || { echo "архив не принял $SEG" >&2; exit 1; }
cp -a $P/base $P/restored
cat >> $P/restored/postgresql.conf <<'CONF'
restore_command = 'cp /tmp/mer-pitr/archive/%f %p'
recovery_target_name = 'before_cleanup'
recovery_target_action = 'pause'
CONF
touch $P/restored/recovery.signal
pg_ctl -D $P/restored -o '-p 5435' -l $P/restored.log -w start >/dev/null
for _ in $(seq 1 150); do
  [ "$(psql -p 5435 -X -t -A -c 'SELECT pg_get_wal_replay_pause_state()')" = paused ] && break
  sleep 0.2
done

[ "$(psql -p 5435 -X -qAt -c 'SELECT pg_get_wal_replay_pause_state()')" = paused ] || {
    echo "копия не остановилась у точки восстановления" >&2; exit 1
}
[ "$(snapshot 5435 true)" = "$before" ] || {
    echo "строки на паузе не совпали с исходными" >&2; exit 1
}
psql -p 5434 -X -t -A -c "SELECT 'рабочий сервер (порт 5434) после уборки и нового хаба, строк в hubs: ' || count(*) FROM hubs"
psql -p 5435 -X -t -A -c "SELECT 'восстановленный (порт 5435) на паузе у точки, строк в hubs: ' || count(*) FROM hubs"
pg_dump -p 5435 -t hubs --data-only --inserts --on-conflict-do-nothing |
  psql -p 5434 -X -1 -q -o /dev/null -f -
[ "$(snapshot 5434 "code <> 'KZN-CENTRAL'")" = "$before" ] &&
    [ "$(snapshot 5434 "code = 'KZN-CENTRAL'")" = "$later" ] || {
        echo "строки рабочего сервера не прошли сверку" >&2; exit 1
    }
t1=$(date +%s%3N)
echo "-- рабочий сервер после переноса:"
psql -p 5434 -X --pset border=2 --pset footer=off -c "
SELECT code, city FROM hubs WHERE city IN ('Санкт-Петербург', 'Казань') ORDER BY code;"
psql -p 5434 -X -t -A -c "SELECT 'рабочий сервер (порт 5434), строк в hubs: ' || count(*) FROM hubs"
printf 'от удаления до сверки строк, мс: %s\n' "$((t1 - t0))"
STEP

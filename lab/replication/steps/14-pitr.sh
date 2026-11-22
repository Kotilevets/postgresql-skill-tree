#!/usr/bin/env bash
# Восстановление на момент времени (PITR) на учебном кластере.
#
# Включить архив журнала на самом mer-a нельзя без его перезапуска
# (archive_mode задаётся только при старте сервера), а перезапуск сбил бы
# остальные шаги. Поэтому шаг строит внутри контейнера mer-a свой маленький
# кластер: каталог /tmp/mer-pitr/primary, порт 5434, архив в /tmp/mer-pitr/archive.
# Туда копируется справочник хабов «Меридиана» (строки датасета: шаги 03 и 09
# добавляют на mer-a свои хабы, открытые после опорного момента 25.08.2026).
#
# Ход: базовая копия; момент «до ошибки»; ошибочный DELETE без WHERE;
# переключение сегмента журнала и ожидание, пока он ляжет в архив; копия
# разворачивается в /tmp/mer-pitr/restored с recovery.signal, restore_command
# и recovery_target_time, стартует на порту 5435 и, дойдя до цели, становится
# самостоятельным сервером (recovery_target_action = 'promote').
#
# Кластер строится заново при каждом запуске и убирается при любом исходе
# (trap): шаг не зависит ни от 16 и 17, ни от порядка. Журнал восстановленного
# сервера — новый файл этого шага; номера транзакций и время в нём скрыты.
set -euo pipefail
export MSYS_NO_PATHCONV=1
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

pg_basebackup -p 5434 -D /tmp/mer-pitr/base -c fast

TARGET_TIME="$(psql -p 5434 -X -t -A -c 'SELECT clock_timestamp()')"
psql -p 5434 -X -q -c 'DELETE FROM hubs'
SEG="$(psql -p 5434 -X -t -A -c 'SELECT pg_walfile_name(pg_switch_wal())')"
for _ in $(seq 1 150); do [ -f "$P/archive/$SEG" ] && break; sleep 0.2; done

cp -a $P/base $P/restored
cat >> $P/restored/postgresql.conf <<CONF
restore_command = 'cp /tmp/mer-pitr/archive/%f %p'
recovery_target_time = '$TARGET_TIME'
recovery_target_action = 'promote'
CONF
touch $P/restored/recovery.signal
pg_ctl -D $P/restored -o '-p 5435' -l $P/restored.log -w start >/dev/null
for _ in $(seq 1 150); do
  [ "$(psql -p 5435 -X -t -A -c 'SELECT pg_is_in_recovery()')" = f ] && break
  sleep 0.2
done

psql -p 5434 -X -t -A -c "SELECT 'рабочий сервер (порт 5434), строк в hubs: ' || count(*) FROM hubs"
psql -p 5435 -X -t -A -c "SELECT 'восстановленный (порт 5435), строк в hubs: ' || count(*) FROM hubs"
echo "-- журнал восстановленного сервера:"
grep -E 'starting point-in-time recovery|recovery stopping|selected new timeline|archive recovery complete' \
    $P/restored.log |
  sed -E 's/^[0-9-]+ [0-9:.]+ [^ ]+ \[[0-9]+\] //;
          s/recovery to [0-9-]+ [0-9:.+-]+/recovery to <момент>/;
          s/transaction [0-9]+/transaction <N>/;
          s/time [0-9-]+ [0-9:.+-]+/time <момент>/'
STEP

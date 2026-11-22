#!/usr/bin/env bash
# Архиватор, который молчит. Учебный кластер (как в шагах 14 и 16: строится
# заново внутри mer-a на порту 5434 и убирается при любом исходе — trap)
# получает archive_command = 'false': команда архивации всегда завершается
# с ошибкой. Сервер при этом работает как ни в чём не бывало — отказ виден только
# в pg_stat_archiver и в журнале сервера, а сегменты журнала остаются в pg_wal
# с пометкой .ready и копятся. Затем команда возвращается (ALTER SYSTEM RESET —
# снова действует строка из postgresql.conf), и отложенный сегмент уходит в архив.
#
# Повторов отказа за время шага бывает разное число (архиватор пробует
# трижды подряд), поэтому печатаются признак failed_count > 0 и первая строка
# отказа в журнале, а не счётчик. Журнал — новый файл этого шага.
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

{
psql -p 5434 -c "ALTER SYSTEM SET archive_command = 'false'"
psql -p 5434 -c "SELECT pg_reload_conf()"
} >/dev/null
# Новый сеанс видит новое значение — значит, сервер перечитал настройки
# и разослал сигнал архиватору раньше, чем сегмент будет переключён.
for _ in $(seq 1 50); do
  [ "$(psql -p 5434 -X -t -A -c 'SHOW archive_command')" = false ] && break
  sleep 0.1
done
psql -p 5434 -X -q -c 'CREATE TABLE wal_filler AS SELECT generate_series(1, 1000) AS n'
psql -p 5434 -X -q -c 'SELECT pg_switch_wal()' >/dev/null
for _ in $(seq 1 150); do
  [ "$(psql -p 5434 -X -t -A -c 'SELECT failed_count > 0 FROM pg_stat_archiver')" = t ] && break
  sleep 0.2
done

echo "-- archive_command = 'false', сегмент журнала переключён:"
psql -p 5434 -X --pset border=2 --pset footer=off -c "
SELECT failed_count > 0 AS failed,
       archived_count,
       (SELECT count(*) FROM pg_ls_archive_statusdir() WHERE name LIKE '%.ready') AS ready
FROM pg_stat_archiver;"
grep -m1 -A1 'archive command failed' $P/primary.log |
  sed -E 's/^[0-9-]+ [0-9:.]+ [^ ]+ \[[0-9]+\] //'

{
psql -p 5434 -c "ALTER SYSTEM RESET archive_command"
psql -p 5434 -c "SELECT pg_reload_conf()"
} >/dev/null
for _ in $(seq 1 150); do
  [ "$(psql -p 5434 -X -t -A -c 'SELECT archived_count > 0 FROM pg_stat_archiver')" = t ] && break
  sleep 0.2
done
echo "-- archive_command возвращён:"
psql -p 5434 -X --pset border=2 --pset footer=off -c "
SELECT archived_count,
       last_archived_wal = last_failed_wal AS failed_wal_archived,
       (SELECT count(*) FROM pg_ls_archive_statusdir() WHERE name LIKE '%.ready') AS ready
FROM pg_stat_archiver;"
STEP

#!/usr/bin/env bash
# Инкрементальная копия (PostgreSQL 17 и новее): полная копия, запись,
# приращение, сборка цепочки, проверка по манифесту и пробный запуск
# собранного каталога. Затем два отказа: сборка без полной копии и приращение
# с сервера, где процесс сводок журнала не включён.
#
# Шаг работает на mer-a: процесс сводок включён там ключом -c summarize_wal=on
# в up.sh, и mer-a на стенде всегда первичный: повышение (шаг 12) идёт на
# временной реплике mer-d. Копии лежат в /tmp/mer-backup внутри контейнера
# mer-a и остаются там для разбора (задача 8); повторный запуск начинает
# с чистого каталога.
set -uo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1
docker exec mer-a psql -U postgres -d meridian -c "
SELECT (SELECT setting FROM pg_settings WHERE name = 'summarize_wal')       AS summarize_wal,
       (SELECT summarizer_pid IS NOT NULL FROM pg_get_wal_summarizer_state()) AS running;"
docker exec -u postgres mer-a bash -c "
  pg_ctl -D /tmp/mer-backup/restored -m fast stop >/dev/null 2>&1; rm -rf /tmp/mer-backup &&
  psql -q -d meridian -c 'DELETE FROM hubs WHERE hub_id = 96' &&
  pg_basebackup -D /tmp/mer-backup/full -c fast &&
  psql -q -d meridian -c \"
    INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
    VALUES (96, 1, 'KZN-INCR', 'Казань', 800, DATE '2026-08-28')\" &&
  pg_basebackup -D /tmp/mer-backup/incr -c fast --incremental=/tmp/mer-backup/full/backup_manifest &&
  pg_combinebackup /tmp/mer-backup/full /tmp/mer-backup/incr -o /tmp/mer-backup/restored &&
  pg_verifybackup /tmp/mer-backup/restored"
docker exec -u postgres mer-a bash -c "
  pg_ctl -D /tmp/mer-backup/restored -o '-p 5433' -l /tmp/mer-backup/restored.log -w start >/dev/null &&
  psql -p 5433 -d meridian --pset border=2 --pset footer=off -c '
SELECT (SELECT count(*) FROM orders)             AS orders,
       (SELECT code FROM hubs WHERE hub_id = 96) AS hub_96;' &&
  pg_ctl -D /tmp/mer-backup/restored -m fast -w stop >/dev/null"
docker exec mer-a psql -U postgres -d meridian -q -c "DELETE FROM hubs WHERE hub_id = 96;"
docker exec -u postgres mer-a pg_combinebackup /tmp/mer-backup/incr -o /tmp/mer-backup/broken
docker exec -u postgres -e PGPASSWORD=replica mer-a pg_basebackup -h mer-c -U replicator \
  -D /tmp/mer-backup/from-mer-c --incremental=/tmp/mer-backup/full/backup_manifest
# Оба отказа выше задуманы; успех шага — собранный каталог на месте.
docker exec mer-a test -d /tmp/mer-backup/restored

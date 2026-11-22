#!/usr/bin/env bash
# Решения 8.4, задача 8: цепочка инкрементальных копий на mer-a. От приращения
# incr шага 09 снимается второе приращение incr2, затем две сборки: без
# среднего звена (отказ pg_combinebackup называет полную копию и две позиции
# журнала, каталог skipped не появляется) и по всей цепочке (backup
# successfully verified). Дальше — метки копий (START WAL LOCATION и
# INCREMENTAL FROM LSN из backup_label) и что лежит в приращении: сколько
# файлов базы «Меридиан» заменено файлами INCREMENTAL.<имя> и сколько везётся
# целиком (считает сам сервер, pg_ls_dir), сколько сводок в копии (ни одной)
# и объём pg_wal против всего каталога: du -sb меряет в байтах, сервер печатает
# рамкой через pg_size_pretty и колонкой wal_over_half отвечает, больше ли
# журнал половины приращения (на этом стоит вывод разбора; колонка
# от прогона к прогону не меняется). Позиции журнала у читателя свои,
# а число файлов и объём приращения зависят от истории стенда (карты
# свободного места появляются, когда до таблиц и указателей доходит очистка,
# а страницы, переписанные очисткой между двумя копиями, попадают
# в приращение).
#
# Шаг сперва молча выполняет 09-incremental: полная копия и приращение снимаются
# подряд, за секунды. Файлы считаются по каталогу базы «Меридиан»: базу
# meridian_restored (8.4.8) глава пересоздаёт, и её файлы зависели бы от того,
# дошла ли до неё автоочистка. Объём всего каталога зависит от набора баз:
# шаг ставит meridian_restored, если её нет (как 8.4.8), чтобы набор был
# таким, каким его оставляет глава.
#
# То, что печать не показывает, шаг проверяет сам и при расхождении пишет
# строку «проверка: …» (вывод разойдётся с книгой): вторая позиция отказа —
# начало приращения incr, первая — начало полной копии; INCREMENTAL FROM LSN
# каждого приращения повторяет START WAL LOCATION предыдущего звена; файл
# hubs и все карты свободного места в приращении лежат целиком; в pg_wal
# приращения — один сегмент.
#
# Стенд шаг возвращает таким, каким нашёл: incr2, skipped и chain ловушка EXIT
# удаляет; если каталога /tmp/mer-backup или базы meridian_restored до шага
# не было, убирает и их.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1

HERE="$(cd "$(dirname "${0//\\//}")" && pwd)"
on_a() { docker exec mer-a psql -U postgres -d "${2:-meridian}" -X -t -A -c "$1"; }
HAD_BACKUP="$(docker exec mer-a bash -c 'test -d /tmp/mer-backup && echo 1 || echo 0')"
HAD_RESTORED="$(on_a "SELECT count(*) FROM pg_database WHERE datname = 'meridian_restored'" postgres)"
restore() {
    docker exec -u postgres mer-a bash -c \
        'rm -rf /tmp/mer-backup/incr2 /tmp/mer-backup/skipped /tmp/mer-backup/chain' >/dev/null 2>&1 || true
    if [ "$HAD_BACKUP" = 0 ]; then
        docker exec -u postgres mer-a bash -c \
            'pg_ctl -D /tmp/mer-backup/restored -m fast stop >/dev/null 2>&1; rm -rf /tmp/mer-backup' \
            >/dev/null 2>&1 || true
    fi
    if [ "$HAD_RESTORED" = 0 ]; then
        on_a "DROP DATABASE IF EXISTS meridian_restored" postgres >/dev/null 2>&1 || true
    fi
}
trap restore EXIT

check() { echo "проверка: $1"; }

if [ "$HAD_RESTORED" = 0 ]; then bash "$HERE/08-dump-restore.sh" >/dev/null; fi
bash "$HERE/09-incremental.sh" >/dev/null

docker exec -u postgres mer-a bash -c "
  rm -rf /tmp/mer-backup/incr2 /tmp/mer-backup/skipped /tmp/mer-backup/chain &&
  pg_basebackup -D /tmp/mer-backup/incr2 -c fast --incremental=/tmp/mer-backup/incr/backup_manifest &&
  pg_combinebackup /tmp/mer-backup/full /tmp/mer-backup/incr2 -o /tmp/mer-backup/skipped 2>&1;
  pg_combinebackup /tmp/mer-backup/full /tmp/mer-backup/incr /tmp/mer-backup/incr2 -o /tmp/mer-backup/chain &&
  pg_verifybackup /tmp/mer-backup/chain &&
  ls /tmp/mer-backup"

docker exec mer-a bash -c "
  cd /tmp/mer-backup &&
  grep -oE '(START WAL LOCATION|INCREMENTAL FROM LSN): [0-9A-F/]+' full/backup_label incr/backup_label incr2/backup_label"

docker exec mer-a psql -U postgres -c "
SELECT f LIKE 'INCREMENTAL.%' AS incremental, count(*) AS files
FROM pg_ls_dir('/tmp/mer-backup/incr/base/' ||
               (SELECT oid FROM pg_database WHERE datname = 'meridian')) AS f
GROUP BY incremental
ORDER BY incremental;"
docker exec mer-a bash -c '
  cd /tmp/mer-backup/incr &&
  ls pg_wal/summaries | wc -l &&
  wal=$(du -sb pg_wal | cut -f1) && incr=$(du -sb . | cut -f1) &&
  psql -U postgres -c "
SELECT pg_size_pretty($wal::bigint)  AS pg_wal,
       pg_size_pretty($incr::bigint) AS incr,
       2 * $wal > $incr              AS wal_over_half;"'

# Проверки того, что печать не показывает.
label() {  # $1 — копия, $2 — строка метки
    docker exec mer-a bash -c "grep '^$2: ' /tmp/mer-backup/$1/backup_label | sed -E 's/^$2: ([0-9A-F/]+).*/\1/'"
}
FULL_START="$(label full 'START WAL LOCATION')"
INCR_START="$(label incr 'START WAL LOCATION')"
INCR_FROM="$(label incr 'INCREMENTAL FROM LSN')"
INCR2_FROM="$(label incr2 'INCREMENTAL FROM LSN')"
[ -n "$FULL_START" ] && [ "$INCR_FROM" = "$FULL_START" ] || check "INCREMENTAL FROM LSN у incr ($INCR_FROM) не равен началу full ($FULL_START)"
[ -n "$INCR_START" ] && [ "$INCR2_FROM" = "$INCR_START" ] || check "INCREMENTAL FROM LSN у incr2 ($INCR2_FROM) не равен началу incr ($INCR_START)"
REFUSAL="$(docker exec -u postgres mer-a pg_combinebackup /tmp/mer-backup/full /tmp/mer-backup/incr2 \
             -o /tmp/mer-backup/skipped 2>&1 || true)"
case "$REFUSAL" in
    *"backup at \"/tmp/mer-backup/full\" starts at LSN $FULL_START, but expected $INCR_START"*) ;;
    *) check "отказ сборки без среднего звена называет не начало full и incr: $REFUSAL" ;;
esac
docker exec mer-a test ! -e /tmp/mer-backup/skipped || check "каталог skipped появился"
HUBS="$(on_a "SELECT pg_relation_filepath('hubs')")"
docker exec mer-a bash -c "cd /tmp/mer-backup/incr && test -f $HUBS && test ! -e ${HUBS%/*}/INCREMENTAL.${HUBS##*/}" \
    || check "файл hubs в приращении лежит не целиком"
FSM_INCR="$(docker exec mer-a bash -c "cd /tmp/mer-backup/incr && find base -type f -name 'INCREMENTAL.*_fsm' | wc -l")"
[ "$FSM_INCR" = 0 ] || check "карт свободного места приращением: $FSM_INCR"
SEGS="$(docker exec mer-a bash -c "cd /tmp/mer-backup/incr && find pg_wal -maxdepth 1 -type f | wc -l")"
[ "$SEGS" = 1 ] || check "файлов в pg_wal приращения: $SEGS"

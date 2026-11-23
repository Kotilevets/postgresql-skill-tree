#!/usr/bin/env bash
# Журнал, который держит слот (раздел 8.4.6).
# На mer-a заводится физический слот slot_hold с немедленным резервированием:
# второй аргумент pg_create_physical_replication_slot — true, и restart_lsn
# заполняется сразу, хотя к слоту никто не подключён. Учебная таблица wal_burst
# пишет в журнал около 4 МБ и тут же удаляется. pg_replication_slots
# показывает слот: active = f, wal_status = reserved (удерживаемое укладывается
# в max_wal_size), safe_wal_size пуст (предела max_slot_wal_keep_size на стенде
# нет, -1), retained — сколько журнала слот держит. Затем слот удаляется.
#
# Слот с резервированием начинает держать журнал не с текущей позиции, а с
# начала последней контрольной точки (restart_lsn = redo; так его заводят
# перед побайтовой копией — с этого места копия начинает проигрывание).
# Поэтому непечатная часть сперва делает CHECKPOINT: тогда retained — почти
# только запись wal_burst, а не всё, что стенд записал с последней точки.
# Объём всё равно непостоянен (служебные записи): у читателя retained своё,
# прочие колонки совпадут с книгой.
#
# Слот, забытый на стенде, попал бы в список шага 05-slots и копил бы журнал
# mer-a без предела. Поэтому slot_hold и wal_burst, если они остались от
# прерванного запуска, шаг удаляет в начале, а ловушка EXIT — при любом исходе.
set -euo pipefail
export MSYS_NO_PATHCONV=1

cleanup() {
    docker exec mer-a psql -U postgres -d meridian -X -q \
        -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'slot_hold';" \
        -c "DROP TABLE IF EXISTS wal_burst;" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup
docker exec mer-a psql -U postgres -X -q -c "CHECKPOINT;"

docker exec mer-a psql -U postgres -d meridian -q -c "
SELECT pg_create_physical_replication_slot('slot_hold', true);" >/dev/null
docker exec mer-a psql -U postgres -d meridian -q -c "
CREATE TABLE wal_burst AS
SELECT g AS n, repeat('x', 100) AS pad FROM generate_series(1, 25000) AS g;
DROP TABLE wal_burst;"
docker exec mer-a psql -U postgres -d meridian -c "
SELECT slot_name, active, wal_status, safe_wal_size,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS retained
FROM pg_replication_slots
WHERE slot_name = 'slot_hold';"

docker exec mer-a psql -U postgres -d meridian -q -c "
SELECT pg_drop_replication_slot('slot_hold');" >/dev/null

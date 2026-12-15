#!/usr/bin/env bash
# Раздел 8.4.7. Отдельно проверяем запись WAL на диск и проигрывание.
# Как и 01-topology, оставляем стенд в асинхронном режиме.
set -euo pipefail
export MSYS_NO_PATHCONV=1
. "$(dirname "$0")/../../resources.sh"
lab_replication_step

query() {
    docker exec "$1" psql -U postgres -d meridian -X -v ON_ERROR_STOP=1 -qAt -c "$2"
}

wait_for() {
    local server="$1" sql="$2" expected="$3" message="$4"
    for _ in $(seq 1 150); do
        [ "$(query "$server" "$sql")" = "$expected" ] && return 0
        sleep 0.2
    done
    echo "не дождались: $message" >&2
    exit 1
}

show_gaps() {
    docker exec mer-a psql -U postgres -d meridian -X -v ON_ERROR_STOP=1 --pset border=2 --pset footer=off -c "
SELECT application_name, state, sync_state,
       pg_wal_lsn_diff(pg_current_wal_flush_lsn(), flush_lsn)  AS flush_gap,
       pg_wal_lsn_diff(pg_current_wal_flush_lsn(), replay_lsn) AS replay_gap
FROM pg_stat_replication
WHERE application_name = 'mer_c';"
}

cleanup() {
    query mer-c 'SELECT pg_wal_replay_resume()' >/dev/null
    query mer-a "DELETE FROM hubs WHERE hub_id = 95 AND code = 'KZN-LAG'"
}

query mer-a "ALTER SYSTEM SET synchronous_standby_names = ''"
query mer-a 'SELECT pg_reload_conf()' >/dev/null
standby="FROM pg_stat_replication WHERE application_name = 'mer_c' AND state = 'streaming'"
wait_for mer-a "SELECT sync_state $standby" async "mer_c асинхронная"
cleanup
trap cleanup EXIT
wait_for mer-a "SELECT replay_lsn >= pg_current_wal_flush_lsn() $standby" t "mer_c догнала первичный перед опытом"

query mer-c 'SELECT pg_wal_replay_pause()' >/dev/null
wait_for mer-c 'SELECT pg_get_wal_replay_pause_state()' paused "проигрывание на mer-c приостановлено"
query mer-a "
INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (95, 1, 'KZN-LAG', 'Казань', 500, DATE '2026-08-28');"

# Отметка после фиксации вставки. Реплика должна уже сохранить её, но пока не проиграть.
target="$(query mer-a 'SELECT pg_current_wal_flush_lsn()')"
wait_for mer-a "SELECT flush_lsn >= '$target' AND replay_lsn < '$target' $standby" t \
    "mer_c подтвердила запись журнала на диск до отметки"
show_gaps
query mer-c "SELECT count(*) FROM hubs WHERE hub_id = 95" | grep -qx 0

query mer-c 'SELECT pg_wal_replay_resume()' >/dev/null
wait_for mer-a "SELECT replay_lsn >= '$target' $standby" t "mer_c проиграла журнал до отметки"
show_gaps
query mer-c "SELECT count(*) FROM hubs WHERE hub_id = 95 AND code = 'KZN-LAG'" | grep -qx 1

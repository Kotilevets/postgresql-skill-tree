#!/usr/bin/env bash
# Транзакционный режим: соединение с сервером выдаётся на одну транзакцию
# и сбросом не чистится, поэтому SET первого клиента достаётся второму.
# SET LOCAL живёт до конца своей транзакции и не утекает.
# RESET ALL — в начале и в конце (trap), затем соединения пула закрываются.
set -euo pipefail
. "$(dirname "$0")/../lib/pool.sh"
stand_reset
client mer_app meridian_tx -q -c "RESET ALL" >/dev/null
cleanup() {
    client mer_app meridian_tx -q -c "RESET ALL" >/dev/null 2>&1 || true
    stand_reset
}
trap cleanup EXIT

echo "-- первый клиент, база пула meridian_tx (транзакционный режим):"
client mer_app meridian_tx -e -c "SET statement_timeout = '1234ms';"
PID=$(server -A -t -c "SELECT pid FROM pg_stat_activity WHERE usename = 'mer_app'" | tr -d '\r')

echo "-- второй клиент той же базы пула:"
client mer_app meridian_tx -e -c "SHOW statement_timeout;"

echo "-- соединение с сервером то же, и сброса на нём не было — последняя команда принадлежит второму клиенту:"
server -c "
SELECT count(*) AS n, bool_and(pid = $PID) AS same_backend, max(query) AS last_query
FROM pg_stat_activity
WHERE usename = 'mer_app';"

echo "-- сброс пул выполняет только в сессионном режиме, если не сказано «всегда»:"
pool_setting server_reset_query_always

echo "-- клиент возвращает умолчания и ставит параметр на одну транзакцию:"
client mer_app meridian_tx -e \
    -c "RESET ALL;" \
    -c "BEGIN;" \
    -c "SET LOCAL statement_timeout = '1234ms';" \
    -c "SHOW statement_timeout;" \
    -c "COMMIT;"

echo "-- следующий клиент:"
client mer_app meridian_tx -e -c "SHOW statement_timeout;"

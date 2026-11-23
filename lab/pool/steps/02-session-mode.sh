#!/usr/bin/env bash
# Сессионный режим: SET первого клиента второй не видит, хотя соединение
# с сервером у них одно и то же, — возвращая соединение в пул, PgBouncer
# выполняет на нём команду сброса (server_reset_query, DISCARD ALL).
set -euo pipefail
. "$(dirname "$0")/../lib/pool.sh"
stand_reset
trap stand_reset EXIT

# Соединение пула с сервером: ждём, пока PgBouncer закончит сброс.
pool_conn() {
    server -A -t -c "SELECT pid, state, query FROM pg_stat_activity WHERE usename = 'mer_app'" | tr -d '\r'
}

echo "-- первый клиент, база пула meridian_session (сессионный режим):"
client mer_app meridian_session -e \
    -c "SET statement_timeout = '1234ms';" \
    -c "SHOW statement_timeout;"

for _ in $(seq 1 50); do
    case "$(pool_conn)" in *"|idle|DISCARD ALL") break ;; esac
    sleep 0.1
done
PID=$(pool_conn | cut -d'|' -f1)

echo "-- клиент отключился; соединение пула с сервером осталось открытым, и последней командой на нём пул выполнил сброс:"
server -c "SELECT usename, state, query FROM pg_stat_activity WHERE usename = 'mer_app';"

echo "-- второй клиент той же базы пула:"
client mer_app meridian_session -e -c "SHOW statement_timeout;"

echo "-- соединение пула с сервером всё то же (n — сколько их, same_backend — тот ли процесс):"
server -c "
SELECT count(*) AS n, bool_and(pid = $PID) AS same_backend
FROM pg_stat_activity
WHERE usename = 'mer_app';"

echo "-- команда сброса — настройка PgBouncer (здесь умолчание):"
pool_setting server_reset_query

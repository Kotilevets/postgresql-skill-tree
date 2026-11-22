#!/usr/bin/env bash
# Места на сервере: потолок, резерв суперпользователя и оба текста 53300.
#
# Соединение самого пула тоже занимает место, поэтому свободные места
# считаются по pg_stat_activity, а не по числу в настройках. Места занимают
# фоновые сеансы с pg_sleep (держатели); в trap они убираются вместе
# с соединениями пула при любом исходе шага.
set -euo pipefail
. "$(dirname "$0")/../lib/pool.sh"
stand_reset
trap stand_reset EXIT
MARK=$(log_mark)

echo "-- места на сервере mer-pool"
server -c "
SELECT name, setting, context
FROM pg_settings
WHERE name IN ('max_connections', 'superuser_reserved_connections')
ORDER BY name;"

client mer_app meridian_tx -q -c "SELECT 1" >/dev/null
echo "-- клиент mer_app поработал через пул (база meridian_tx) и отключился; кто держит соединения:"
server -c "
SELECT usename, client_addr, state, count(*) AS n
FROM pg_stat_activity
WHERE backend_type = 'client backend'
GROUP BY usename, client_addr, state
ORDER BY usename;"

read -r MAX RESERVED BUSY < <(server -A -t -F ' ' -c "
SELECT current_setting('max_connections'),
       current_setting('superuser_reserved_connections'),
       count(*) FILTER (WHERE pid <> pg_backend_pid())
FROM pg_stat_activity
WHERE backend_type = 'client backend';" | tr -d '\r')
FREE=$((MAX - RESERVED - BUSY))
echo "-- обычным ролям свободно: $MAX мест − $RESERVED в резерве − $BUSY занято (не считая этого запроса) = $FREE; их занимают фоновые сеансы mer_app"
for _ in $(seq 1 "$FREE"); do hold mer_app; done
wait_running "$FREE"

echo "-- ещё один вход под mer_app:"
try_login mer_app

echo "-- суперпользователь входит и сейчас; клиентских сеансов на сервере вместе с его собственным:"
server -c "SELECT count(*) AS n FROM pg_stat_activity WHERE backend_type = 'client backend';"

REST=$((MAX - BUSY - FREE))
echo "-- оставшиеся $REST места занимают фоновые сеансы postgres; ещё один вход, теперь суперпользователя:"
for _ in $(seq 1 "$REST"); do hold postgres; done
wait_running $((FREE + REST))
try_login postgres

echo "-- а клиент пула обслужен: соединение пула с сервером уже открыто"
client mer_app meridian_tx -c "SELECT current_user, current_database();"

echo "-- журнал сервера за шаг (префикс строки %e — код ошибки):"
log_since "$MARK" '^53300 ' 2

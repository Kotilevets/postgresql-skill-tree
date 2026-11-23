#!/usr/bin/env bash
# Логическая копия: выгрузить базу и развернуть её рядом под другим именем.
# Строки переезжают все, статистика планировщика — нет: pg_dump 18 по умолчанию
# её не выгружает. Столбец hubs_stats детерминирован: у hubs меньше 56 строк,
# и автоочистка сама её в восстановленной базе не проанализирует.
set -euo pipefail
docker exec mer-a bash -c "
  pg_dump -U postgres -d meridian -Fc -f /tmp/meridian.dump &&
  psql -U postgres -q -c 'DROP DATABASE IF EXISTS meridian_restored' &&
  psql -U postgres -q -c 'CREATE DATABASE meridian_restored' &&
  pg_restore -U postgres -d meridian_restored /tmp/meridian.dump" >/dev/null 2>&1
docker exec mer-a psql -U postgres -d meridian_restored -c "
SELECT (SELECT count(*) FROM orders)       AS orders,
       (SELECT count(*) FROM order_items)  AS order_items,
       (SELECT count(*) FROM clients)      AS clients,
       (SELECT count(*) FROM drone_telemetry) AS telemetry,
       (SELECT count(*) FROM pg_stats WHERE tablename = 'hubs') AS hubs_stats;"

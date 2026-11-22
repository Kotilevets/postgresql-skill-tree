#!/usr/bin/env bash
# Учёт запросов включён: модуль pg_stat_statements загружен при старте
# сервера, номер запроса (queryid) считается, учитываются запросы верхнего
# уровня, расширение создано в базе meridian. compute_query_id равен auto:
# номер считает сам сервер, как только его попросил загруженный модуль.
# Шаг ничего не меняет. Его запросы учёт тоже записывает, но в разность
# шага 02 они не попадают: та берёт только прибавившееся за время самого
# шага, и лёгкого и тяжёлого запросов шаг 01 не выполняет.
set -euo pipefail

docker exec mer-stats psql -U postgres -d meridian -c "
SELECT name, setting
FROM pg_settings
WHERE name IN ('shared_preload_libraries', 'compute_query_id', 'pg_stat_statements.track')
ORDER BY name;" -c "
SELECT extname, extversion FROM pg_extension WHERE extname = 'pg_stat_statements';"

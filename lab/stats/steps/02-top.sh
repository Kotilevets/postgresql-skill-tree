#!/usr/bin/env bash
# Какой запрос грузит сервер. Снимок pg_stat_statements, две нагрузки
# pgbench — частый дешёвый запрос (100 вызовов) и редкий дорогой (5), — и
# разность по ключу записи учёта: что прибавилось за время шага. Шаг учёт
# не обнуляет, а сброс шага 04 разности не мешает: запись, которой нет
# в снимке, считается с нуля. Разность зависит только от нагрузки шага,
# поэтому шаг можно повторять сколько угодно раз и в любом порядке с другими.
#
# Снимок живёт во временной таблице и умирает вместе с сеансом. Поэтому всё
# идёт в одном сеансе psql, а pgbench запускается из него же командой \!
# (оболочка того места, где работает psql, — внутри контейнера). Убирать
# за собой нечего. Ключ -q обязателен: без него CREATE TABLE AS напечатал бы
# число записей учёта, а оно растёт вместе с историей стенда.
#
# Непостоянны только время (total_ms, mean_ms) и TPS в строках pgbench:
# у вас эти значения будут свои. Порядок строк,
# текст запроса, calls и rows одинаковы в каждом прогоне.
set -euo pipefail
export MSYS_NO_PATHCONV=1

docker exec -i mer-stats psql -U postgres -d meridian -q <<'SQL'
CREATE TEMP TABLE stat_before AS
    SELECT userid, dbid, toplevel, queryid, calls, rows, total_exec_time
    FROM pg_stat_statements;
\! pgbench -U postgres -n -t 100 -f /tmp/light.sql meridian | grep -E '^(number of transactions actually|tps)'
\! pgbench -U postgres -n -t 5 -f /tmp/heavy.sql meridian | grep -E '^(number of transactions actually|tps)'
WITH d AS (
    SELECT s.query,
           s.calls - coalesce(b.calls, 0) AS calls,
           s.rows - coalesce(b.rows, 0) AS rows,
           s.total_exec_time - coalesce(b.total_exec_time, 0) AS total_ms
    FROM pg_stat_statements AS s
    LEFT JOIN stat_before AS b USING (userid, dbid, toplevel, queryid)
)
SELECT left(query, 60) AS query, calls, rows,
       round(total_ms::numeric, 2) AS total_ms,
       round((total_ms / calls)::numeric, 3) AS mean_ms
FROM d
WHERE calls > 0
  AND query NOT LIKE '%stat_before%'
ORDER BY total_ms DESC;
SQL

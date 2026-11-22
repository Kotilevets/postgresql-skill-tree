#!/usr/bin/env bash
# Задача узла 8.7: третья нагрузка и её место в топе по времени и по вызовам.
# Те же лёгкая (100 вызовов) и тяжёлая (5) нагрузки, что в шаге 02, и третья —
# 40 вызовов запроса, который считает разные записи телеметрии, приводя
# каждую к тексту: проход по 12 000 строкам, перевод metrics в текст
# и сортировка строк. По вызовам он посередине (100 > 40 > 5), по времени —
# первый: дороже тяжёлого в десятки раз.
#
# Сценарий третьей нагрузки шаг пишет в /tmp/third.sql сам, поверх прежнего:
# повторный запуск ничего не копит. Остальное — как в шаге 02: снимок во
# временной таблице того же сеанса, pgbench из него командой \!, разность
# по ключу записи учёта; сброс шага 04 ей не мешает. Лёгкий и тяжёлый запросы
# идут из тех же файлов, что в шаге 02, — тем же написанием: учёт хранит
# текст того вызова, который завёл запись.
#
# Непостоянны только total_ms, mean_ms и TPS: у вас эти значения будут свои.
set -euo pipefail
export MSYS_NO_PATHCONV=1

docker exec -i mer-stats bash -c 'cat > /tmp/third.sql' <<'EOF'
SELECT count(DISTINCT metrics::text) FROM drone_telemetry;
EOF

docker exec -i mer-stats psql -U postgres -d meridian -q <<'SQL'
CREATE TEMP TABLE stat_before AS
    SELECT userid, dbid, toplevel, queryid, calls, rows, total_exec_time
    FROM pg_stat_statements;
\! pgbench -U postgres -n -t 100 -f /tmp/light.sql meridian | grep -E '^(number of transactions actually|tps)'
\! pgbench -U postgres -n -t 5 -f /tmp/heavy.sql meridian | grep -E '^(number of transactions actually|tps)'
\! pgbench -U postgres -n -t 40 -f /tmp/third.sql meridian | grep -E '^(number of transactions actually|tps)'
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

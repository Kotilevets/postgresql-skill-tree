#!/usr/bin/env bash
# Предел соединений роли: у mer_limited он 0 (задан при подъёме стенда),
# и сервер отказывает ей с тем же кодом 53300, но своим текстом.
set -euo pipefail
. "$(dirname "$0")/../lib/pool.sh"
stand_reset
trap stand_reset EXIT
MARK=$(log_mark)

echo "-- предел соединений ролей стенда (-1 — предела нет):"
server -c "
SELECT rolname, rolconnlimit
FROM pg_roles
WHERE rolname IN ('mer_app', 'mer_limited')
ORDER BY rolname;"

echo "-- вход под mer_limited при свободных местах на сервере:"
try_login mer_limited

echo "-- журнал сервера за шаг:"
log_since "$MARK" '^53300 ' 1

#!/usr/bin/env bash
# Решение задачи 5 узла 9.0: mer_app пускают только в базу meridian. Первая
# строка пускает туда по паролю, вторая отказывает во всём остальном — без
# неё mer_app дошёл бы до правила образа «127.0.0.1 trust». Файл проверяется
# по pg_hba_file_rules до перечитывания: ошибок нет, строки на своих местах.
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

hba_clean
trap hba_clean EXIT

hba_top <<'EOF'
host    meridian    mer_app    all    scram-sha-256
host    all         mer_app    all    reject
EOF

echo "-- проверка до перечитывания:"
frame "
SELECT rule_number, database, user_name, auth_method, error
FROM pg_hba_file_rules
WHERE rule_number <= 2 OR error IS NOT NULL
ORDER BY rule_number;"

MARK="$(log_mark)"
echo "-- перечитать файл:"
frame "SELECT pg_reload_conf();"
wait_log "$MARK" 'received SIGHUP'

MARK="$(log_mark)"
echo "-- mer_app, база meridian:"
login mer_app app-pass meridian
echo "-- mer_app, база postgres:"
login mer_app app-pass postgres
wait_log "$MARK" '^28000 '
echo "-- журнал сервера:"
log_show "$MARK" 'mer_app'

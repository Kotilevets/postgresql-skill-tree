#!/usr/bin/env bash
# Две строки в начало pg_hba.conf: mer_app входит по паролю scram-sha-256,
# mer_blocked не входит вовсе. Представление pg_hba_file_rules читает файл
# с диска и видит новые строки ещё до перечитывания; в силу они вступают
# только после pg_reload_conf().
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

hba_clean
trap hba_clean EXIT

hba_top <<'EOF'
host    all    mer_app        all    scram-sha-256
host    all    mer_blocked    all    reject
EOF

echo "-- pg_hba.conf с двумя новыми строками, до перечитывания:"
frame "
SELECT rule_number, type, database, user_name, address, auth_method
FROM pg_hba_file_rules
ORDER BY rule_number;"

MARK="$(log_mark)"
echo "-- перечитать файл:"
frame "SELECT pg_reload_conf();"
wait_log "$MARK" 'received SIGHUP'
echo "-- журнал сервера:"
log_show "$MARK" 'received SIGHUP'

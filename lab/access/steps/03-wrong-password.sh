#!/usr/bin/env bash
# Правила шага 01 в силе: mer_app с неверным паролем. psql печатает отказ
# без кода SQLSTATE; журнал сервера — с кодом (log_line_prefix = '%e ')
# и строкой pg_hba.conf, по которой судили вход.
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

hba_clean
trap hba_clean EXIT

hba_top <<'EOF'
host    all    mer_app        all    scram-sha-256
host    all    mer_blocked    all    reject
EOF
reload

MARK="$(log_mark)"
echo "-- mer_app, неверный пароль:"
login mer_app wrong-pass
wait_log "$MARK" 'Connection matched'
echo "-- журнал сервера:"
log_show "$MARK" '^28P01 '

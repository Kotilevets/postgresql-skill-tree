#!/usr/bin/env bash
# Правила шага 01 в силе: mer_blocked отказано по строке reject, и верный
# пароль не помогает — до пароля дело не доходит.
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
echo "-- mer_blocked, верный пароль:"
login mer_blocked blocked-pass
wait_log "$MARK" '^28000 '
echo "-- журнал сервера:"
log_show "$MARK" '^28000 '

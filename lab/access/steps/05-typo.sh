#!/usr/bin/env bash
# Опечатка в способе входа. pg_hba_file_rules показывает ошибку до
# перечитывания; pg_reload_conf() всё равно отвечает t, а сервер файл
# не принимает целиком и продолжает судить по прежним правилам — здесь
# по правилу образа «127.0.0.1 trust»: mer_app входит с неверным паролем.
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

hba_clean
trap hba_clean EXIT

hba_top <<'EOF'
host    all    mer_app    all    scram-sha-265
EOF

echo "-- в начале pg_hba.conf строка с опечаткой; проверка до перечитывания:"
frame "
SELECT line_number, rule_number, error
FROM pg_hba_file_rules
WHERE error IS NOT NULL;"

MARK="$(log_mark)"
echo "-- перечитать всё равно:"
frame "SELECT pg_reload_conf();"
wait_log "$MARK" 'was not reloaded'
echo "-- журнал сервера:"
log_show "$MARK" 'received SIGHUP|^F0000 |was not reloaded'

MARK="$(log_mark)"
echo "-- mer_app, неверный пароль:"
login mer_app wrong-pass
wait_log "$MARK" 'mer_app'
echo "-- журнал сервера:"
log_show "$MARK" 'mer_app'

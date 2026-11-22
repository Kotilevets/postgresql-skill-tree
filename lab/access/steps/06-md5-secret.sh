#!/usr/bin/env bash
# Переход с md5 на scram. У mer_legacy пароль хранится md5-хешем (так его
# создал up.sh); строка scram-sha-256 такую роль не пускает и с верным
# паролем. Пароль, заданный заново при password_encryption = scram-sha-256
# (умолчание PostgreSQL 18), — вход. При выходе шаг возвращает роли
# md5-хеш, а файлу правил — исходный вид.
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

# Способ хеширования — сравнением с образцом, как в книге (9.0.1): сам хеш,
# даже его начало, не печатается.
HASH_KIND="$(cat <<'SQL'
SELECT rolname AS "роль",
       rolpassword LIKE 'md5%' AS "md5",
       rolpassword LIKE 'SCRAM-SHA-256$%' AS "scram-sha-256"
FROM pg_authid
WHERE rolname = 'mer_legacy';
SQL
)"

legacy_md5() {
    admin -c "SET password_encryption = 'md5'" -c "SET client_min_messages = error" \
          -c "ALTER ROLE mer_legacy PASSWORD 'vesna-2024'"
}

legacy_md5
hba_clean
trap 'legacy_md5; hba_clean' EXIT

hba_top <<'EOF'
host    all    mer_legacy    all    scram-sha-256
EOF
reload

echo "-- как хранится пароль mer_legacy:"
frame "$HASH_KIND"

MARK="$(log_mark)"
echo "-- mer_legacy, верный пароль:"
login mer_legacy vesna-2024
wait_log "$MARK" 'Connection matched'
echo "-- журнал сервера:"
log_show "$MARK" '^28P01 '

echo "-- пароль задан заново:"
docker exec mer-access psql -U postgres -X -q \
    -c "ALTER ROLE mer_legacy PASSWORD 'vesna-2024'"
frame "$HASH_KIND"

MARK="$(log_mark)"
echo "-- mer_legacy, тот же пароль:"
login mer_legacy vesna-2024
wait_log "$MARK" 'identity="mer_legacy"'
echo "-- журнал сервера:"
log_show "$MARK" 'mer_legacy'

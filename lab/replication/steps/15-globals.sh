#!/usr/bin/env bash
# Глобальные объекты кластера: роли. pg_dump выгружает одну базу, и ролей в его
# выгрузке нет; их переносит pg_dumpall --globals-only. Ключ --no-role-passwords
# оставляет хеши паролей на сервере. Печатаются только строки CREATE ROLE /
# ALTER ROLE: комментарии, SET и строки \restrict / \unrestrict со случайным
# ключом (PostgreSQL 18) вырезаны. Шаг ничего не создаёт и не меняет.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1
docker exec -e PGOPTIONS='-c synchronous_commit=local' mer-a bash -c '
pg_dumpall -U postgres --globals-only --no-role-passwords
' | grep -E '^(CREATE|ALTER) ROLE '

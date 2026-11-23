#!/usr/bin/env bash
# Стенд аудита для узла 9.5.
#
# pgaudit загружается при старте сервера (shared_preload_libraries): его
# ставят в систему и перезапускают сервер. Чтобы не трогать meridian-pg,
# на котором идут остальные главы, стенд поднимает отдельный контейнер
# mer-audit со своим портом и той же базой «Меридиан».
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
NAME=mer-audit
PORT=55443

# Любой сбой подъёма убирает контейнер вместе с томом: наполовину поднятый
# стенд выглядел бы рабочим, и шаги пошли бы на нём.
refuse() {
    echo "$1"
    docker rm -fv "$NAME" >/dev/null 2>&1 || true
    echo "стенд аудита не поднят; meridian-pg не тронут"
    exit 1
}
trap 'refuse "подъём стенда прервался (строка $LINENO)"' ERR

echo "== убираю прежний стенд, если он был (вместе с томом)"
docker rm -fv "$NAME" >/dev/null 2>&1 || true

echo "== поднимаю $NAME на порту $PORT (открыт только для 127.0.0.1)"
docker run -d --name "$NAME" \
    -e POSTGRES_PASSWORD=meridian \
    -e POSTGRES_DB=postgres \
    -p 127.0.0.1:"$PORT":5432 \
    postgres:18 >/dev/null

echo "== жду готовности"
for _ in $(seq 1 60); do
    # по TCP: временный сервер инициализации слушает только сокет
    if docker exec "$NAME" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1; then break; fi
    sleep 1
done

echo "== ставлю pgaudit"
# Пакет лежит в репозитории PGDG, а всё, что ему нужно, в образе уже есть:
# обновляется только список PGDG. Полный индекс Debian — десяток мегабайт,
# и на медленной сети его загрузка не укладывалась в подъём стенда.
docker exec "$NAME" bash -c "
    apt-get update -qq -o Dir::Etc::sourcelist=sources.list.d/pgdg.list \
        -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 >/dev/null 2>&1 &&
    apt-get install -y -qq postgresql-18-pgaudit >/dev/null 2>&1" \
    || refuse 'не удалось установить pgaudit: нужен доступ в сеть'

echo "== настраиваю загрузку расширения и состав журнала"
# ALTER SYSTEM нельзя выполнять внутри транзакции, поэтому каждая команда
# идёт отдельным -c: psql оборачивает несколько команд в одном -c в транзакцию.
# log_connections: о каждом подключении — как клиент проверен и под какой
# ролью пущен (раздел 9.5.14, опыт steps/08-connections.sh).
# log_line_prefix: каждая строка журнала начинается с метки времени (%m),
# роли подключения и базы (%u@%d) — «кто и когда» у записи аудита (9.5.8).
docker exec "$NAME" psql -U postgres -X -q     -c "ALTER SYSTEM SET shared_preload_libraries = 'pgaudit'"     -c "ALTER SYSTEM SET log_statement = 'none'"     -c "ALTER SYSTEM SET log_connections = 'authentication,authorization'"     -c "ALTER SYSTEM SET log_disconnections = 'off'"     -c "ALTER SYSTEM SET log_line_prefix = '%m %u@%d '"     -c "ALTER SYSTEM SET pgaudit.log = 'read, write, ddl'"     -c "ALTER SYSTEM SET pgaudit.log_client = 'off'"     -c "ALTER SYSTEM SET pgaudit.log_parameter = 'on'"     -c "ALTER SYSTEM SET pgaudit.log_relation = 'on'"     -c "ALTER SYSTEM SET pgaudit.log_statement_once = 'off'"

echo "== перезапускаю, чтобы расширение загрузилось"
docker restart "$NAME" >/dev/null
for _ in $(seq 1 60); do
    # по TCP: временный сервер инициализации слушает только сокет
    if docker exec "$NAME" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1; then break; fi
    sleep 1
done
sleep 2

echo "== разворачиваю базу «Меридиан»"
docker exec "$NAME" psql -U postgres -X -q -c "CREATE DATABASE meridian" >/dev/null
for f in 001_schema.sql 002_seed.sql 003_streams.sql; do
    if [ -f "$ROOT/schema/$f" ]; then
        docker exec -i "$NAME" psql -U postgres -d meridian -X -q < "$ROOT/schema/$f" >/dev/null
    fi
done

echo "== включаю pgaudit в базе"
docker exec "$NAME" psql -U postgres -d meridian -X -q \
    -c "CREATE EXTENSION IF NOT EXISTS pgaudit" >/dev/null

echo "== кладу настройки вывода psql в /root/.psqlrc"
# docker exec идёт от root, и psql читает его ~/.psqlrc: рамки и коды ошибок,
# как в книге, без ключей у каждой команды. Строки вокруг трёх настроек
# предисловия сохраняют ключ -q и глушат ответы самих \pset.
docker exec -i mer-audit sh -c 'cat > /root/.psqlrc' <<'PSQLRC'
\set PSQLRC_QUIET :QUIET
\set QUIET 1
\pset border 2
\pset footer off
\set VERBOSITY verbose
\set QUIET :PSQLRC_QUIET
\unset PSQLRC_QUIET
PSQLRC

echo "== проверка"
docker exec "$NAME" psql -U postgres -d meridian -c "
SELECT e.extname AS extension,
       (SELECT setting FROM pg_settings WHERE name = 'shared_preload_libraries') AS preloaded,
       (SELECT setting FROM pg_settings WHERE name = 'pgaudit.log') AS audit_log
FROM pg_extension AS e
WHERE e.extname = 'pgaudit';"

echo "стенд аудита готов: контейнер $NAME, порт $PORT; meridian-pg не тронут"

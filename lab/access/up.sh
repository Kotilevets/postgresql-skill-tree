#!/usr/bin/env bash
# Стенд доступа для узла 9.0: кто может войти на сервер (pg_hba.conf)
# и как защитить соединение (TLS).
#
# Файл pg_hba.conf действует на весь сервер, а книжный контейнер meridian-pg
# нужен всем главам сразу, поэтому правила правят здесь — в отдельном
# контейнере mer-access с той же базой «Меридиан». Порт наружу не открыт
# и сети у контейнера нет: шаги входят на сервер изнутри контейнера
# (docker exec) по адресу 127.0.0.1 — как программа на той же машине.
#
#   bash lab/access/up.sh          поднять стенд с нуля
#   bash lab/access/down.sh        убрать за собой
set -euo pipefail
# Git Bash под Windows превращает аргументы вида /tmp/... в пути Windows.
export MSYS_NO_PATHCONV=1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAME=mer-access

say() { printf '\n== %s\n' "$1"; }
# Любой сбой подъёма убирает контейнер: наполовину поднятый стенд выглядел
# бы рабочим, и шаги пошли бы на нём.
refuse() {
    echo "$1"
    docker rm -fv "$NAME" >/dev/null 2>&1 || true
    echo "стенд доступа не поднят; meridian-pg не тронут"
    exit 1
}
trap 'refuse "подъём стенда прервался (строка $LINENO)"' ERR

say "убираю прежний стенд, если он был (вместе с томом)"
docker rm -fv "$NAME" >/dev/null 2>&1 || true

say "поднимаю $NAME"
# log_line_prefix='%e ' — код SQLSTATE в начале каждой строки журнала:
# psql печатает отказ входа без кода, а журнал сервера — с ним.
# log_connections=authentication — строка о каждом входе: как клиент
# проверен и по какой строке pg_hba.conf.
docker run -d --name "$NAME" --network none \
    -e POSTGRES_PASSWORD=meridian -e POSTGRES_DB=meridian \
    postgres:18 \
    -c "log_line_prefix=%e " -c log_connections=authentication >/dev/null

# Готовность — по TCP: при первом запуске образ поднимает временный сервер
# только на сокете, и он отвечает раньше настоящего.
ready=""
for _ in $(seq 1 60); do
    if docker exec "$NAME" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1; then
        ready=1; break
    fi
    sleep 1
done
[ -n "$ready" ] || refuse "сервер $NAME не ответил за 60 с"

say "схема «Меридиана»"
for f in 001_schema.sql 002_seed.sql 003_streams.sql; do
    docker exec -i "$NAME" psql -U postgres -d meridian -X -q -v ON_ERROR_STOP=1 \
        < "$ROOT/schema/$f" >/dev/null
done

say "роли: mer_app и mer_blocked — с паролем scram, mer_legacy — с md5-хешем"
# Предупреждение 01P01 об устаревшем md5 разбирает раздел 9.0.1; здесь оно
# заглушено, чтобы не путать вывод подъёма.
docker exec mer-access psql -U postgres -X -q \
    -c "CREATE ROLE mer_app LOGIN PASSWORD 'app-pass'" \
    -c "CREATE ROLE mer_blocked LOGIN PASSWORD 'blocked-pass'" \
    -c "SET password_encryption = 'md5'" \
    -c "SET client_min_messages = error" \
    -c "CREATE ROLE mer_legacy LOGIN PASSWORD 'vesna-2024'"

say "самоподписанный сертификат (CN localhost) в каталоге данных"
# Ключ и сертификат сервера лежат там, где их ищут умолчания ssl_key_file
# и ssl_cert_file. Копия сертификата в /tmp/root.crt — корневой сертификат
# для клиента: им psql проверяет сервер (sslmode=verify-full, шаг 07).
docker exec -u postgres mer-access bash -c 'cd "$PGDATA" &&
    openssl req -new -x509 -days 3650 -nodes -subj "/CN=localhost" \
        -keyout server.key -out server.crt 2>/dev/null &&
    chmod 600 server.key &&
    cp server.crt /tmp/root.crt'

say "включаю TLS: ssl меняется перечитыванием, без перезапуска"
MARK="$(docker logs "$NAME" 2>&1 | wc -l | tr -d ' \r')"
docker exec mer-access psql -U postgres -X -q -c "ALTER SYSTEM SET ssl = on"
docker exec mer-access psql -U postgres -X -t -A -c "SELECT pg_reload_conf()"
changed=""
for _ in $(seq 1 50); do
    LOG="$(docker logs "$NAME" 2>&1 | tail -n +$((MARK + 1)))"
    if grep -q 'parameter "ssl" changed to "on"' <<<"$LOG"; then
        changed=1; break
    fi
    sleep 0.2
done
[ -n "$changed" ] || refuse "сервер не включил ssl после перечитывания"

say "копия исходного pg_hba.conf — с неё начинает каждый шаг"
HBA="$(docker exec "$NAME" psql -U postgres -X -t -A -c 'SHOW hba_file' | tr -d '\r')"
docker exec "$NAME" cp "$HBA" /tmp/pg_hba.orig

say "проверка"
docker exec "$NAME" psql -U postgres -d meridian -X --pset border=2 --pset footer=off -c "
SELECT name, setting
FROM pg_settings
WHERE name IN ('ssl', 'log_connections', 'log_line_prefix', 'hba_file')
ORDER BY name;" -c "
SELECT rolname,
       rolpassword LIKE 'md5%' AS md5,
       rolpassword LIKE 'SCRAM-SHA-256\$%' AS scram
FROM pg_authid
WHERE rolname IN ('mer_app', 'mer_blocked', 'mer_legacy')
ORDER BY rolname;" -c "
SELECT count(*) AS hba_rules FROM pg_hba_file_rules;"
docker exec "$NAME" \
    psql "host=localhost dbname=meridian user=postgres sslmode=verify-full sslrootcert=/tmp/root.crt" \
    -X --pset border=2 --pset footer=off \
    -c "SELECT ssl, version FROM pg_stat_ssl WHERE pid = pg_backend_pid()"

echo "стенд доступа готов: контейнер $NAME, порт наружу не открыт; meridian-pg не тронут"

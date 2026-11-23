#!/usr/bin/env bash
# Стенд учёта запросов для узла 8.7: какой запрос грузит сервер
# (pg_stat_statements).
#
# Модуль pg_stat_statements грузится только при старте сервера
# (shared_preload_libraries), а книжный контейнер meridian-pg перезапускать
# нельзя — он нужен всем главам сразу; без модуля в памяти сервер отвечает на
# запрос к учёту ошибкой 55000 (узел 8.3). Поэтому учёт смотрят здесь —
# в отдельном контейнере mer-stats с той же базой «Меридиан». Порт наружу
# не открыт и сети у контейнера нет: шаги работают изнутри контейнера
# (docker exec). Образ postgres:18 и программа pgbench в нём уже есть —
# ничего не скачивается.
#
#   bash lab/stats/up.sh          поднять стенд с нуля
#   bash lab/stats/down.sh        убрать за собой
set -euo pipefail
# Git Bash под Windows превращает аргументы вида /tmp/... в пути Windows.
export MSYS_NO_PATHCONV=1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAME=mer-stats

say() { printf '\n== %s\n' "$1"; }
# Любой сбой подъёма убирает контейнер: наполовину поднятый стенд выглядел
# бы рабочим, и шаги пошли бы на нём.
refuse() {
    echo "$1"
    docker rm -fv "$NAME" >/dev/null 2>&1 || true
    echo "стенд учёта запросов не поднят; meridian-pg не тронут"
    exit 1
}
trap 'refuse "подъём стенда прервался (строка $LINENO)"' ERR

say "убираю прежний стенд, если он был (вместе с томом)"
docker rm -fv "$NAME" >/dev/null 2>&1 || true

say "поднимаю $NAME"
# docker run печатает номер нового контейнера.
docker run -d --name mer-stats --network none \
    -e POSTGRES_PASSWORD=meridian -e POSTGRES_DB=meridian \
    postgres:18 \
    -c shared_preload_libraries=pg_stat_statements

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

say "настройки вывода psql"
# Тот же файл, что у стендов replication и audit (глава 8.4 печатает его
# целиком): середина — настройки вывода из предисловия (рамка без подвала, код
# ошибки), края запоминают и возвращают то, что сказал ключ -q, — иначе теги
# команд печатались бы и при -q. Файл ложится в домашний каталог root: его
# читает docker exec mer-stats psql. Служебные вызовы выше идут с -X и
# работают как прежде; команды шагов и главы — без ключей вывода.
docker exec -i mer-stats sh -c 'cat > /root/.psqlrc' <<'PSQLRC'
\set PSQLRC_QUIET :QUIET
\set QUIET 1
\pset border 2
\pset footer off
\set VERBOSITY verbose
\set QUIET :PSQLRC_QUIET
\unset PSQLRC_QUIET
PSQLRC

say "расширение pg_stat_statements в базе meridian"
# Модуль в памяти сервера копит учёт с первой минуты, а представление
# pg_stat_statements и функции к нему появляются в базе с расширением.
docker exec mer-stats psql -U postgres -d meridian -q \
    -c "CREATE EXTENSION pg_stat_statements"

say "два сценария нагрузки pgbench"
# Лёгкий: частый дешёвый запрос — заказы одного хаба, хаб случайный.
# Тяжёлый: редкий дорогой — сколько разных наборов оборотов моторов во всей
# телеметрии: проход по 12 000 строкам с разбором metrics и сортировкой,
# одна строка ответа. Тяжёлый дороже лёгкого в десятки раз (проба этапа 0:
# в 50 прогонах — от 45 раз), поэтому порядок «по времени» в шаге 02
# не меняется от прогона к прогону.
# Эти тексты запросов не набирают в другом написании ни шаги, ни глава:
# учёт хранит текст того вызова, который завёл запись.
docker exec -i mer-stats bash -c 'cat > /tmp/light.sql' <<'EOF'
\set hub random(1, 9)
SELECT count(*) FROM orders WHERE hub_id = :hub;
EOF
docker exec -i mer-stats bash -c 'cat > /tmp/heavy.sql' <<'EOF'
SELECT count(DISTINCT metrics->'motors_rpm') FROM drone_telemetry;
EOF

say "проверка"
docker exec "$NAME" psql -U postgres -d meridian -c "
SELECT name, setting
FROM pg_settings
WHERE name IN ('shared_preload_libraries', 'compute_query_id', 'pg_stat_statements.track')
ORDER BY name;" -c "
SELECT extversion FROM pg_extension WHERE extname = 'pg_stat_statements';"

echo "стенд учёта запросов готов: контейнер $NAME, порт наружу не открыт; meridian-pg не тронут"

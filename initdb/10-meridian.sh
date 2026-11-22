#!/bin/sh
# Первый запуск контейнера: база meridian и её шаблон meridian_tpl.
# Те же команды, что в шаге 4 предисловия книги, только каталог schema
# не копируется в контейнер, а смонтирован в /tmp/schema (docker-compose.yml).
# Образ выполняет этот файл один раз — пока каталог данных пуст.
set -e

run_psql() {
    psql -v ON_ERROR_STOP=1 --username "${POSTGRES_USER:-postgres}" --no-password --no-psqlrc "$@"
}

run_psql -c "CREATE DATABASE meridian"
run_psql -d meridian -q -f /tmp/schema/001_schema.sql
run_psql -d meridian -q -f /tmp/schema/002_seed.sql
run_psql -d meridian -q -f /tmp/schema/003_streams.sql
run_psql -c "CREATE DATABASE meridian_tpl TEMPLATE meridian"

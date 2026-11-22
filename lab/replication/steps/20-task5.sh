#!/usr/bin/env bash
# Решения 8.4, задача 5: одна таблица hubs выгружается pg_dump -t и
# разворачивается в отдельную базу meridian_hubs. Шаг печатает число хабов
# в источнике и в копии (на стенде их десять: девять «Меридиана» и хаб 99
# раздела 8.4.5), затем статистику планировщика о hubs в копии до ANALYZE
# (ни одной строки: pg_dump 18 без --statistics её не выгружает) и после
# (шесть строк, по одной на колонку).
#
# Хаб 99 шаг ставит сам, как шаг 03 (ON CONFLICT DO NOTHING): без него число
# зависело бы от того, выполнялся ли раздел 8.4.5. Стенд шаг возвращает таким,
# каким его оставляет глава: уборка (её команды печатают решения) удаляет базу
# meridian_hubs и файл выгрузки, хаб 99, которого до шага не было, ловушка EXIT
# убирает (она же убирает базу и файл, если шаг прервали).
set -euo pipefail
export MSYS_NO_PATHCONV=1

on_a() { docker exec mer-a psql -U postgres -d "${2:-meridian}" -X -t -A -c "$1"; }
HAD_99="$(on_a "SELECT count(*) FROM hubs WHERE hub_id = 99")"
restore() {
    if [ "$HAD_99" = 0 ]; then on_a "DELETE FROM hubs WHERE hub_id = 99" >/dev/null 2>&1 || true; fi
    on_a "DROP DATABASE IF EXISTS meridian_hubs" postgres >/dev/null 2>&1 || true
    docker exec mer-a rm -f /tmp/hubs.dump >/dev/null 2>&1 || true
}
trap restore EXIT

docker exec mer-a psql -U postgres -d meridian -X -q -c "
INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (99, 1, 'KZN-NEW', 'Казань', 1200, DATE '2026-08-28')
ON CONFLICT (hub_id) DO NOTHING;"

docker exec mer-a bash -c "
  pg_dump -U postgres -d meridian -Fc -t hubs -f /tmp/hubs.dump &&
  psql -U postgres -q -c 'DROP DATABASE IF EXISTS meridian_hubs' &&
  psql -U postgres -q -c 'CREATE DATABASE meridian_hubs' &&
  pg_restore -U postgres -d meridian_hubs /tmp/hubs.dump" >/dev/null 2>&1
docker exec mer-a psql -U postgres -d meridian -c "
SELECT count(*) AS source_hubs FROM hubs;"
docker exec mer-a psql -U postgres -d meridian_hubs -c "
SELECT count(*) AS restored_hubs FROM hubs;"

docker exec mer-a psql -U postgres -d meridian_hubs -c "
SELECT count(*) AS hubs_stats FROM pg_stats WHERE tablename = 'hubs';"
docker exec mer-a psql -U postgres -d meridian_hubs -q -c "ANALYZE hubs;"
docker exec mer-a psql -U postgres -d meridian_hubs -c "
SELECT count(*) AS hubs_stats FROM pg_stats WHERE tablename = 'hubs';"

docker exec mer-a bash -c "
  psql -U postgres -q -c 'DROP DATABASE IF EXISTS meridian_hubs' &&
  rm -f /tmp/hubs.dump"

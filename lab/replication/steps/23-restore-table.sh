#!/usr/bin/env bash
# Одна таблица из полной выгрузки: pg_restore -t (раздел 8.4.8).
# Из выгрузки всей базы meridian (её делает шаг 08-dump-restore, файл
# /tmp/meridian.dump в mer-a) pg_restore -t hubs разворачивает одну таблицу
# в чистую базу meridian_one. Шаг печатает число строк в hubs (на стенде их
# десять: девять «Меридиана» и хаб 99 раздела 8.4.5), число таблиц в схеме
# public (одна) и индексов у hubs (ни одного): в отличие от pg_dump -t,
# pg_restore -t берёт определение таблицы и строки, но не первичный ключ,
# не уникальность и не индексы.
#
# Непечатная часть делает выгрузку заново той же командой, что шаг 08: так
# число строк не зависит от того, когда и с каким содержимым базы выгрузку
# делали в последний раз. Хаб 99 шаг ставит сам, как 20-task5 (ON CONFLICT
# DO NOTHING): без него число зависело бы от того, выполнялся ли раздел 8.4.5.
#
# Стенд шаг возвращает таким, каким его нашёл: базу meridian_one удаляет
# в начале (печатная команда и сама начинается с DROP DATABASE IF EXISTS),
# уборка (её команды печатает глава, чтобы база не осталась у читателя)
# и ловушка EXIT при любом исходе; хаб 99, которого до шага не было,
# ловушка тоже убирает, а файл выгрузки — если до шага его не было. Файл,
# который был, остаётся свежей выгрузкой, такой же, какую делает шаг 08.
# Имя базы не совпадает ни с meridian_restored (08), ни с meridian_hubs
# (20-task5).
set -euo pipefail
export MSYS_NO_PATHCONV=1

on_a() { docker exec mer-a psql -U postgres -d "${2:-meridian}" -X -t -A -c "$1"; }
HAD_99="$(on_a "SELECT count(*) FROM hubs WHERE hub_id = 99")"
HAD_DUMP="$(docker exec mer-a sh -c 'if [ -f /tmp/meridian.dump ]; then echo 1; else echo 0; fi')"
restore() {
    on_a "DROP DATABASE IF EXISTS meridian_one" postgres >/dev/null 2>&1 || true
    if [ "$HAD_99" = 0 ]; then on_a "DELETE FROM hubs WHERE hub_id = 99" >/dev/null 2>&1 || true; fi
    if [ "$HAD_DUMP" = 0 ]; then docker exec mer-a rm -f /tmp/meridian.dump >/dev/null 2>&1 || true; fi
}
trap restore EXIT
on_a "DROP DATABASE IF EXISTS meridian_one" postgres >/dev/null 2>&1

docker exec mer-a psql -U postgres -d meridian -X -q -c "
INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (99, 1, 'KZN-NEW', 'Казань', 1200, DATE '2026-08-28')
ON CONFLICT (hub_id) DO NOTHING;"
docker exec mer-a pg_dump -U postgres -d meridian -Fc -f /tmp/meridian.dump

docker exec mer-a bash -c "
  psql -U postgres -q -c 'DROP DATABASE IF EXISTS meridian_one' &&
  psql -U postgres -q -c 'CREATE DATABASE meridian_one' &&
  pg_restore -U postgres -d meridian_one -t hubs /tmp/meridian.dump" >/dev/null 2>&1
docker exec mer-a psql -U postgres -d meridian_one -c "
SELECT (SELECT count(*) FROM hubs) AS hubs_rows,
       (SELECT count(*) FROM pg_tables WHERE schemaname = 'public') AS public_tables,
       (SELECT count(*) FROM pg_indexes WHERE tablename = 'hubs') AS hubs_indexes;"

docker exec mer-a psql -U postgres -q -c "DROP DATABASE IF EXISTS meridian_one;"

#!/usr/bin/env bash
# Реплика не принимает запись.
set -uo pipefail
# Отказ и есть вывод шага: код ошибки в его строке даёт VERBOSITY verbose
# из /root/.psqlrc, который кладёт up.sh. Строку LOCATION:, которую psql
# печатает в этом режиме, книга не печатает. psql выходит с кодом 1, шаг — 0.
docker exec mer-b psql -U postgres -d meridian -c "
DELETE FROM hubs WHERE hub_id = 99;"
exit 0

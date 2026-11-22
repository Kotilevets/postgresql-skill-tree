#!/usr/bin/env bash
# Убрать стенд репликации. Контейнер книги meridian-pg не трогается.
# -v: вместе с контейнером уходит его безымянный том с каталогом данных
# (образ объявляет VOLUME /var/lib/postgresql), иначе тома копятся.
# mer-d — временная реплика шагов 11–13; шаг убирает её сам, здесь — на случай,
# если шаг прервали раньше.
set -uo pipefail
docker rm -fv mer-a mer-b mer-c mer-d >/dev/null 2>&1 || true
docker network rm mer-net >/dev/null 2>&1 || true
echo "стенд убран; meridian-pg не тронут"
docker ps --format '{{.Names}}' | sed 's/^/  осталось: /'

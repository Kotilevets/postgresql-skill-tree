#!/usr/bin/env bash
# Убрать стенд аудита. Контейнер книги meridian-pg не трогаем.
set -euo pipefail
docker rm -fv mer-audit >/dev/null 2>&1 || true
echo "стенд аудита убран; meridian-pg не тронут"
echo "  осталось: $(docker ps --format '{{.Names}}' | tr '\n' ' ')"

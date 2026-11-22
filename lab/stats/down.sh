#!/usr/bin/env bash
# Убрать стенд учёта запросов вместе с томом данных. Контейнер книги
# meridian-pg не трогаем.
set -euo pipefail
docker rm -fv mer-stats >/dev/null 2>&1 || true
echo "стенд учёта запросов убран (контейнер mer-stats и его том); meridian-pg не тронут"
echo "  осталось: $(docker ps --format '{{.Names}}' | grep -E '^(mer-|meridian)' | tr '\n' ' ' || true)"

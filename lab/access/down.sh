#!/usr/bin/env bash
# Убрать стенд доступа вместе с томом данных. Контейнер книги meridian-pg
# не трогаем.
set -euo pipefail
docker rm -fv mer-access >/dev/null 2>&1 || true
echo "стенд доступа убран (контейнер mer-access и его том); meridian-pg не тронут"
echo "  осталось: $(docker ps --format '{{.Names}}' | grep -E '^(mer-|meridian)' | tr '\n' ' ' || true)"

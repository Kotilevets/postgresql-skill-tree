#!/usr/bin/env bash
# Убрать стенд пула вместе с томом данных (-v). Контейнер книги meridian-pg не трогаем.
set -euo pipefail
docker rm -fv mer-pool >/dev/null 2>&1 || true
echo "стенд пула убран; meridian-pg не тронут"

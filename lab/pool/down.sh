#!/usr/bin/env bash
# Убрать стенд пула вместе с томом данных (-v). Контейнер книги meridian-pg не трогаем.
set -euo pipefail
. "$(dirname "$0")/../resources.sh"
lab_down pool
echo "стенд пула убран; meridian-pg не тронут"

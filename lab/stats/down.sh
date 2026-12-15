#!/usr/bin/env bash
# Убрать стенд учёта запросов вместе с томом данных. Контейнер книги
# meridian-pg не трогаем.
set -euo pipefail
. "$(dirname "$0")/../resources.sh"
lab_down stats
echo "стенд учёта запросов убран (контейнер mer-stats и его том); meridian-pg не тронут"

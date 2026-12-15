#!/usr/bin/env bash
# Убрать стенд доступа вместе с томом данных. Контейнер книги meridian-pg
# не трогаем.
set -euo pipefail
. "$(dirname "$0")/../resources.sh"
lab_down access
echo "стенд доступа убран (контейнер mer-access и его том); meridian-pg не тронут"

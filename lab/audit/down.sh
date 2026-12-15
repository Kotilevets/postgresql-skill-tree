#!/usr/bin/env bash
# Убрать стенд аудита. Контейнер книги meridian-pg не трогаем.
set -euo pipefail
. "$(dirname "$0")/../resources.sh"
lab_down audit
echo "стенд аудита убран; meridian-pg не тронут"

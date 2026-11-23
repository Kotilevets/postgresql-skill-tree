#!/usr/bin/env bash
# Статистика планировщика в выгрузке (PostgreSQL 18): сколько вызовов её
# восстановления pg_dump кладёт в выгрузку одной таблицы без ключа --statistics
# и с ним. Шаг ничего не создаёт и не меняет: выгрузка идёт в конвейер.
set -euo pipefail
docker exec mer-a bash -c "
  echo -n 'без --statistics: '
  pg_dump -U postgres -d meridian -t hubs | grep -c 'pg_restore_'
  echo 'с --statistics:'
  pg_dump -U postgres -d meridian -t hubs --statistics |
    grep -o 'pg_restore_[a-z]*_stats' | sort | uniq -c"

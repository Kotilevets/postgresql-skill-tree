#!/usr/bin/env bash
# Решения 8.4, задача 8: процесс сводок журнала на mer-a — тот же запрос, что
# решения задают meridian-pg. На mer-a процесс работает с подъёма стенда
# (summarize_wal=on в up.sh): номер процесса есть, позиции ненулевые, сводок
# не одна. Позиции и число сводок растут вместе с журналом, у читателя свои.
# Шаг только читает.
set -euo pipefail
docker exec mer-a psql -U postgres -c "
SELECT summarized_lsn, pending_lsn,
       summarizer_pid IS NULL AS not_running,
       (SELECT count(*) FROM pg_available_wal_summaries()) AS summaries
FROM pg_get_wal_summarizer_state();"

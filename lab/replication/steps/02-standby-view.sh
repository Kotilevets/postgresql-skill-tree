#!/usr/bin/env bash
# Что видит реплика о себе и о том, откуда она получает поток.
set -euo pipefail
docker exec mer-b psql -U postgres -d meridian -c "
SELECT pg_is_in_recovery() AS in_recovery,
       (SELECT status      FROM pg_stat_wal_receiver) AS receiver_status,
       (SELECT sender_host FROM pg_stat_wal_receiver) AS sender_host,
       (SELECT sender_port FROM pg_stat_wal_receiver) AS sender_port;"

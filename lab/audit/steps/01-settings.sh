#!/usr/bin/env bash
# Что включено на стенде.
set -euo pipefail
docker exec mer-audit psql -U postgres -d meridian -c "
SELECT name, setting
FROM pg_settings
WHERE name IN ('shared_preload_libraries', 'pgaudit.log', 'pgaudit.log_relation',
               'pgaudit.log_parameter', 'log_line_prefix')
ORDER BY name;"

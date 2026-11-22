#!/usr/bin/env bash
# Шифрование. Сервер стенда умеет TLS (сертификат и ssl = on — в up.sh).
# Правила: mer_app входит только по шифрованному соединению (hostssl),
# без шифрования — отказ (hostnossl … reject). sslmode=require шифрует,
# но сертификат не проверяет; verify-full проверяет и цепочку (корневой
# сертификат root.crt), и имя сервера — оно должно совпасть с CN сертификата.
set -euo pipefail
. "$(dirname "$0")/../lib/access.sh"

hba_clean
trap hba_clean EXIT

hba_top <<'EOF'
hostssl      all    mer_app    all    scram-sha-256
hostnossl    all    mer_app    all    reject
EOF
reload

# Вход mer_app с верным паролем по строке подключения: печатает её саму,
# затем рамку pg_stat_ssl своего соединения или ошибку psql.
tls_try() {
    echo "-- psql \"$1\""
    docker exec -e PGPASSWORD=app-pass "$NAME" \
        psql "$1" -X --pset border=2 --pset footer=off \
        -c "SELECT current_user, ssl, version FROM pg_stat_ssl WHERE pid = pg_backend_pid();" \
        2>&1 || true
}

echo "-- шифрование на сервере стенда:"
frame "
SELECT name, setting, context
FROM pg_settings
WHERE name = 'ssl';"

tls_try "host=127.0.0.1 dbname=meridian user=mer_app sslmode=disable"
tls_try "host=127.0.0.1 dbname=meridian user=mer_app sslmode=require"
tls_try "host=localhost dbname=meridian user=mer_app sslmode=verify-full sslrootcert=/tmp/root.crt"
tls_try "host=127.0.0.1 dbname=meridian user=mer_app sslmode=verify-full sslrootcert=/tmp/root.crt"

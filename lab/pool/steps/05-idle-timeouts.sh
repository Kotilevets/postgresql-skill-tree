#!/usr/bin/env bash
# Тайм-ауты простоя: сервер сам закрывает сеанс, который молчит дольше
# idle_in_transaction_session_timeout (внутри транзакции, 25P03) или
# idle_session_timeout (вне транзакции, 57P05). Клиент узнаёт об этом только
# следующей командой; в журнале сервера остаётся строка с кодом.
# Параметры ставятся командой SET в самом сеансе (контекст user).
set -euo pipefail
. "$(dirname "$0")/../lib/pool.sh"
stand_reset
trap stand_reset EXIT
MARK=$(log_mark)

# Сеанс mer_app читает команды со стандартного ввода; печатается только то,
# что сервер сказал клиенту при обрыве (поток ошибок psql, первая строка).
# Следующую команду сеанс получает, когда строка об отключении уже в журнале:
# не секундомер, а сам сервер решает, что молчание затянулось, и вывод
# не зависит от того, как быстро запустился docker exec.
silent_session() {
    docker exec -i "$POOL" psql -U mer_app -d meridian -X -q 2>&1 >/dev/null \
        | tr -d '\r' | grep '^FATAL' || true
}

echo "-- mer_app: SET idle_in_transaction_session_timeout = '1s'; BEGIN; SELECT 1; — и молчит внутри транзакции дольше секунды"
echo "-- следующая команда, SELECT 2, получает:"
{
    echo "SET idle_in_transaction_session_timeout = '1s';"
    echo "BEGIN;"
    echo "SELECT 1;"
    log_since "$MARK" '^25P03 ' 1 >/dev/null    # молчать, пока сервер не закроет сеанс
    echo "SELECT 2;"
} | silent_session

echo "-- mer_app: SET idle_session_timeout = '1s'; — и молчит вне транзакции дольше секунды"
echo "-- следующая команда, SELECT 2, получает:"
{
    echo "SET idle_session_timeout = '1s';"
    log_since "$MARK" '^57P05 ' 1 >/dev/null
    echo "SELECT 2;"
} | silent_session

echo "-- журнал сервера за шаг:"
log_since "$MARK" '^(25P03|57P05) ' 2

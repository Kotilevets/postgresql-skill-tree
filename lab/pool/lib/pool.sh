# Общее для шагов стенда пула (lab/pool): шаги подключают этот файл через source.
#
# Сервер mer-pool: восемь мест, два из них — резерв суперпользователя.
# PgBouncer работает в том же контейнере на 127.0.0.1:6432; порт наружу
# не публикуется, всё идёт через docker exec.
#
# Каждый шаг начинает с stand_reset и вызывает его же в trap: держатели мест
# убраны, соединения пула с сервером закрыты. Поэтому шаги не зависят друг
# от друга и от порядка, а после любого из них фоновых сеансов на сервере нет.

export MSYS_NO_PATHCONV=1   # Git Bash иначе переписывает пути вида /etc/... в аргументах docker

POOL=mer-pool
TABLE=(--pset border=2 --pset footer=off)

# Сеанс суперпользователя прямо на сервере (через сокет, мимо пула).
server() { docker exec "$POOL" psql -U postgres -d meridian -X "${TABLE[@]}" "$@"; }

# Клиент через PgBouncer: $1 — роль, $2 — база пула (meridian_session, meridian_tx).
client() {
    local role=$1 db=$2
    shift 2
    docker exec "$POOL" psql -h 127.0.0.1 -p 6432 -U "$role" -d "$db" -X "${TABLE[@]}" "$@"
}

# Консоль администратора PgBouncer (виртуальная база pgbouncer).
console() { docker exec "$POOL" psql -h 127.0.0.1 -p 6432 -U postgres -d pgbouncer -X -q "$@"; }

# Значение настройки PgBouncer: «имя = значение». Берутся только первые две
# колонки SHOW CONFIG — остальные от версии к версии менялись.
pool_setting() {
    console -A -t -c "SHOW CONFIG" | tr -d '\r' | awk -F'|' -v k="$1" '$1 == k {print $1 " = " $2}'
}

# Попытка входа прямо на сервер: печатается только сообщение сервера
# (без префикса libpq с путём сокета). $1 — роль.
try_login() {
    docker exec "$POOL" psql -U "$1" -d meridian -X "${TABLE[@]}" -c "SELECT current_user" 2>&1 \
        | sed -E 's/^psql: error: .* failed: //' || true
}

# PgBouncer запущен? Если контейнер перезапускали, процесса пула нет —
# поднимаем его заново с тем же файлом настроек.
pool_start() {
    console -c "SHOW VERSION" >/dev/null 2>&1 && return 0
    docker exec -u postgres -d "$POOL" pgbouncer /etc/pgbouncer/pgbouncer.ini >/dev/null
    for _ in $(seq 1 50); do
        console -c "SHOW VERSION" >/dev/null 2>&1 && return 0
        sleep 0.2
    done
    echo "PgBouncer на $POOL не отвечает" >&2
    return 1
}

# Число клиентских процессов сервера, выполняющих запрос по сокету: так
# держатели мест считаются без лишнего соединения, которого может не быть.
running_local() {
    docker exec "$POOL" pgrep -fc '^postgres: [a-z_]+ meridian \[local\] SELECT' | tr -d '\r' || true
}

wait_running() {   # $1 — сколько должно быть
    for _ in $(seq 1 100); do
        [ "$(running_local)" = "$1" ] && return 0
        sleep 0.1
    done
    echo "держателей мест не $1, а $(running_local)" >&2
    return 1
}

# Держатель места: фоновый сеанс роли $1, занятый pg_sleep. Сервер проверяет
# связь с клиентом каждые 100 мс, поэтому, когда клиент psql убит, сеанс
# закрывается сам и место освобождается без нового соединения.
hold() {
    docker exec -d -e PGOPTIONS='-c client_connection_check_interval=100ms' "$POOL" \
        psql -U "$1" -X "dbname=meridian application_name=mer_hold" -c "SELECT pg_sleep(600)" >/dev/null
}

drop_holders() {
    docker exec "$POOL" pkill -f 'application_name=mer_hold' >/dev/null 2>&1 || true
    wait_running 0 || true
    server -q -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity
                  WHERE application_name = 'mer_hold'" >/dev/null 2>&1 || true
}

# Закрыть все соединения пула с сервером: KILL рвёт их сразу, RESUME снова
# пускает клиентов. Затем ждём, пока сервер их не увидит.
pool_reset() {
    pool_start
    console -c "KILL meridian_session" -c "RESUME meridian_session" \
            -c "KILL meridian_tx" -c "RESUME meridian_tx" >/dev/null
    for _ in $(seq 1 50); do
        [ "$(server -A -t -c "SELECT count(*) FROM pg_stat_activity
                              WHERE backend_type = 'client backend' AND pid <> pg_backend_pid()" | tr -d '\r')" = 0 ] && return 0
        sleep 0.1
    done
    echo "на $POOL остались чужие сеансы" >&2
    return 1
}

stand_reset() {
    drop_holders
    pool_reset
}

# Журнал сервера: отметка — число строк сейчас; log_since печатает строки,
# появившиеся после отметки $1 и подходящие под $2, дождавшись, пока их
# станет $3 (журнал docker приходит с задержкой).
log_mark() { docker logs "$POOL" 2>&1 | wc -l | tr -d ' \r'; }

log_since() {
    local mark=$1 pattern=$2 want=$3 got=""
    for _ in $(seq 1 50); do
        got=$(docker logs "$POOL" 2>&1 | tail -n +$((mark + 1)) | tr -d '\r' | grep -E "$pattern" || true)
        [ "$(printf '%s' "$got" | grep -c .)" -ge "$want" ] && break
        sleep 0.1
    done
    printf '%s\n' "$got"
}

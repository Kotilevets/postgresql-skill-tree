# Общее для шагов стенда access (узел 9.0): контейнер, файл правил
# pg_hba.conf и журнал сервера. Шаг подключает его строкой
#
#   . "$(dirname "$0")/../lib/access.sh"
#
# Каждый шаг начинает с чистого файла правил (копию снял up.sh в
# /tmp/pg_hba.orig) и возвращает его с перечитыванием при выходе — так шаги
# не зависят ни друг от друга, ни от порядка, ни от прерванного прогона.
#
# Git Bash под Windows превращает аргументы вида /tmp/... в пути Windows;
# docker exec нужны пути контейнера как есть.
export MSYS_NO_PATHCONV=1

NAME=mer-access
ORIG=/tmp/pg_hba.orig

# Команда суперпользователя внутри контейнера: через сокет, правило local trust.
admin() {
    docker exec "$NAME" psql -U postgres -d meridian -X -q "$@"
}

# Запрос рамкой, как печатает книга.
frame() {
    admin --pset border=2 --pset footer=off -c "$1"
}

HBA="$(admin -t -A -c 'SHOW hba_file' | tr -d '\r')"

# Журнал сервера. Шаг читает только строки, появившиеся после своей отметки.
log_mark() {
    docker logs "$NAME" 2>&1 | wc -l | tr -d ' \r'
}

log_since() {
    docker logs "$NAME" 2>&1 | tail -n +$(($1 + 1)) | tr -d '\r'
}

# Дождаться в журнале строки по образцу: docker отдаёт журнал не мгновенно.
wait_log() {   # отметка образец
    local i out
    for i in $(seq 1 50); do
        out="$(log_since "$1")"
        if grep -Eq -- "$2" <<<"$out"; then
            return 0
        fi
        sleep 0.2
    done
    echo "!! в журнале сервера нет строки по образцу: $2"
}

# Строки журнала после отметки по образцу — вместе со строками-продолжениями
# (сервер начинает их табуляцией; она печатается пробелами).
log_show() {   # отметка образец
    log_since "$1" \
      | awk -v re="$2" '/^\t/ { if (keep) print; next } { keep = ($0 ~ re); if (keep) print }' \
      | expand
}

# Перечитать файл правил и дождаться, пока сервер это сделает: новое
# соединение раньше перечитывания судилось бы прежними правилами.
reload() {
    local mark
    mark="$(log_mark)"
    admin -t -A -c 'SELECT pg_reload_conf()' >/dev/null
    wait_log "$mark" 'received SIGHUP'
}

# Чистый файл правил — тот, что был после подъёма стенда.
hba_clean() {
    docker exec "$NAME" cp "$ORIG" "$HBA"
    reload
}

# Строки со стандартного ввода — в начало чистого файла правил.
hba_top() {
    docker exec -i "$NAME" bash -c "grep -v '^# [<>][<>][<>] ' | cat - $ORIG > $HBA"
}

# Вход по TCP на 127.0.0.1: роль, пароль, база (по умолчанию meridian).
# Печатает «вошёл как …» или ошибку psql.
#
# sslmode=disable: сервер стенда умеет TLS (его включил up.sh), а psql
# по умолчанию (sslmode=prefer) после отказа по шифрованному соединению
# пробует ещё раз без шифрования — и каждый отказ печатался бы дважды,
# и в журнале тоже. Шифрование разбирает шаг 07.
login() {   # роль пароль [база]
    docker exec -e PGPASSWORD="$2" "$NAME" \
        psql "host=127.0.0.1 dbname=${3:-meridian} user=$1 sslmode=disable" \
        -X -t -A -c "SELECT 'вошёл как ' || current_user" 2>&1 || true
}

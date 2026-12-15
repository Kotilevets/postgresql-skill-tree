#!/usr/bin/env bash
# Стенд пула соединений для узла 8.6.
#
# Исчерпание мест (53300) на книжном сервере не воспроизвести: там сто мест,
# и пришлось бы занять почти все. Здесь отдельный контейнер mer-pool, у
# которого мест восемь, а два из них — резерв суперпользователя. В том же
# контейнере работает PgBouncer с двумя базами пула: сессионный режим и
# транзакционный. PgBouncer ставится из репозитория PGDG при каждом подъёме
# стенда — нужен доступ в сеть; без сети скрипт честно отказывает и стенд
# не остаётся наполовину поднятым.
#
# Порты наружу не публикуются: всё идёт через docker exec. Контейнер книги
# meridian-pg скрипт не трогает.
#
#   bash lab/pool/up.sh      поднять стенд с нуля
#   bash lab/pool/down.sh    убрать вместе с томом
set -euo pipefail
export MSYS_NO_PATHCONV=1   # Git Bash иначе переписывает пути вида /etc/... в аргументах docker

NAME=mer-pool
IMAGE=postgres:18
# Версия закреплена: выводы шагов не должны меняться от обновлений PGDG.
PGBOUNCER_VERSION=1.26.0-4.pgdg13+1

say() { printf '\n== %s\n' "$1"; }
. "$(dirname "$0")/../resources.sh"
lab_begin pool
refuse() {
  echo "$1"
  echo "стенд пула не поднят; meridian-pg не тронут"
  exit 1
}
# Любой другой сбой подъёма тоже убирает контейнер: наполовину поднятый
# стенд выглядел бы рабочим, и шаги пошли бы на нём.
trap 'refuse "подъём стенда прервался (строка $LINENO)"' ERR

say "сервер $NAME: восемь мест, два из них — резерв суперпользователя"
lab_container "$NAME" -e POSTGRES_PASSWORD=meridian -e POSTGRES_DB=meridian \
  "$IMAGE" -c max_connections=8 -c superuser_reserved_connections=2 \
  -c "log_line_prefix=%e " >/dev/null

# Готовность — по TCP: при первом запуске образ поднимает временный сервер
# только на сокете, и он отвечает раньше настоящего.
for _ in $(seq 1 60); do
  docker exec "$NAME" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1 && break
  sleep 1
done
docker exec "$NAME" psql -U postgres -h 127.0.0.1 -X -q -c 'SELECT 1' >/dev/null 2>&1 \
  || refuse "сервер $NAME не ответил за минуту"

say "роли: mer_app — приложение, mer_limited — с пределом соединений 0"
docker exec "$NAME" psql -U postgres -d meridian -X -q \
  -c "CREATE ROLE mer_app LOGIN" \
  -c "CREATE ROLE mer_limited LOGIN CONNECTION LIMIT 0"

say "ставлю PgBouncer $PGBOUNCER_VERSION из PGDG (нужна сеть)"
# Версии pgbouncer, которые сейчас предлагает PGDG. Без сети apt-get update
# не падает, а только предупреждает, поэтому успех узнаётся по списку версий;
# три попытки — на случай, когда зеркало отвечает не с первого раза.
offered() {
  docker exec "$NAME" bash -c "apt-cache madison pgbouncer 2>/dev/null | awk '/pgdg/ {print \$3}'" \
    | tr -d '\r' | tr '\n' ' ' || true
}
OFFERED=""
for _ in 1 2 3; do
  docker exec "$NAME" bash -c "apt-get update -qq" >/dev/null 2>&1 || true
  OFFERED="$(offered)"
  [ -n "${OFFERED// /}" ] && break
  sleep 3
done
[ -n "${OFFERED// /}" ] \
  || refuse "не удалось получить список пакетов PGDG: нужен доступ в сеть (apt.postgresql.org)"
case " $OFFERED " in
  *" $PGBOUNCER_VERSION "*) ;;
  *) refuse "в PGDG нет pgbouncer $PGBOUNCER_VERSION, есть: $OFFERED— поправьте PGBOUNCER_VERSION в up.sh и сверьте шаги заново" ;;
esac
docker exec "$NAME" bash -c \
  "DEBIAN_FRONTEND=noninteractive apt-get install -y -qq pgbouncer=$PGBOUNCER_VERSION" >/dev/null 2>&1 \
  || refuse "не удалось скачать PgBouncer $PGBOUNCER_VERSION: сеть оборвалась во время установки"

say "PgBouncer: две базы пула — сессионный и транзакционный режим"
docker exec -i "$NAME" bash -c 'cat > /etc/pgbouncer/pgbouncer.ini' <<'INI'
[databases]
; две базы пула ведут в одну базу сервера, режимы у них разные
meridian_session = host=127.0.0.1 port=5432 dbname=meridian pool_mode=session
meridian_tx      = host=127.0.0.1 port=5432 dbname=meridian pool_mode=transaction

[pgbouncer]
listen_addr       = 127.0.0.1
listen_port       = 6432
; вход без пароля — только потому, что пул и сервер в одном учебном контейнере
auth_type         = trust
auth_file         = /etc/pgbouncer/userlist.txt
admin_users       = postgres
; одно соединение с сервером на пару «база пула, роль»
default_pool_size = 1
logfile           = /var/run/postgresql/pgbouncer.log
INI

# При auth_type = trust пароли не проверяются, но роль обязана быть в списке.
docker exec -i mer-pool bash -c 'cat > /etc/pgbouncer/userlist.txt' <<'USERS'
"postgres" ""
"mer_app" ""
USERS

say "запускаю PgBouncer (порт 6432 внутри контейнера)"
# PgBouncer не работает от root: запуск от имени postgres.
docker exec -u postgres -d "$NAME" sh -c \
  'exec pgbouncer /etc/pgbouncer/pgbouncer.ini >/tmp/pgbouncer-start.log 2>&1'
ready=
for _ in $(seq 1 50); do
  if docker exec "$NAME" psql -h 127.0.0.1 -p 6432 -U postgres -d pgbouncer -X -q \
    -c 'SHOW VERSION' >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 0.2
done
if [ -z "$ready" ]; then
  docker exec "$NAME" tail -n 10 /tmp/pgbouncer-start.log >&2 || true
  refuse "PgBouncer не подтвердил готовность"
fi

say "проверка: клиент mer_app через пул"
docker exec "$NAME" psql -h 127.0.0.1 -p 6432 -U mer_app -d meridian_tx -X \
  --pset border=2 --pset footer=off -c "
SELECT current_user,
       current_database(),
       current_setting('max_connections') AS max_connections,
       current_setting('superuser_reserved_connections') AS reserved;" \
  || refuse "PgBouncer не отвечает"

# Соединение, которое пул открыл для проверки, закрываем: шаги начинают
# с сервера, на котором нет ничьих сеансов.
docker exec "$NAME" psql -h 127.0.0.1 -p 6432 -U postgres -d pgbouncer -X -q \
  -c "KILL meridian_tx" -c "RESUME meridian_tx" >/dev/null

echo "стенд пула готов: контейнер $NAME, PgBouncer внутри на 6432, порты наружу не открыты; meridian-pg не тронут"
trap - EXIT

#!/usr/bin/env bash
# Реплику останавливают и запускают не контейнером, а сервером внутри него
# (конец раздела 8.4.3): контейнер mer-b держит пустую команду sleep infinity,
# а сервер up.sh поднял отдельным процессом. pg_ctl stop останавливает его
# штатно, вторая команда запускает тем же способом и с теми же ключами, что
# up.sh. После запуска шаг ждёт, пока первичный mer-a снова увидит mer_b
# в состоянии streaming, и печатает обе реплики.
#
# Вывод pg_ctl в шаг не идёт: пока сервер останавливается, pg_ctl печатает по
# точке в секунду, и их число меняется от запуска к запуску. Шаг сам и есть
# возврат стенда: он кончается запущенной репликой. Если прежний запуск
# прервали между остановом и запуском, сервер mer-b начинает шаг остановленным:
# тогда шаг сперва запускает его, чтобы останову было что останавливать,
# а ловушка EXIT запускает его при любом исходе.
set -euo pipefail
export MSYS_NO_PATHCONV=1

DATA=/var/lib/postgresql/standby
running() { docker exec -u postgres mer-b pg_ctl -D "$DATA" status >/dev/null 2>&1; }
start_b() {
    docker exec -u postgres -d mer-b bash -c "
    postgres -D $DATA -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
}
# Сервер, который ещё не создал файл postmaster.pid, pg_ctl status видит
# остановленным, поэтому после запуска — пауза перед новой проверкой.
ensure_b() {
    running && return 0
    start_b
    for _ in $(seq 1 50); do running && return 0; sleep 0.2; done
    return 1
}
trap ensure_b EXIT
ensure_b

# Номер процесса, который отдаёт поток mer_b сейчас: после перезапуска поток
# отдаёт уже другой процесс, и ждать надо именно его, а не строку старого,
# который ещё не заметил разрыва.
old="$(docker exec mer-a psql -U postgres -X -t -A -c \
        "SELECT coalesce(string_agg(pid::text, ','), '') FROM pg_stat_replication WHERE application_name = 'mer_b'")"

{
docker exec -u postgres mer-b pg_ctl -D /var/lib/postgresql/standby stop
docker exec -u postgres -d mer-b bash -c "
    postgres -D /var/lib/postgresql/standby -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
} >/dev/null

streaming=""
for _ in $(seq 1 120); do
    n="$(docker exec mer-a psql -U postgres -X -t -A -c \
          "SELECT count(*) FROM pg_stat_replication
           WHERE application_name = 'mer_b' AND state = 'streaming'
             AND pid::text <> ALL (string_to_array('$old', ','))")"
    if [ "$n" = "1" ]; then streaming=1; break; fi
    sleep 0.5
done
[ -n "$streaming" ] || { echo "mer_b не вернулась в streaming за 60 с"; exit 1; }

# Синхронность реплик (sync_state) зависит от того, какие шаги шли раньше
# (06-sync делает mer_c синхронной, 01-topology возвращает обе асинхронными),
# поэтому шаг печатает только имя и состояние потока. Временная реплика mer-d
# шагов 11–13 сюда не относится.
docker exec mer-a psql -U postgres -d meridian -X --pset border=2 --pset footer=off -c "
SELECT application_name, state
FROM pg_stat_replication
WHERE application_name IN ('mer_b', 'mer_c')
ORDER BY application_name;"

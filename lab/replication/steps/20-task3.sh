#!/usr/bin/env bash
# Решения 8.4, задача 3: реплика mer-b подключается к слоту slot_reserve.
# Шаг печатает список слотов дважды — шагом 05-slots, как его запускает
# читатель: до подключения (active f, never_used t) и после перезапуска
# реплики с primary_slot_name (active t, never_used f).
#
# Вывод pg_ctl в шаг не идёт (по точке в секунду, как в шаге 18), поэтому кусок
# attach выполняется молча.
#
# Стенд шаг возвращает таким, каким нашёл. Отвязка (её команды печатают решения)
# убирает primary_slot_name из postgresql.auto.conf реплики, перечитывает её
# настройки и удаляет слот: restart_lsn слота, к которому раз подключались,
# не пустеет, и шаг 05-slots печатал бы t/f наоборот (а задача 7 решений
# опирается на never_used = t). Если слот был до шага, ловушка EXIT заводит
# его заново, неиспользованным, — как шаг 05. Та же отвязка идёт и в начале,
# если прежний запуск прервали.
set -euo pipefail
export MSYS_NO_PATHCONV=1

HERE="$(cd "$(dirname "${0//\\//}")" && pwd)"
DATA=/var/lib/postgresql/standby
CONF=$DATA/postgresql.auto.conf
running() { docker exec -u postgres mer-b pg_ctl -D "$DATA" status >/dev/null 2>&1; }
start_b() {
    docker exec -u postgres -d mer-b bash -c "
    postgres -D $DATA -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
}
ensure_b() {
    running && return 0
    start_b
    for _ in $(seq 1 50); do running && return 0; sleep 0.2; done
    return 1
}
on_a() { docker exec mer-a psql -U postgres -d meridian -X -t -A -c "$1"; }
wait_a() {  # $1 — запрос, $2 — ожидаемый ответ, $3 — что ждём (до 60 с)
    for _ in $(seq 1 300); do
        [ "$(on_a "$1" 2>/dev/null || true)" = "$2" ] && return 0
        sleep 0.2
    done
    echo "не дождались: $3"
    exit 1
}
SLOT="SELECT coalesce(string_agg(active::text || ',' || (restart_lsn IS NULL)::text, ';'), 'none')
      FROM pg_replication_slots WHERE slot_name = 'slot_reserve'"
# Отвязать mer-b от слота и удалить слот, если они остались (молча).
detach_quiet() {
    ensure_b
    if docker exec -u postgres mer-b grep -q '^primary_slot_name' "$CONF"; then
        docker exec -u postgres mer-b sed -i '/^primary_slot_name/d' "$CONF"
        docker exec mer-b psql -U postgres -X -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
    fi
    if [ "$(on_a "$SLOT")" != none ]; then
        wait_a "SELECT count(*) FROM pg_replication_slots WHERE slot_name = 'slot_reserve' AND active" 0 \
            "слот slot_reserve освободился"
        on_a "SELECT pg_drop_replication_slot('slot_reserve')" >/dev/null
    fi
}
HAD_SLOT=no
finish() {
    detach_quiet >/dev/null 2>&1 || true
    if [ "$HAD_SLOT" = yes ]; then bash "$HERE/05-slots.sh" >/dev/null 2>&1 || true; fi
}

[ "$(on_a "$SLOT")" != none ] && HAD_SLOT=yes
trap finish EXIT
detach_quiet

bash "$HERE/05-slots.sh"

{
docker exec -u postgres mer-b bash -c "
    echo \"primary_slot_name = 'slot_reserve'\" >> /var/lib/postgresql/standby/postgresql.auto.conf"
docker exec -u postgres mer-b pg_ctl -D /var/lib/postgresql/standby stop
docker exec -u postgres -d mer-b bash -c "
    postgres -D /var/lib/postgresql/standby -c port=5432 -c shared_buffers=32MB \
             -c max_connections=30 -c hot_standby=on > /tmp/standby.log 2>&1"
} >/dev/null

wait_a "$SLOT" "true,false" "mer-b подключилась к слоту"

bash "$HERE/05-slots.sh"

docker exec -u postgres mer-b sed -i "/^primary_slot_name/d" /var/lib/postgresql/standby/postgresql.auto.conf
docker exec mer-b psql -U postgres -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
sleep 2
docker exec mer-a psql -U postgres -q -c "SELECT pg_drop_replication_slot('slot_reserve');" >/dev/null

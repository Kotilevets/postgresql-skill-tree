#!/usr/bin/env bash
# Отставание реплики, измеренное на первичном сервере (раздел 8.4.7).
# Реплика mer-c ставит проигрывание журнала на паузу, mer-a записывает хаб 95:
# журнал до mer-c доходит, а проиграть его она не может. pg_stat_replication
# на mer-a показывает отставание двумя числами: на сколько байт проигранное
# отстало от отправленного (behind_bytes > 0) и сколько времени прошло с тех
# пор, как первичный сервер записал то, что реплика ещё не проиграла
# (replay_lag; пока пауза стоит, он растёт). Пауза снимается — mer-c догоняет,
# и та же строка показывает 0 байт.
#
# Непостоянны число байт и время: у вас значения будут свои (у первой строки
# они ненулевые, у второй байт — ноль).
# replay_lag первичный сервер пересчитывает только по отчётам реплики. Пока
# она не сообщила, что записала вставку, колонка может быть пуста; первый отчёт
# приходит сразу после вставки, и в нём доли миллисекунды. Следующий реплика
# шлёт через wal_receiver_status_interval (10 с), и лишь в нём видно, что
# отставание во времени растёт. Поэтому перед печатью шаг ждёт ненулевого
# отставания в байтах, write_lsn = sent_lsn и replay_lag больше секунды —
# около 10 с. У догнавшей реплики сервер секунд через десять забывает
# replay_lag (NULL), и колонка была бы то пустой, то нет, — вторая строка
# печатается без него.
#
# sync_state зависит от того, какие шаги шли раньше (06-sync делает mer_c
# синхронной), поэтому шаг, как 01-topology, сперва возвращает обе реплики
# к асинхронному умолчанию.
#
# Паузу и хаб 95 шаг убирает за собой: ловушка EXIT снимает паузу и удаляет
# хаб при любом исходе. Синхронность он не возвращает: как и 01-topology,
# шаг оставляет обе реплики асинхронными, а синхронной mer_c снова делает
# 06-sync — каждый шаг ставит нужную ему настройку сам. Если прежний запуск
# прервали, начало шага снимает паузу и удаляет хаб так же: без этого вставка
# ON CONFLICT DO NOTHING ничего бы не записала, и отставать было бы нечему.
set -euo pipefail
export MSYS_NO_PATHCONV=1

resume_c() {
    docker exec mer-c psql -U postgres -X -t -A -q -c "SELECT pg_wal_replay_resume();" >/dev/null
}
drop_hub() {
    docker exec mer-a psql -U postgres -d meridian -X -q -c "DELETE FROM hubs WHERE hub_id = 95;"
}
cleanup() { resume_c >/dev/null 2>&1 || true; drop_hub >/dev/null 2>&1 || true; }
trap cleanup EXIT

# Ждать, пока запрос на mer-a не вернёт ожидаемое (до 30 с).
wait_a() {  # $1 — запрос, $2 — ожидаемый ответ, $3 — что ждём (для сообщения)
    for _ in $(seq 1 150); do
        [ "$(docker exec mer-a psql -U postgres -X -t -A -c "$1")" = "$2" ] && return 0
        sleep 0.2
    done
    echo "не дождались: $3"
    exit 1
}
BEHIND="SELECT pg_wal_lsn_diff(sent_lsn, replay_lsn) > 0 FROM pg_stat_replication WHERE application_name = 'mer_c'"
# Реплика записала всё отправленное, проиграть не может и отчиталась не только
# сразу после вставки, но и следующим плановым отчётом: только тогда replay_lag
# показывает время, а не задержку сети.
LAGGING="SELECT pg_wal_lsn_diff(sent_lsn, replay_lsn) > 0 AND write_lsn = sent_lsn
                AND replay_lag > interval '1 second'
         FROM pg_stat_replication WHERE application_name = 'mer_c'"

resume_c
drop_hub
docker exec mer-a psql -U postgres -X -q -c "ALTER SYSTEM SET synchronous_standby_names = '';"
docker exec mer-a psql -U postgres -X -t -A -q -c "SELECT pg_reload_conf();" >/dev/null
wait_a "SELECT sync_state FROM pg_stat_replication WHERE application_name = 'mer_c'" async \
    "mer_c асинхронная"
wait_a "$BEHIND" f "mer_c догнала первичный перед опытом"

docker exec mer-c psql -U postgres -t -A -q -c "SELECT pg_wal_replay_pause();" >/dev/null
docker exec mer-a psql -U postgres -d meridian -q -c "
INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (95, 1, 'KZN-LAG', 'Казань', 500, DATE '2026-08-28')
ON CONFLICT (hub_id) DO NOTHING;"
wait_a "$LAGGING" t "журнал вставки дошёл до mer-c, проигрывание стоит, replay_lag больше секунды"

docker exec mer-a psql -U postgres -d meridian -c "
SELECT application_name, state, sync_state,
       pg_wal_lsn_diff(sent_lsn, replay_lsn) AS behind_bytes,
       replay_lag
FROM pg_stat_replication
WHERE application_name = 'mer_c';"

docker exec mer-c psql -U postgres -t -A -q -c "SELECT pg_wal_replay_resume();" >/dev/null
wait_a "$BEHIND" f "mer_c догнала первичный после паузы"

docker exec mer-a psql -U postgres -d meridian -X --pset border=2 --pset footer=off -c "
SELECT application_name, state, sync_state,
       pg_wal_lsn_diff(sent_lsn, replay_lsn) AS behind_bytes
FROM pg_stat_replication
WHERE application_name = 'mer_c';"

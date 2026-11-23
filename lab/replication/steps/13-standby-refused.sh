#!/usr/bin/env bash
# Два отказа при настройке реплики.
#
# (а) Нет строки pg_hba.conf для соединения репликации. На mer-a такая строка
#     есть только у роли replicator (up.sh, «host replication replicator all …»),
#     поэтому копия от имени postgres с другого сервера стенда (mer-b) получает
#     отказ ещё до проверки пароля. Адреса сети Docker в выводе скрыты.
# (б) Реплика с пределом соединений меньше, чем у первичного (10 при 30):
#     сервер на копии не запускается. Копию снимает временный mer-d, который
#     убирается при любом исходе (trap); журнал — его собственный, новый.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1

cleanup() { docker rm -fv mer-d >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

echo "-- (а) копия по соединению репликации от имени postgres, с mer-b:"
docker exec -u postgres mer-b bash -c '
  rm -rf /tmp/mer-refused
  pg_basebackup -h mer-a -U postgres -w -D /tmp/mer-refused -c fast 2>&1
  rm -rf /tmp/mer-refused' 2>&1 |
  sed -E 's/\([0-9a-f.:]+\)/(<адрес>)/g; s/host "[0-9a-f.:]+"/host "<адрес>"/g' || true

echo "-- (б) реплика с max_connections = 10, у первичного 30:"
docker run -d --name mer-d --network mer-net -e PGPASSWORD=replica \
  --entrypoint sleep postgres:18 infinity >/dev/null
docker exec -u postgres mer-d bash -c '
  pg_basebackup -h mer-a -U replicator -D /var/lib/postgresql/standby -Fp -Xs -R -c fast'
docker exec -u postgres mer-d bash -c '
  timeout 60 postgres -D /var/lib/postgresql/standby -c cluster_name=mer_d \
    -c max_connections=10 -c log_line_prefix= > /tmp/standby.log 2>&1 || true
  grep -E "^(FATAL|DETAIL|HINT):" /tmp/standby.log'

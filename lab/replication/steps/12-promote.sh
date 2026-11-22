#!/usr/bin/env bash
# Повышение реплики. Его показывают не на mer-b или mer-c, а на одноразовой
# реплике mer-d: повышение необратимо, и после него стенд пришлось бы
# пересобирать. mer-d строится молча так же, как в шаге 11, повышается
# функцией pg_promote() и принимает запись; потом контейнер убирается (trap).
#
# Сеансы идут с synchronous_commit=local: копия унаследовала от mer-a его
# postgresql.auto.conf, а в нём после шага 06 стоит synchronous_standby_names =
# 'mer_c'. Повышенная mer-d ждала бы подтверждения от реплики, которой у неё нет,
# и запись повисла бы.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1

cleanup() { docker rm -fv mer-d >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

docker run -d --name mer-d --network mer-net -e PGPASSWORD=replica \
  --entrypoint sleep postgres:18 infinity >/dev/null
docker exec -u postgres mer-d bash -c '
  pg_basebackup -h mer-a -U replicator -D /var/lib/postgresql/standby -Fp -Xs -R -c fast'
docker exec -u postgres -d mer-d bash -c '
  exec > /tmp/standby.log 2>&1
  postgres -D /var/lib/postgresql/standby -c cluster_name=mer_d'

# Готова, когда принимает соединения и ещё восстанавливается.
for _ in $(seq 1 60); do
  r="$(docker exec -u postgres mer-d psql -d meridian -X -t -A \
        -c 'SELECT pg_is_in_recovery()' 2>/dev/null || true)"
  [ "$r" = "t" ] && break
  sleep 0.5
done

# -e: psql печатает каждую команду перед её ответом.
docker exec -u postgres -e PGOPTIONS='-c synchronous_commit=local' mer-d \
  psql -d meridian -X -e --pset border=2 --pset footer=off \
  -c "SELECT pg_is_in_recovery() AS in_recovery;" \
  -c "SELECT pg_promote();" \
  -c "SELECT pg_is_in_recovery() AS in_recovery;" \
  -c "INSERT INTO hubs (hub_id, parent_hub_id, code, city, capacity_units, opened_at)
VALUES (98, 1, 'PROMOTED', 'Казань', 100, DATE '2026-08-28')
ON CONFLICT (hub_id) DO NOTHING;"

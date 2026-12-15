#!/usr/bin/env bash
# Проверка базы «Меридиан» после первого запуска. Из корня репозитория:
#
#   docker compose up -d
#   bash scripts/db_smoke.sh
#
# Скрипт ждёт, пока закончится первая загрузка, и сверяет: сервер —
# PostgreSQL 18, есть базы meridian и meridian_tpl, число строк каждой таблицы
# базы meridian — как в scripts/db_expected.txt.
#
# Имя и проект определяет Compose, включая настройки из .env.
# Сколько секунд ждать загрузки — DB_SMOKE_WAIT
# (по умолчанию 300).
set -euo pipefail
# Git Bash в Windows не должен переписывать аргументы docker в пути Windows.
export MSYS_NO_PATHCONV=1

container="$(docker compose ps -q meridian | tr -d '\r')"
if [[ -z "$container" || "$container" == *$'\n'* ]]; then
    echo "ожидался один работающий контейнер сервиса meridian" >&2
    exit 1
fi
wait_s="${DB_SMOKE_WAIT:-300}"
here="$(cd "$(dirname "$0")" && pwd)"
expected="$here/db_expected.txt"

q() {
    docker exec "$container" psql -U postgres -X -A -t -q -v ON_ERROR_STOP=1 "$@" | tr -d '\r'
}

if [ ! -f "$expected" ]; then
    echo "нет файла $expected" >&2
    exit 1
fi

# Загрузка закончена, когда журнал контейнера сообщил о её конце (или о том,
# что база уже загружена раньше) и сервер отвечает на запрос к шаблону
# meridian_tpl — его загрузка создаёт последним.
deadline=$((SECONDS + wait_s))
while :; do
    logs="$(docker logs "$container" 2>&1 || true)"
    case "$logs" in
        *"init process complete"*|*"Skipping initialization"*)
            if q -d meridian_tpl -c "SELECT 1" >/dev/null 2>&1; then
                break
            fi
            ;;
    esac
    if [ "$SECONDS" -ge "$deadline" ]; then
        echo "база не готова за ${wait_s} с; журнал: docker logs $container" >&2
        exit 1
    fi
    sleep 2
done

version="$(q -d meridian -c "SHOW server_version_num")"
if [ "$((version / 10000))" -ne 18 ]; then
    echo "сервер не PostgreSQL 18: server_version_num = $version" >&2
    exit 1
fi
echo "сервер: $(q -d meridian -c "SHOW server_version")"

bad=0
tables=0
rows=0
while read -r table want rest; do
    case "$table" in
        ''|'#'*) continue ;;
    esac
    if ! [[ "$table" =~ ^[a-z_][a-z0-9_]*$ && "$want" =~ ^[0-9]+$ && -z "$rest" ]]; then
        echo "строка db_expected.txt не разобрана: $table $want $rest" >&2
        bad=1
        continue
    fi
    got="$(q -d meridian -c "SELECT count(*) FROM public.$table")"
    tables=$((tables + 1))
    rows=$((rows + got))
    if [ "$got" = "$want" ]; then
        printf '%-20s %8s\n' "$table" "$got"
    else
        printf '%-20s %8s  ждали %s\n' "$table" "$got" "$want"
        bad=1
    fi
done < <(tr -d '\r' < "$expected")

# Таблицы базы, которых нет в файле, — тоже расхождение.
listed="$(tr -d '\r' < "$expected" | awk '$1 !~ /^#/ && NF {print $1}' | sort)"
actual="$(q -d meridian -c "SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY 1" | sort)"
if [ "$listed" != "$actual" ]; then
    echo "список таблиц базы meridian не совпал с db_expected.txt" >&2
    bad=1
fi

if [ "$bad" -ne 0 ]; then
    echo "база не совпала с ожидаемой" >&2
    exit 1
fi
echo "база в порядке: таблиц $tables, строк $rows"

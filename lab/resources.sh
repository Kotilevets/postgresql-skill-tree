#!/usr/bin/env bash
# Общие правила для up.sh, down.sh и опытов с временной репликой.
# Имена те же, что в книге. Метка различает стенды и копии репозитория.
export MSYS_NO_PATHCONV=1

lab_init() {
    local digest
    LAB_KIND=$1
    case "$LAB_KIND" in
        replication) LAB_NAMES=(mer-a mer-b mer-c mer-d mer-net) ;;
        access|audit|stats|pool) LAB_NAMES=("mer-$LAB_KIND") ;;
        *) echo "Неизвестный стенд $LAB_KIND" >&2; return 1 ;;
    esac
    LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
    if command -v sha256sum >/dev/null; then
        digest="$(printf '%s' "$LAB_ROOT" | sha256sum)"
    else
        digest="$(printf '%s' "$LAB_ROOT" | shasum -a 256)"
    fi
    LAB_OWNER="$LAB_KIND-${digest%% *}"
    LAB_LABEL="org.meridian.skill-tree.lab=$LAB_OWNER"
    LAB_IDS=()
    LAB_NETWORK_ID=
}

# Пустой результат означает свободное имя. Ошибки Docker, дубликаты имён
# и чужие метки прерывают операцию до удаления первого контейнера.
lab_owned_id() {
    local name=$1 rows id owner
    if [ "$name" = mer-net ]; then
        rows="$(docker network ls --no-trunc --filter "name=$name" --format '{{.Name}} {{.ID}}')" || return 1
    else
        rows="$(docker container ls -a --no-trunc --filter "name=$name" --format '{{.Names}} {{.ID}}')" || return 1
    fi
    id="$(awk -v n="$name" '$1 == n {print $2}' <<<"$rows" | tr -d '\r')"
    [ -n "$id" ] || return 0
    if ! [[ "$id" =~ ^[0-9a-f]{64}$ ]]; then
        echo "Не удалось однозначно определить ID $name" >&2
        return 1
    fi
    if [ "$name" = mer-net ]; then
        owner="$(docker network inspect --format '{{index .Labels "org.meridian.skill-tree.lab"}}' "$id")" || return 1
    else
        owner="$(docker container inspect --format '{{index .Config.Labels "org.meridian.skill-tree.lab"}}' "$id")" || return 1
    fi
    if [ "${owner%$'\r'}" != "$LAB_OWNER" ]; then
        echo "$name не имеет метки этого стенда. Уточните владельца ресурса." >&2
        return 1
    fi
    printf '%s\n' "$id"
}

# Удаление по полным ID защищает и от смены владельца имени после проверки.
# При ошибке запуска здесь только ID, полученные от create в этом процессе.
lab_cleanup() {
    if [ -n "${LAB_IDS[0]:-}" ]; then
        docker rm -fv "${LAB_IDS[@]}" >/dev/null || return 1
    fi
    if [ -n "$LAB_NETWORK_ID" ]; then
        docker network rm "$LAB_NETWORK_ID" >/dev/null || return 1
    fi
}

lab_down() {
    local name id
    lab_init "$1"
    for name in "${LAB_NAMES[@]}"; do
        id="$(lab_owned_id "$name")" || return 1
        [ -n "$id" ] || continue
        if [ "$name" = mer-net ]; then
            LAB_NETWORK_ID=$id
        else
            LAB_IDS+=("$id")
        fi
    done
    lab_cleanup
}

lab_require_free() {
    local id
    id="$(lab_owned_id "$1")" || return 1
    if [ -n "$id" ]; then
        echo "$1 уже занят. Для сброса стенда вместе с данными выполните bash lab/$LAB_KIND/down.sh." >&2
        return 1
    fi
}

lab_begin() {
    local name
    lab_init "$1"
    for name in "${LAB_NAMES[@]}"; do
        lab_require_free "$name"
    done
    trap lab_cleanup EXIT
}

lab_network() {
    local id
    id="$(docker network create --label "$LAB_LABEL" mer-net)"
    id=${id%$'\r'}
    [[ "$id" =~ ^[0-9a-f]{64}$ ]] || return 1
    LAB_NETWORK_ID=$id
}

lab_container() {
    local name=$1 id
    shift
    id="$(docker create --name "$name" --label "$LAB_LABEL" "$@")"
    id=${id%$'\r'}
    [[ "$id" =~ ^[0-9a-f]{64}$ ]] || return 1
    LAB_IDS+=("$id")
    docker start "$id"
}

# Первый ID принадлежит только что созданному первичному или единственному
# серверу. Имя для загрузки базы снаружи передать нельзя.
lab_load() {
    {
        cat "$LAB_ROOT/schema/001_schema.sql" "$LAB_ROOT/schema/002_seed.sql"
        awk -f "$LAB_ROOT/initdb/ordered.awk" "$LAB_ROOT/schema/003_streams.sql"
    } | docker exec -i "${LAB_IDS[0]:?Сначала создайте контейнер стенда}" \
        psql -X -U postgres -d meridian -q -v ON_ERROR_STOP=1 >/dev/null
}

# Перед опытом проверяем весь стенд, включая сеть. Временная реплика
# всегда создаётся заново и удаляется только породившим её процессом.
lab_replication_step() {
    local name id
    lab_init replication
    for name in mer-a mer-b mer-c mer-net; do
        id="$(lab_owned_id "$name")" || return 1
        if [ -z "$id" ]; then
            echo "На стенде нет $name. Проверьте запуск lab/replication/up.sh." >&2
            return 1
        fi
    done
    lab_require_free mer-d
}

lab_temp_standby() {
    trap lab_cleanup EXIT
    lab_container mer-d --network mer-net -e PGPASSWORD=replica \
        --entrypoint sleep postgres:18 infinity >/dev/null
}

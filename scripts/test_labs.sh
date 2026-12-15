#!/usr/bin/env bash
# Дымовые проверки up.sh, down.sh и одноразовой реплики без демона Docker.
set -euo pipefail
cd "$(dirname "$0")/.."
docker() {
    local id arg
    case "$1 $2" in
        'container ls')
            case "$scenario" in
                foreign|owned|network|temp|interrupted)
                    for arg in "$@"; do
                        [[ "$arg" = name=* ]] || continue
                        [[ "$scenario" = interrupted && "$arg" = name=mer-d ]] && continue
                        printf '%s %064d\n' "${arg#name=}" 1
                    done ;;
            esac ;;
        'container inspect')
            if [ "$scenario" != foreign ]; then echo "$LAB_OWNER"; fi ;;
        'network ls')
            if [[ "$scenario" = network || "$scenario" = temp || "$scenario" = interrupted ]]; then
                printf 'mer-net %064d\n' 2
            fi ;;
        'network inspect')
            if [ "$scenario" != network ]; then echo "$LAB_OWNER"; else echo other; fi ;;
        'network create')
            [[ "$*" = *"--label $LAB_LABEL"* ]] || return 1
            printf '%064d\n' 2 ;;
        'create --name')
            [[ "$*" = *"--label $LAB_LABEL"* ]] || return 1
            case "$3" in
                mer-a) id=3 ;;
                mer-b) id=4 ;;
                mer-c) id=5 ;;
                mer-d) id=6 ;;
                *) return 1 ;;
            esac
            printf '%064d\n' "$id" ;;
        'start '*) ;;
        'exec '*)
            if [[ "$scenario" = interrupted && "$*" = *'mer-d'* ]]; then
                return 1
            elif [[ "$*" = *'string_agg('* ]]; then
                [[ "$*" = *"'mer_b'"* && "$*" = *"'mer_c'"* && "$*" = *"'streaming'"* ]] || return 1
                if [ "$scenario" = timeout ]; then echo mer_c; else echo ready; fi
            elif [[ "$*" = *'SHOW hba_file'* ]]; then
                echo /tmp/pg_hba.conf
            elif [ "$2" = -i ]; then
                if [[ "$*" = *'ON_ERROR_STOP=1'* ]]; then
                    [[ "$3" = "$(printf '%064d' 3)" ]] || return 1
                fi
                cat >/dev/null
            fi ;;
        'rm -fv'|'network rm') echo "DELETE $*" >&2 ;;
        *) echo "Неожиданная команда docker $1 $2" >&2; return 1 ;;
    esac
}
sleep() { :; }
export -f docker sleep

fail() { echo "Ошибка — $scenario $script" >&2; echo "$output" >&2; exit 1; }
run_lab() {
    export scenario=$1
    script=$2
    status=0
    # Скрипт запускается только при наличии обеих подмен.
    output="$(bash -c 'declare -F docker sleep >/dev/null || exit 99; source "$0"' "$script" 2>&1)" || status=$?
    [[ "$status" = "$3" ]] || fail
}

for lab in access audit pool stats replication; do
    for cmd in up down; do
        run_lab foreign "lab/$lab/$cmd.sh" 1
        [[ "$output" = *'не имеет метки'* && "$output" != *DELETE* ]] || fail
    done
done
run_lab network lab/replication/down.sh 1
[[ "$output" = *'mer-net не имеет метки'* && "$output" != *DELETE* ]] || fail
run_lab temp lab/replication/steps/11-new-standby.sh 1
[[ "$output" = *'mer-d уже занят'* && "$output" != *DELETE* ]] || fail
run_lab interrupted lab/replication/steps/11-new-standby.sh 1
[[ "$output" = *"DELETE rm -fv $(printf '%064d' 6)" && "$output" != *"DELETE network"* ]] || fail
run_lab owned lab/stats/up.sh 1
[[ "$output" = *'уже занят'* && "$output" != *DELETE* ]] || fail
run_lab owned lab/stats/down.sh 0
[[ "$output" = *"DELETE rm -fv $(printf '%064d' 1)"* ]] || fail
run_lab timeout lab/replication/up.sh 1
[[ "$output" = *'не перешли в streaming — mer_c'* && "$output" != *'== стенд поднят'* ]] || fail
[[ "$output" = *"DELETE rm -fv $(printf '%064d %064d %064d' 3 4 5)"* ]] || fail
[[ "$output" = *"DELETE network rm $(printf '%064d' 2)"* ]] || fail
run_lab ready lab/replication/up.sh 0
[[ "$output" = *'== стенд поднят'* && "$output" != *DELETE* ]] || fail
echo "Проверены метки, удаление своих ресурсов и готовность обеих реплик."

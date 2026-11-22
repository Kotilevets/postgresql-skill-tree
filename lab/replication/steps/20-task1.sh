#!/usr/bin/env bash
# Решения 8.4, задача 1: сколько длится создание реплики. Реплика начинается
# с копии, которую снимает pg_basebackup (раздел 8.4.3); шаг снимает такую же
# копию на самом mer-a во временный каталог /tmp/mer-task1 и меряет её часами
# контейнера. Начало и конец берутся внутри одного docker exec, до и после
# pg_basebackup, поэтому запуск docker и подъём стенда в замер не входят.
# Сервер печатает рамкой длительность (make_interval) и объём снятого каталога
# (du -sb, pg_size_pretty): у читателя они свои.
#
# Команда идёт от root: его psql читает /root/.psqlrc стенда и печатает рамку
# без ключей вывода, а pg_basebackup подключается как postgres (-U postgres)
# через сокет внутри контейнера. Ключ -c fast просит немедленную контрольную
# точку, как в шагах 09 и 11.
#
# Стенд шаг возвращает таким, каким нашёл: каталог /tmp/mer-task1 удаляет сама
# напечатанная команда — до копии и после замера объёма, — а ловушка EXIT
# убирает остаток, если команду прервали посередине.
set -euo pipefail
export MSYS_NO_PATHCONV=1
exec 2>&1

cleanup() { docker exec mer-a rm -rf /tmp/mer-task1 >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

docker exec mer-a bash -c '
  rm -rf /tmp/mer-task1 &&
  t0=$(date +%s.%N) &&
  pg_basebackup -U postgres -D /tmp/mer-task1 -Fp -Xs -c fast &&
  t1=$(date +%s.%N) &&
  copied=$(du -sb /tmp/mer-task1 | cut -f1) &&
  rm -rf /tmp/mer-task1 &&
  psql -U postgres -c "
SELECT make_interval(secs => $t1 - $t0)  AS took,
       pg_size_pretty($copied::bigint) AS copied;"'

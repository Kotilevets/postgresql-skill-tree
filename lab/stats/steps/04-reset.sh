#!/usr/bin/env bash
# Сброс учёта одной базы: pg_stat_statements_reset(userid, dbid, queryid).
# Ноль на месте аргумента значит «любой»: (0, oid базы, 0) убирает записи
# всех пользователей и всех запросов этой базы и не трогает записи других баз.
# Функция возвращает момент сброса.
#
# После вызова в учёте базы meridian ровно одна запись — сам вызов сброса:
# учёт записывает запрос, когда тот закончился, то есть уже после сброса.
# Записи других баз сброс не тронул: шаг снимает их ключи до сброса во
# временную таблицу и после сброса считает, скольких в учёте не стало, — ноль.
# Сколько у других баз записей, шаг не печатает: их заводит не он, а запуск
# контейнера и любой запрос в базе postgres, и это число не повторилось бы.
#
# Шаги 02 и 03 сброса не боятся: они считают разность со снимком, снятым
# в начале самого шага, а запись, которой в снимке нет, считают с нуля.
# Поэтому шаг можно запускать сколько угодно раз и в любом порядке с другими.
# Временная таблица умирает вместе с сеансом — убирать за собой нечего.
#
# Непостоянен только момент сброса: у вас он будет свой.
set -euo pipefail
export MSYS_NO_PATHCONV=1

docker exec -i mer-stats psql -U postgres -d meridian -q <<'SQL'
CREATE TEMP TABLE other_before AS
    SELECT userid, dbid, toplevel, queryid
    FROM pg_stat_statements
    WHERE dbid <> (SELECT oid FROM pg_database WHERE datname = current_database());
SELECT pg_stat_statements_reset(0, oid, 0) AS reset_at
FROM pg_database
WHERE datname = current_database();
SELECT count(*) AS meridian_entries
FROM pg_stat_statements AS s
JOIN pg_database AS d ON d.oid = s.dbid
WHERE d.datname = current_database();
SELECT count(*) AS other_dbs_lost
FROM other_before AS b
LEFT JOIN pg_stat_statements AS s USING (userid, dbid, toplevel, queryid)
WHERE s.queryid IS NULL;
SQL

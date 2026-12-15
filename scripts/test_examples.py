#!/usr/bin/env python3
"""Проверки SQL прямо из Markdown на свежей базе Docker Compose (Python 3.9+)."""
import difflib
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BOOK = "book/5-bi/5.5-revenue-dashboard.md"


def example(name, path=BOOK):
    md = (ROOT / path).read_text(encoding="utf-8")
    blocks = re.findall(rf"^<!-- sql: {name} -->\n```sql\n(.*?)\n```$", md, re.M | re.S)
    if len(blocks) != 1 or "```" in blocks[0]:
        raise ValueError(f"{path}: нужен один блок {name}")
    return blocks[0]


def telemetry_insert():
    # Изменив план, повторяем первую вставку в пустую временную таблицу.
    # Используем тот же загрузчик, что и при инициализации Compose.
    sql = subprocess.check_output(
        ["docker", "compose", "exec", "-T", "meridian", "awk", "-f",
         "/docker-entrypoint-initdb.d/ordered.awk", "/tmp/schema/003_streams.sql"],
        cwd=ROOT,
    ).decode("utf-8")
    match = re.search(r"^INSERT INTO drone_telemetry [^;]+;", sql, re.M)
    if not match:
        raise ValueError("В 003_streams.sql нет первой вставки телеметрии")
    return match.group()


def check():
    # Только в этой сессии видны витрины и копия платежей. Явные payment_id
    # исключают даже побочный эффект nextval() на счётчиках книжной базы.
    sql = f"""
BEGIN;
SET LOCAL statement_timeout = '30s';
CREATE TEMP TABLE payments AS TABLE public.payments;
SET LOCAL search_path = pg_temp, public;
{example('dash_orders')}
{example('dash_kpi')}
{example('dash_check', 'solutions/5.5.md')}
CREATE TEMP VIEW breakdown AS
{example('payment_breakdown')}
CREATE TEMP VIEW q2 AS
{example('q2_conversion', 'book/5-bi/5.4-funnels-cohorts.md')}
CREATE TEMP VIEW ordered AS
{example('ordered_funnel', 'solutions/5.4.md')}

SELECT 'Q2', * FROM q2;
SELECT 'path', * FROM ordered;
SELECT 'sample', drone_id, metrics->'motors_rpm'
FROM public.drone_telemetry WHERE telemetry_id = 2;
CREATE TEMP TABLE drone_telemetry (LIKE public.drone_telemetry INCLUDING IDENTITY);
SET LOCAL enable_material = off;
{telemetry_insert()}
SELECT 'alternate-plan', count(*), count(*) FILTER (WHERE t IS DISTINCT FROM d)
FROM drone_telemetry t LEFT JOIN public.drone_telemetry d USING (telemetry_id);
SET LOCAL enable_material = DEFAULT;

SELECT 'seed', * FROM dash_check;
SAVEPOINT original;

UPDATE payments SET amount = amount + CASE order_id WHEN 1 THEN 10 ELSE -10 END
WHERE order_id IN (1, 3) AND status = 'captured';
SELECT 'offset', mismatched_orders, is_consistent FROM dash_check;
SELECT 'offset-details', mismatched FROM breakdown WHERE order_status = 'delivered';
ROLLBACK TO original;

UPDATE payments SET amount = amount / 2 WHERE order_id = 1;
INSERT INTO payments (payment_id, order_id, method, status, amount, created_at, captured_at)
SELECT 5000, order_id, method, status, amount, created_at, captured_at
FROM payments WHERE order_id = 1;
SELECT 'split', mismatched_orders, is_consistent FROM dash_check;
SELECT 'split-details', cnt, orders_sum, payments_sum, mismatched
FROM breakdown WHERE order_status = 'delivered';
ROLLBACK TO original;

DELETE FROM payments WHERE order_id = 3;
SELECT 'missing', mismatched_orders, is_consistent FROM dash_check;
ROLLBACK TO original;

UPDATE payments SET status = 'captured' WHERE status IN ('failed', 'refunded');
SELECT 'exceptions', paid_no_order, paid_returned, is_consistent FROM dash_check;
ROLLBACK;
"""
    expected = """Q2|93|82|53|29|31.2
path|122|6|3
sample|2|[3205, 3207, 3209, 3213]
alternate-plan|400|0
seed|27019500.00|27019500.00|0|0|0|t
offset|2|f
offset-details|2
split|0|t
split-details|360|27019500.00|27019500.00|0
missing|1|f
exceptions|18|14|f"""
    result = subprocess.run(
        ["docker", "compose", "exec", "-T", "meridian", "psql", "-X", "-qAt",
         "-U", "postgres", "-d", "meridian", "-v", "ON_ERROR_STOP=1", "-f", "-"],
        input=sql.encode("utf-8"), stdout=subprocess.PIPE, check=True, cwd=ROOT,
    ).stdout.decode("utf-8").splitlines()
    if result != expected.splitlines():
        print("\n".join(difflib.unified_diff(expected.splitlines(), result,
                                             "ожидалось", "получено", lineterm="")))
        raise SystemExit(1)
    print("Воронка, платежи и номера замеров прошли проверку.")


if __name__ == "__main__":
    check()

-- ============================================================================
--  МЕРИДИАН — операционные потоки: заказы, платежи, доставки, события, телеметрия
--
--  Строки порождаются арифметикой от generate_series, а не random(): формулы
--  вида (n * 13) % 24 дают одинаковый результат на любой машине и в любой
--  версии PostgreSQL. Ни одного обращения к now() и CURRENT_DATE.
--
--  Окно заказов, платежей и доставок: 9 января — 21 августа 2026 года.
--  Журнал событий начинается раньше, 14 января 2025-го: воронка идёт
--  от регистрации клиентов.
--
--  Файл пишется только дописыванием: второй раздел («Рост 2026 года»)
--  не меняет ни одной строки первого, и рамки книги, опирающиеся на первые
--  60 заказов и 363 события, от него не сдвигаются.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- orders — первые 60 заказов. Клиенты 25–36 среди них заказов не делали
-- ---------------------------------------------------------------------------
INSERT INTO orders (order_id, client_id, hub_id, status, total_amount, promo_code, placed_at, updated_at)
SELECT
    n,
    ((n * 13) % 24) + 1,
    ((n * 5) % 9) + 1,
    (ARRAY['delivered','delivered','delivered','delivered','delivered','delivered',
           'delivered','delivered','in_transit','in_transit','paid','paid',
           'assembling','created','cancelled','cancelled','returned','delivered',
           'delivered','paid']::order_status[])[((n * 7) % 20) + 1],
    0.00,
    CASE WHEN n % 9 = 0 THEN 'MERIDIAN10'
         WHEN n % 14 = 0 THEN 'NEURO25'
         ELSE NULL END,
    TIMESTAMPTZ '2026-01-05 09:00:00+03' + (n * 91) * INTERVAL '1 hour',
    TIMESTAMPTZ '2026-01-05 09:00:00+03' + (n * 91 + 26) * INTERVAL '1 hour'
FROM generate_series(1, 60) AS n;

-- ---------------------------------------------------------------------------
-- order_items — от одной до трёх позиций в заказе, цена берётся из каталога
-- ---------------------------------------------------------------------------
INSERT INTO order_items (order_id, module_id, qty, unit_price)
SELECT
    o.order_id,
    m.module_id,
    1 + ((o.order_id + k.k) % 3) AS qty,
    -- часть позиций продана со скидкой: цена покупки отличается от текущей
    CASE WHEN (o.order_id + k.k) % 5 = 0
         THEN round(m.price * 0.90, 2)
         ELSE m.price END
FROM orders AS o
CROSS JOIN LATERAL generate_series(1, 1 + (o.order_id % 3)) AS k(k)
JOIN neuromodules AS m
  ON m.module_id = ((o.order_id * 7 + k.k * 11) % 24) + 1;

UPDATE orders AS o
SET total_amount = s.summa
FROM (
    SELECT order_id, sum(qty * unit_price) AS summa
    FROM order_items
    GROUP BY order_id
) AS s
WHERE s.order_id = o.order_id;

-- ---------------------------------------------------------------------------
-- payments — оплаченные заказы имеют захваченный платёж, отменённые — неуспешный
-- ---------------------------------------------------------------------------
INSERT INTO payments (order_id, method, status, amount, created_at, captured_at)
SELECT
    o.order_id,
    (ARRAY['card','card','card','sbp','sbp','corporate','bonus']::payment_method[])[((o.order_id * 3) % 7) + 1],
    CASE o.status
        WHEN 'cancelled' THEN 'failed'
        WHEN 'returned'  THEN 'refunded'
        WHEN 'created'   THEN 'pending'
        ELSE 'captured'
    END::payment_status,
    o.total_amount,
    o.placed_at + INTERVAL '4 minutes',
    CASE WHEN o.status IN ('created', 'cancelled')
         THEN NULL
         ELSE o.placed_at + INTERVAL '6 minutes' END
FROM orders AS o
WHERE o.total_amount > 0;

-- ---------------------------------------------------------------------------
-- deliveries — только заказы, дошедшие до сборки. Дрон или курьер, не оба
-- ---------------------------------------------------------------------------
INSERT INTO deliveries (order_id, drone_id, courier_id, status, distance_km, dispatched_at, delivered_at)
SELECT
    o.order_id,
    CASE WHEN o.order_id % 4 <> 0 THEN ((o.order_id * 3) % 16) + 1 END,
    CASE WHEN o.order_id % 4 =  0 THEN (ARRAY[18, 19, 20, 21])[((o.order_id * 5) % 4) + 1] END,
    CASE o.status
        WHEN 'assembling' THEN 'queued'
        WHEN 'in_transit' THEN 'in_flight'
        WHEN 'delivered'  THEN 'handed_over'
        WHEN 'returned'   THEN 'returned_to_hub'
    END::delivery_status,
    round((2.4 + ((o.order_id * 17) % 280)::numeric / 10)::numeric, 2),
    CASE WHEN o.status <> 'assembling' THEN o.placed_at + INTERVAL '3 hours' END,
    CASE WHEN o.status IN ('delivered', 'returned')
         THEN o.placed_at + INTERVAL '3 hours' + ((o.order_id % 9) + 2) * INTERVAL '1 hour' END
FROM orders AS o
WHERE o.status IN ('assembling', 'in_transit', 'delivered', 'returned');

-- ---------------------------------------------------------------------------
-- events — воронка обрывается на разной глубине: материал для конверсий
-- ---------------------------------------------------------------------------
INSERT INTO events (client_id, event_type, occurred_at, payload)
SELECT
    c.client_id,
    step.event_type,
    c.registered_at + (step.ord * 3 + (c.client_id % 5)) * INTERVAL '1 hour',
    jsonb_build_object(
        'device',      (ARRAY['neurolink', 'terminal', 'mobile'])[((c.client_id * 3) % 3) + 1],
        'app_version', (ARRAY['3.4.1', '3.5.0', '4.0.2'])[((c.client_id * 7) % 3) + 1],
        'latency_ms',  40 + ((c.client_id * 29) % 180)
    )
FROM clients AS c
CROSS JOIN LATERAL (
    VALUES (1, 'signup'), (2, 'catalog_view'), (3, 'module_view'),
           (4, 'add_to_cart'), (5, 'checkout_start'), (6, 'purchase')
) AS step(ord, event_type)
WHERE step.ord <= 2 + (c.client_id % 5);

-- повторные просмотры каталога — фон для когортного удержания
INSERT INTO events (client_id, event_type, occurred_at, payload)
SELECT
    ((n * 11) % 36) + 1,
    (ARRAY['catalog_view', 'module_view', 'support_ticket'])[((n * 5) % 3) + 1],
    TIMESTAMPTZ '2026-02-01 10:00:00+03' + (n * 22) * INTERVAL '1 hour',
    jsonb_build_object(
        'device',     (ARRAY['neurolink', 'terminal', 'mobile'])[((n * 2) % 3) + 1],
        'latency_ms', 35 + ((n * 41) % 220)
    )
FROM generate_series(1, 220) AS n;

-- ---------------------------------------------------------------------------
-- drone_telemetry — основной день: по 25 замеров на каждый дрон 18 августа
-- ---------------------------------------------------------------------------
INSERT INTO drone_telemetry (drone_id, recorded_at, battery_pct, altitude_m, metrics)
SELECT
    d.drone_id,
    TIMESTAMPTZ '2026-08-18 06:00:00+03' + (t.t * 17 + d.drone_id) * INTERVAL '1 minute',
    greatest(0, 100 - ((t.t * 4 + d.drone_id * 3) % 101)),
    round((12 + ((t.t * 23 + d.drone_id * 7) % 140))::numeric, 2),
    jsonb_build_object(
        'wind_ms',   round((0.5 + ((t.t * 13 + d.drone_id) % 90)::numeric / 10)::numeric, 1),
        'temp_c',    round((-5 + ((t.t * 7 + d.drone_id * 5) % 38))::numeric, 1),
        'gps_fix',   (t.t + d.drone_id) % 11 <> 0,
        'motors_rpm', jsonb_build_array(
            3200 + ((t.t * 3 + d.drone_id) % 400),
            3200 + ((t.t * 5 + d.drone_id) % 400),
            3200 + ((t.t * 7 + d.drone_id) % 400),
            3200 + ((t.t * 11 + d.drone_id) % 400))
    )
FROM drones AS d
CROSS JOIN generate_series(1, 25) AS t(t);

-- ---------------------------------------------------------------------------
-- drone_telemetry за 29 дней до основного — по 25 замеров на дрон в сутки
-- ---------------------------------------------------------------------------
-- Основной день (18 августа) вставлен выше и занимает номера 1–400: рамки
-- книги, которые на них опираются, от этого блока не меняются. Здесь —
-- предыдущие 29 суток, с 20 июля по 17 августа: всего 30 дней наблюдений.
-- Формулы те же, что у основного дня, со сдвигом на номер дня: значения
-- различаются от суток к суткам, но без random() и одинаковы на любой машине.
INSERT INTO drone_telemetry (drone_id, recorded_at, battery_pct, altitude_m, metrics)
SELECT
    d.drone_id,
    TIMESTAMPTZ '2026-07-20 06:00:00+03' + dd.dd * INTERVAL '1 day'
        + (t.t * 17 + d.drone_id) * INTERVAL '1 minute',
    greatest(0, 100 - ((t.t * 4 + d.drone_id * 3 + dd.dd * 5) % 101)),
    round((12 + ((t.t * 23 + d.drone_id * 7 + dd.dd * 11) % 140))::numeric, 2),
    jsonb_build_object(
        'wind_ms',   round((0.5 + ((t.t * 13 + d.drone_id + dd.dd * 3) % 90)::numeric / 10)::numeric, 1),
        'temp_c',    round((-5 + ((t.t * 7 + d.drone_id * 5 + dd.dd) % 38))::numeric, 1),
        'gps_fix',   (t.t + d.drone_id + dd.dd) % 11 <> 0,
        'motors_rpm', jsonb_build_array(
            3200 + ((t.t * 3 + d.drone_id + dd.dd) % 400),
            3200 + ((t.t * 5 + d.drone_id + dd.dd) % 400),
            3200 + ((t.t * 7 + d.drone_id + dd.dd) % 400),
            3200 + ((t.t * 11 + d.drone_id + dd.dd) % 400))
    )
FROM drones AS d
CROSS JOIN generate_series(0, 28) AS dd(dd)
CROSS JOIN generate_series(1, 25) AS t(t)
ORDER BY dd.dd, d.drone_id, t.t;

-- ============================================================================
--  Рост 2026 года: новые клиенты, повторные заказы, сессии сайта
--
--  Только добавления: ни одна строка выше не меняется. Клиенты 1–36,
--  заказы 1–60 и события 1–363 остаются как есть, новые строки получают
--  номера после них.
--
--  Что добавляется и зачем (часть «Аналитика», узлы 5.2–5.5):
--    * клиенты 37–300 — регистрации с декабря 2025 по август 2026, с
--      мартовской акцией NEURO25: когорты разного размера и разного качества;
--    * повторные заказы — удержание M1, M2, M3… убывает, у акционной
--      когорты заметно хуже, у корпоративных клиентов — лучше всех;
--    * сессии сайта к каждому заказу: событие purchase несёт номер заказа
--      (payload->>'order_id'), так что журнал и заказы рассказывают одну
--      историю. Расхождение оставлено одно и намеренное: заказы с оплатой
--      corporate оформляет менеджер, в журнале сайта их нет;
--    * «Купить сейчас» с карточки модуля минует корзину — строгая воронка
--      расходится с нестрогой;
--    * клиенты 29 и 34: их события purchase из первого раздела получили отменённые заказы.
--
--  Все даты — московские (+03), окно заказов прежнее: 9 января — 21 августа.
--  Ни now(), ни random(): только арифметика от номеров.
--  Время собирается как местное (timestamp) и переводится в timestamptz
--  явно: (местное - 3 часа) AT TIME ZONE 'UTC' — от TimeZone сеанса не зависит.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. Новые клиенты: план регистраций по месяцам
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE g_client AS
WITH plan (month_no, month_start, days, n, promo) AS (
    VALUES (0, TIMESTAMP '2025-12-01 08:00', 31, 18, false),
           (1, TIMESTAMP '2026-01-01 08:00', 31, 30, false),
           (2, TIMESTAMP '2026-02-01 08:00', 28, 36, false),
           (3, TIMESTAMP '2026-03-01 08:00', 31, 46, true),    -- акция NEURO25
           (4, TIMESTAMP '2026-04-01 08:00', 30, 36, false),
           (5, TIMESTAMP '2026-05-01 08:00', 31, 30, false),
           (6, TIMESTAMP '2026-06-01 08:00', 30, 28, false),
           (7, TIMESTAMP '2026-07-01 08:00', 31, 26, false),
           (8, TIMESTAMP '2026-08-01 08:00', 15, 14, false)
),
seq AS (
    SELECT p.month_no, p.month_start, p.days, p.n, p.promo, i,
           row_number() OVER (ORDER BY p.month_no, i)::int AS k
    FROM plan AS p
    CROSS JOIN LATERAL generate_series(1, p.n) AS i
)
SELECT k,
       36 + k AS client_id,
       month_no,
       promo,
       month_start + ((i - 1) * days * 1440 / n) * INTERVAL '1 minute'
                   + ((k * 97) % 600) * INTERVAL '1 minute'              AS reg_local,
       (ARRAY['Москва', 'Санкт-Петербург', 'Москва', 'Екатеринбург', 'Новосибирск',
              'Москва', 'Санкт-Петербург', 'Екатеринбург', 'Москва', 'Новосибирск'])[(k * 7) % 10 + 1] AS city,
       CASE WHEN k % 11 = 5 THEN 'premium' WHEN k % 4 = 2 THEN 'plus' ELSE 'basic' END::client_tier AS tier,
       (k % 31 = 16)                                                    AS corporate,
       (k * 53) % 100                                                   AS u
FROM seq;

-- Глубина первой сессии: 6 — купил; 1–5 — на каком шаге остановился.
-- Покупают 45 % регистраций декабря–февраля, 34 % — последующих; акционная
-- когорта марта покупает охотнее (55 %), но хуже возвращается.
ALTER TABLE g_client ADD COLUMN depth int, ADD COLUMN buy_now boolean,
                     ADD COLUMN first_local timestamp, ADD COLUMN home_hub int;

UPDATE g_client SET depth = CASE
        WHEN corporate THEN 6
        WHEN u < cut THEN 6
        WHEN (u - cut) * 100 / (100 - cut) < 26 THEN 5
        WHEN (u - cut) * 100 / (100 - cut) < 44 THEN 4
        WHEN (u - cut) * 100 / (100 - cut) < 70 THEN 3
        WHEN (u - cut) * 100 / (100 - cut) < 87 THEN 2
        ELSE 1
    END
FROM (SELECT k AS kk, CASE WHEN promo THEN 55 WHEN month_no <= 2 THEN 45 ELSE 34 END AS cut
      FROM g_client) AS c
WHERE c.kk = g_client.k;

-- Первый заказ: через 0–5 суток после регистрации (по акции — за 0–2 суток);
-- декабрьские регистрации ждут открытия окна заказов 9 января.
UPDATE g_client SET first_local = CASE
        WHEN reg_local + lag_h * INTERVAL '1 hour' < TIMESTAMP '2026-01-09 10:00'
        THEN TIMESTAMP '2026-01-09 10:00' + ((k * 29) % 20) * INTERVAL '1 day'
                                          + ((k * 7) % 10) * INTERVAL '1 hour'
        ELSE reg_local + lag_h * INTERVAL '1 hour'
    END
FROM (SELECT k AS kk,
             CASE WHEN promo THEN (k % 3) * 24 + 2
                  ELSE ((k * 5) % 6) * 24 + (k * 7) % 20 + 2 END AS lag_h
      FROM g_client) AS l
WHERE l.kk = g_client.k AND depth = 6;

-- Кто не успел купить до конца окна, остался на оформлении
UPDATE g_client SET depth = 5, first_local = NULL
WHERE first_local > TIMESTAMP '2026-08-21 12:00';

-- «Купить сейчас» с карточки модуля: корзину такие покупатели не видят никогда
UPDATE g_client SET buy_now = (depth = 6 AND NOT corporate AND k % 9 = 4);

-- Домашний хаб: новые районные хабы набирают долю от месяца к месяцу
UPDATE g_client SET home_hub = CASE city
        WHEN 'Москва'          THEN CASE WHEN (k * 71) % 100 < 30 + 5 * month_no THEN 5 ELSE 1 END
        WHEN 'Санкт-Петербург' THEN CASE WHEN (k * 71) % 100 < 20 + 5 * month_no THEN 7
                                          WHEN (k * 71) % 100 < 45 + 5 * month_no THEN 6 ELSE 2 END
        WHEN 'Екатеринбург'    THEN CASE WHEN (k * 71) % 100 < 35 + 5 * month_no THEN 8 ELSE 3 END
        ELSE                        CASE WHEN (k * 71) % 100 < 40 + 3 * month_no THEN 9 ELSE 4 END
    END;

-- Имена: мужские и женские формы от одной основы фамилии
INSERT INTO clients (client_id, external_ref, display_name, email, phone, city, tier, is_active, registered_at)
SELECT g.client_id,
       'CL-' || lpad(g.client_id::text, 6, '0'),
       CASE WHEN g.k % 2 = 0
            THEN (ARRAY['Александр','Максим','Илья','Андрей','Сергей','Михаил','Даниил','Роман',
                        'Олег','Фёдор','Георгий','Матвей','Лев','Степан','Тимофей','Ярослав'])[(g.k / 2) % 16 + 1]
                 || ' ' || s.ru
            ELSE (ARRAY['Алиса','Виктория','Софья','Полина','Ульяна','Мирослава','Ева','Варвара',
                        'Злата','Кира','Таисия','Василиса','Милана','Арина','Лидия','Нина'])[(g.k / 2) % 16 + 1]
                 || ' ' || s.ru || 'а'
       END,
       CASE WHEN g.k % 2 = 0
            THEN (ARRAY['a','m','i','a','s','m','d','r','o','f','g','m','l','s','t','ya'])[(g.k / 2) % 16 + 1]
                 || '.' || s.lat
            ELSE (ARRAY['a','v','s','p','u','m','e','v','z','k','t','v','m','a','l','n'])[(g.k / 2) % 16 + 1]
                 || '.' || s.lat || 'a'
       END || '.' || g.client_id || '@meridian.example',
       -- с 2026 года телефон при регистрации обязателен, и новые клиенты
       -- активны все: выборки клиентов без телефона и неактивных (1.3, 1.4)
       -- остаются прежними
       '+7900111' || lpad(g.client_id::text, 4, '0'),
       g.city, g.tier,
       true,
       (g.reg_local - INTERVAL '3 hours') AT TIME ZONE 'UTC'
FROM g_client AS g
JOIN (SELECT n - 1 AS idx, ru, lat
      FROM unnest(ARRAY['Абрамов','Быков','Воронцов','Голубев','Денисов','Ефимов','Жуков','Зайцев',
                        'Игнатов','Карпов','Лебедев','Медведев','Новиков','Орехов','Панов','Романов',
                        'Соболев','Титов','Уваров','Фомин','Хохлов','Царёв','Чернов','Шубин','Щукин','Яковлев'],
                  ARRAY['abramov','bykov','vorontsov','golubev','denisov','efimov','zhukov','zaitsev',
                        'ignatov','karpov','lebedev','medvedev','novikov','orekhov','panov','romanov',
                        'sobolev','titov','uvarov','fomin','khokhlov','tsarev','chernov','shubin','shchukin','yakovlev'])
           WITH ORDINALITY AS t(ru, lat, n)) AS s
  ON s.idx = ((g.k / 2) * 14 + (g.k % 2) * 7) % 26
ORDER BY g.client_id;

-- ---------------------------------------------------------------------------
-- 2. Заказы: первый, повторные по кривым удержания, два отменённых из первого раздела
-- ---------------------------------------------------------------------------
-- Все покупатели: старые клиенты 1–24 (их когорта — месяц первого
-- неотменённого заказа из первого раздела) и новые. Сегмент задаёт кривую удержания.
CREATE TEMP TABLE g_buyer AS
SELECT o.client_id,
       date_trunc('month', min(o.placed_at AT TIME ZONE 'UTC')
                           FILTER (WHERE o.status <> 'cancelled'))  AS cohort_local,
       'old'::text AS segment,
       (o.client_id * 71) % 100 AS u2,
       CASE c.city WHEN 'Москва' THEN CASE WHEN (o.client_id * 71) % 100 < 30 THEN 5 ELSE 1 END
                   WHEN 'Санкт-Петербург' THEN CASE WHEN (o.client_id * 71) % 100 < 20 THEN 7
                                                     WHEN (o.client_id * 71) % 100 < 45 THEN 6 ELSE 2 END
                   WHEN 'Екатеринбург' THEN CASE WHEN (o.client_id * 71) % 100 < 35 THEN 8 ELSE 3 END
                   ELSE CASE WHEN (o.client_id * 71) % 100 < 40 THEN 9 ELSE 4 END END AS home_hub
FROM orders AS o
JOIN clients AS c ON c.client_id = o.client_id
GROUP BY o.client_id, c.city
UNION ALL
SELECT client_id, date_trunc('month', first_local),
       CASE WHEN corporate THEN 'corporate' WHEN promo THEN 'promo' ELSE 'regular' END,
       (k * 71) % 100, home_hub
FROM g_client
WHERE depth = 6;

-- Доля когорты, делающей заказ в месяце j после первого, в процентах
CREATE TEMP TABLE g_curve (segment text, j int, pct int);
INSERT INTO g_curve VALUES
    ('regular', 1, 45), ('regular', 2, 32), ('regular', 3, 24), ('regular', 4, 20),
    ('regular', 5, 18), ('regular', 6, 16), ('regular', 7, 15),
    ('promo',   1, 18), ('promo',   2, 11), ('promo',   3,  8), ('promo',   4,  6), ('promo', 5, 5),
    ('corporate', 1, 60), ('corporate', 2, 60), ('corporate', 3, 60), ('corporate', 4, 60),
    ('corporate', 5, 60), ('corporate', 6, 60), ('corporate', 7, 60),
    -- клиенты 1–24: крупный заказ раз в квартал уже есть в первом разделе (он и даёт M3),
    -- между ними — расходники каждый месяц
    ('old',     1, 100), ('old',     2, 90), ('old',     4, 60),
    ('old',     5, 50), ('old',     6, 50), ('old',     7, 40);

-- Кто из когорты активен в месяце j: ровно round(n * pct / 100) клиентов
-- группы (когорта, сегмент); первые клиенты сети (январь, февраль) лояльнее.
CREATE TEMP TABLE g_active AS
WITH grid AS (
    SELECT b.client_id, b.cohort_local, b.segment, c.j,
           c.pct + CASE WHEN b.segment = 'regular' AND b.cohort_local < TIMESTAMP '2026-03-01' THEN 8 ELSE 0 END AS pct,
           count(*) OVER (PARTITION BY b.cohort_local, b.segment, c.j) AS n_group,
           row_number() OVER (PARTITION BY b.cohort_local, b.segment, c.j
                              ORDER BY (b.client_id * 37 + c.j * 11) % 101, b.client_id) AS pos
    FROM g_buyer AS b
    JOIN g_curve AS c ON c.segment = b.segment
    WHERE b.cohort_local + c.j * INTERVAL '1 month' <= TIMESTAMP '2026-08-01'
)
SELECT client_id, cohort_local, segment, j
FROM grid
WHERE pos <= round(n_group * pct / 100.0);

CREATE TEMP TABLE g_order AS
-- первый заказ новых покупателей
SELECT g.client_id, g.first_local AS placed_local,
       CASE WHEN g.corporate THEN 'corp' ELSE 'first' END AS kind,
       g.home_hub, CASE WHEN g.promo THEN 'NEURO25' END AS promo_code
FROM g_client AS g
WHERE g.depth = 6
UNION ALL
-- второй заказ в первом месяце у части новых
SELECT g.client_id, g.first_local + INTERVAL '9 days',
       CASE WHEN g.corporate THEN 'corp' ELSE 'repeat' END, g.home_hub, NULL
FROM g_client AS g
WHERE g.depth = 6 AND g.client_id % 7 = 3
  AND date_trunc('month', g.first_local + INTERVAL '9 days') = date_trunc('month', g.first_local)
  AND g.first_local + INTERVAL '9 days' <= TIMESTAMP '2026-08-21 12:00'
UNION ALL
-- повторные заказы по кривым удержания (иногда два в месяц)
SELECT a.client_id,
       a.cohort_local + a.j * INTERVAL '1 month'
           + ((a.client_id * 3 + a.j * 7) % 20 + d.extra) * INTERVAL '1 day'
           + (9 + (a.client_id + a.j) % 12) * INTERVAL '1 hour'
           + ((a.client_id * 7) % 60) * INTERVAL '1 minute',
       CASE WHEN a.segment = 'corporate' THEN 'corp' ELSE 'repeat' END,
       b.home_hub, NULL
FROM g_active AS a
JOIN g_buyer AS b ON b.client_id = a.client_id
CROSS JOIN LATERAL (VALUES (0), (7)) AS d(extra)
WHERE d.extra = 0 OR (a.client_id + a.j) % 9 = 0
UNION ALL
-- клиенты 29 и 34: purchase из первого раздела — это отменённый заказ
SELECT e.client_id, (e.occurred_at AT TIME ZONE 'UTC') + INTERVAL '3 hours', 'cancelled', 1, NULL
FROM events AS e
WHERE e.event_type = 'purchase' AND e.client_id IN (29, 34);

DELETE FROM g_order WHERE placed_local > TIMESTAMP '2026-08-21 12:00';

-- Хаб заказа: домашний; SPB-NORTH в июне закрыт на переоснащение
-- (его заказы везёт SPB-VASILEO) — пропуск месяца для урока про lag.
ALTER TABLE g_order ADD COLUMN order_id int, ADD COLUMN hub_id int, ADD COLUMN status order_status,
                    ADD COLUMN method payment_method;

UPDATE g_order SET hub_id = CASE WHEN home_hub = 2 AND date_trunc('month', placed_local) = TIMESTAMP '2026-06-01'
                                 THEN 6 ELSE home_hub END;

UPDATE g_order AS o SET order_id = s.rn
FROM (SELECT client_id, placed_local,
             60 + row_number() OVER (ORDER BY placed_local, client_id) AS rn
      FROM g_order) AS s
WHERE s.client_id = o.client_id AND s.placed_local = o.placed_local;

-- Статус — по возрасту заказа относительно конца окна
UPDATE g_order SET status = CASE
        WHEN kind = 'cancelled'                              THEN 'cancelled'
        WHEN placed_local >= TIMESTAMP '2026-08-19 00:00'    THEN CASE WHEN order_id % 3 = 0 THEN 'created' ELSE 'paid' END
        WHEN placed_local >= TIMESTAMP '2026-08-16 00:00'    THEN CASE WHEN order_id % 2 = 0 THEN 'assembling' ELSE 'paid' END
        WHEN placed_local >= TIMESTAMP '2026-08-11 00:00'    THEN 'in_transit'
        WHEN kind = 'repeat' AND order_id % 25 = 7           THEN 'cancelled'
        WHEN kind IN ('repeat', 'first') AND order_id % 31 = 13 THEN 'returned'
        ELSE 'delivered'
    END::order_status,
    method = CASE
        WHEN kind = 'corp' THEN 'corporate'
        WHEN kind = 'cancelled' THEN 'card'
        ELSE (ARRAY['card','card','sbp','card','sbp','bonus','card','sbp','card','sbp'])[(order_id * 7) % 10 + 1]
    END::payment_method;

UPDATE g_order SET promo_code = 'MERIDIAN10'
WHERE kind = 'repeat' AND order_id % 13 = 6;

-- Позиции: первый заказ — модуль по уровню клиента и крепление; повторный —
-- расходники; корпоративный — медицинские импланты партией.
CREATE TEMP TABLE g_line AS
WITH picks AS (
    SELECT o.order_id, o.kind, o.placed_local, o.promo_code, c.tier, o.client_id,
           l.line, l.module_id, l.qty
    FROM g_order AS o
    JOIN clients AS c ON c.client_id = o.client_id
    CROSS JOIN LATERAL (VALUES
        -- первый заказ
        (1, CASE WHEN o.kind = 'first' THEN
                 CASE c.tier WHEN 'premium' THEN (ARRAY[4, 9, 12, 17])[(o.client_id * 5) % 4 + 1]
                             WHEN 'plus'    THEN (ARRAY[2, 12, 15, 17, 9])[(o.client_id * 5) % 5 + 1]
                             ELSE                (ARRAY[1, 3, 11, 14, 15, 16])[(o.client_id * 5) % 6 + 1] END END, 1),
        (2, CASE WHEN o.kind = 'first' AND o.client_id % 3 <> 0 THEN 23 + o.client_id % 2 END, 1),
        (3, CASE WHEN o.kind = 'first' AND o.client_id % 4 = 1 THEN 19 END, 2),
        -- повторный заказ
        (4, CASE WHEN o.kind = 'repeat' THEN (ARRAY[19, 20, 22, 23, 24, 20])[(o.order_id * 3) % 6 + 1] END,
            1 + o.order_id % 3),
        (5, CASE WHEN o.kind = 'repeat' AND o.order_id % 2 = 0 THEN
                 CASE WHEN (ARRAY[15, 11, 3, 14, 16, 21])[(o.order_id * 5) % 6 + 1] = 21
                           AND o.placed_local < TIMESTAMP '2026-03-01' THEN 17
                      ELSE (ARRAY[15, 11, 3, 14, 16, 21])[(o.order_id * 5) % 6 + 1] END END, 1),
        -- корпоративный заказ
        (6, CASE WHEN o.kind = 'corp' THEN
                 CASE WHEN (ARRAY[8, 9, 10])[o.client_id % 3 + 1] = 10
                           AND o.placed_local < TIMESTAMP '2026-02-01' THEN 9
                      ELSE (ARRAY[8, 9, 10])[o.client_id % 3 + 1] END END, 1 + o.order_id % 2),
        (7, CASE WHEN o.kind = 'corp' THEN 20 END, 2),
        -- отменённые заказы клиентов 29 и 34
        (8, CASE WHEN o.kind = 'cancelled' THEN CASE o.client_id WHEN 29 THEN 2 ELSE 12 END END, 1)
    ) AS l(line, module_id, qty)
    WHERE l.module_id IS NOT NULL
)
SELECT p.order_id, p.line, p.module_id, p.qty,
       round(m.price * CASE p.promo_code WHEN 'NEURO25' THEN 0.75
                                         WHEN 'MERIDIAN10' THEN 0.90
                                         ELSE 1 END, 2) AS unit_price
FROM picks AS p
JOIN neuromodules AS m ON m.module_id = p.module_id;

INSERT INTO orders (order_id, client_id, hub_id, status, total_amount, promo_code, placed_at, updated_at)
SELECT o.order_id, o.client_id, o.hub_id, o.status,
       (SELECT sum(l.qty * l.unit_price) FROM g_line AS l WHERE l.order_id = o.order_id),
       o.promo_code,
       (o.placed_local - INTERVAL '3 hours') AT TIME ZONE 'UTC',
       (o.placed_local - INTERVAL '3 hours') AT TIME ZONE 'UTC' + INTERVAL '26 hours'
FROM g_order AS o
ORDER BY o.order_id;

INSERT INTO order_items (order_id, module_id, qty, unit_price)
SELECT order_id, module_id, qty, unit_price
FROM g_line
ORDER BY order_id, line;

-- ---------------------------------------------------------------------------
-- 3. Платежи и доставки — по тем же правилам, что в первом разделе
-- ---------------------------------------------------------------------------
INSERT INTO payments (order_id, method, status, amount, created_at, captured_at)
SELECT o.order_id, g.method,
       CASE o.status WHEN 'cancelled' THEN 'failed' WHEN 'returned' THEN 'refunded'
                     WHEN 'created' THEN 'pending' ELSE 'captured' END::payment_status,
       o.total_amount,
       o.placed_at + INTERVAL '4 minutes',
       CASE WHEN o.status IN ('created', 'cancelled') THEN NULL
            ELSE o.placed_at + INTERVAL '6 minutes' END
FROM orders AS o
JOIN g_order AS g ON g.order_id = o.order_id
ORDER BY o.order_id;

INSERT INTO deliveries (order_id, drone_id, courier_id, status, distance_km, dispatched_at, delivered_at)
SELECT o.order_id,
       CASE WHEN NOT (o.hub_id IN (1, 2, 5) AND o.order_id % 5 = 0) THEN
            (CASE o.hub_id WHEN 1 THEN ARRAY[1, 2, 3, 4] WHEN 2 THEN ARRAY[7, 8] WHEN 3 THEN ARRAY[11, 12]
                           WHEN 4 THEN ARRAY[14, 15] WHEN 5 THEN ARRAY[5, 6] WHEN 6 THEN ARRAY[9]
                           WHEN 7 THEN ARRAY[10] WHEN 8 THEN ARRAY[11, 12] ELSE ARRAY[16] END)
            [o.order_id % (CASE WHEN o.hub_id IN (1) THEN 4 WHEN o.hub_id IN (2, 3, 4, 5, 8) THEN 2 ELSE 1 END) + 1]
       END,
       CASE WHEN o.hub_id IN (1, 2, 5) AND o.order_id % 5 = 0 THEN
            CASE o.hub_id WHEN 1 THEN 18 WHEN 2 THEN 19 ELSE 21 END END,
       CASE o.status WHEN 'assembling' THEN 'queued' WHEN 'in_transit' THEN 'in_flight'
                     WHEN 'delivered' THEN 'handed_over' WHEN 'returned' THEN 'returned_to_hub' END::delivery_status,
       round((2.4 + ((o.order_id * 17) % 280)::numeric / 10)::numeric, 2),
       CASE WHEN o.status <> 'assembling' THEN o.placed_at + INTERVAL '3 hours' END,
       CASE WHEN o.status IN ('delivered', 'returned')
            THEN o.placed_at + INTERVAL '3 hours' + ((o.order_id % 9) + 2) * INTERVAL '1 hour' END
FROM orders AS o
WHERE o.order_id > 60
  AND o.status IN ('assembling', 'in_transit', 'delivered', 'returned')
ORDER BY o.order_id;

-- ---------------------------------------------------------------------------
-- 4. События сайта
-- ---------------------------------------------------------------------------
-- Первый заказ клиента на сайте — полная сессия (или «Купить сейчас» без
-- корзины), повторный — оформление в один шаг из истории заказов.
-- Заказы с оплатой corporate оформляет менеджер: в журнале сайта их нет.
CREATE TEMP TABLE g_event (client_id int, event_type text, occ_local timestamp, order_id int, ord int);

-- регистрация и первая сессия новых клиентов сайта
INSERT INTO g_event
SELECT g.client_id, s.event_type, g.reg_local + s.minutes * INTERVAL '1 minute', NULL, s.ord
FROM g_client AS g
CROSS JOIN LATERAL (VALUES (1, 'signup', 0), (2, 'catalog_view', 12), (3, 'module_view', 27),
                           (4, 'add_to_cart', 41), (5, 'checkout_start', 58)) AS s(ord, event_type, minutes)
WHERE NOT g.corporate
  AND s.ord <= CASE WHEN g.depth = 6 THEN 2 ELSE g.depth END;

-- сессии заказов: и новых, и заказов 1–60 из первого раздела (кроме corporate)
WITH site_orders AS (
    SELECT o.order_id, o.client_id, (o.placed_at AT TIME ZONE 'UTC') + INTERVAL '3 hours' AS placed_local,
           row_number() OVER (PARTITION BY o.client_id ORDER BY o.placed_at, o.order_id) AS nth,
           coalesce(g.buy_now, false) AS buy_now
    FROM orders AS o
    JOIN payments AS p ON p.order_id = o.order_id
    LEFT JOIN g_client AS g ON g.client_id = o.client_id
    WHERE p.method <> 'corporate'
      AND NOT (o.client_id IN (29, 34))
)
INSERT INTO g_event
SELECT so.client_id, s.event_type, so.placed_local - s.minutes * INTERVAL '1 minute',
       CASE WHEN s.event_type = 'purchase' THEN so.order_id END, s.ord
FROM site_orders AS so
CROSS JOIN LATERAL (VALUES (2, 'catalog_view', 52, 'full'), (3, 'module_view', 37, 'full'),
                           (4, 'add_to_cart', 21, 'full'), (5, 'checkout_start', 9, 'full'),
                           (6, 'purchase', 0, 'full'),
                           (3, 'module_view', 31, 'now'), (5, 'checkout_start', 9, 'now'),
                           (6, 'purchase', 0, 'now'),
                           (5, 'checkout_start', 7, 'repeat'), (6, 'purchase', 0, 'repeat'))
     AS s(ord, event_type, minutes, path)
WHERE s.path = CASE WHEN so.nth > 1 THEN 'repeat' WHEN so.buy_now THEN 'now' ELSE 'full' END;

INSERT INTO events (client_id, event_type, occurred_at, payload)
SELECT e.client_id, e.event_type,
       (e.occ_local - INTERVAL '3 hours') AT TIME ZONE 'UTC',
       jsonb_build_object(
           'device',      (ARRAY['neurolink', 'terminal', 'mobile'])[(e.client_id + e.ord) % 3 + 1],
           'app_version', (ARRAY['4.0.2', '4.0.2', '3.5.0'])[(e.client_id * 7) % 3 + 1],
           'latency_ms',  40 + ((e.client_id * 29 + e.ord * 13) % 180))
       || CASE WHEN e.order_id IS NOT NULL THEN jsonb_build_object('order_id', e.order_id) ELSE '{}'::jsonb END
FROM g_event AS e
ORDER BY e.occ_local, e.client_id, e.ord;

DROP TABLE g_event, g_line, g_order, g_active, g_curve, g_buyer, g_client;

-- ---------------------------------------------------------------------------
-- Синхронизация счётчиков IDENTITY после вставки явных идентификаторов
-- ---------------------------------------------------------------------------
SELECT setval(pg_get_serial_sequence('module_categories', 'category_id'), (SELECT max(category_id) FROM module_categories));
SELECT setval(pg_get_serial_sequence('neuromodules',      'module_id'),   (SELECT max(module_id)   FROM neuromodules));
SELECT setval(pg_get_serial_sequence('hubs',              'hub_id'),      (SELECT max(hub_id)      FROM hubs));
SELECT setval(pg_get_serial_sequence('employees',         'employee_id'), (SELECT max(employee_id) FROM employees));
SELECT setval(pg_get_serial_sequence('drones',            'drone_id'),    (SELECT max(drone_id)    FROM drones));
SELECT setval(pg_get_serial_sequence('clients',           'client_id'),   (SELECT max(client_id)   FROM clients));
SELECT setval(pg_get_serial_sequence('subscriptions',     'subscription_id'), (SELECT max(subscription_id) FROM subscriptions));
SELECT setval(pg_get_serial_sequence('biometric_scans',   'scan_id'),     (SELECT max(scan_id)     FROM biometric_scans));
SELECT setval(pg_get_serial_sequence('access_log',        'log_id'),      (SELECT max(log_id)      FROM access_log));
SELECT setval(pg_get_serial_sequence('orders',            'order_id'),    (SELECT max(order_id)    FROM orders));
SELECT setval(pg_get_serial_sequence('order_items',       'order_item_id'), (SELECT max(order_item_id) FROM order_items));
SELECT setval(pg_get_serial_sequence('payments',          'payment_id'),  (SELECT max(payment_id)  FROM payments));
SELECT setval(pg_get_serial_sequence('deliveries',        'delivery_id'), (SELECT max(delivery_id) FROM deliveries));
SELECT setval(pg_get_serial_sequence('events',            'event_id'),    (SELECT max(event_id)    FROM events));
SELECT setval(pg_get_serial_sequence('drone_telemetry',   'telemetry_id'), (SELECT max(telemetry_id) FROM drone_telemetry));

ANALYZE;

-- Автоочистка сама очищает таблицу, в которую вставлено больше тысячи строк:
-- из таблиц «Меридиана» это телеметрия и события. Делаем это сразу, иначе
-- состояние базы зависит от того, успела ли она: в первые секунды после
-- загрузки у таблицы нет карты видимости, и планы узлов 8.1 и 8.8
-- расходятся с книгой (Heap Fetches: 1 вместо 0, другие стоимости).
VACUUM drone_telemetry;
VACUUM events;

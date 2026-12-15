# Часть 2 · Сложные запросы

FULL и CROSS JOIN, UNION, CASE и COALESCE, подзапросы и CTE, даты и время.

Часть основ: 4 узла, ≈ 10 ч, 31 задача, 12 вопросов «Проверьте себя».

[⬅️ Часть 1 · Основы](../1-core/README.md) · [Все части](../README.md) · [Оглавление](../../СОДЕРЖАНИЕ.md#часть-2--сложные-запросы) · [README](../../README.md) · [Часть 3 · Изменение данных и структура ➡️](../3-write/README.md)

## Узлы

| Узел | Название | Уровень | Часы | Задач | Требует | Открывает | Разбор |
|---|---|---|---:|---:|---|---|---|
| 2.1 | [FULL и CROSS JOIN, UNION](2.1-full-cross-union.md) | ◐ средний | 2,5 | 7 | [1.6](../1-core/1.6-joins.md) | [2.2](2.2-case-coalesce.md) | [разбор](../../solutions/2.1.md) |
| 2.2 | [Условия в выражениях: CASE, COALESCE](2.2-case-coalesce.md) | ◐ средний | 2,5 | 8 | [2.1](2.1-full-cross-union.md) | [2.3](2.3-subqueries-cte.md) | [разбор](../../solutions/2.2.md) |
| 2.3 | [Подзапросы и CTE](2.3-subqueries-cte.md) | ◐ средний | 2,5 | 8 | [2.2](2.2-case-coalesce.md) | [2.4](2.4-dates.md), [6.1](../6-data/6.1-recursive.md), [6.2](../6-data/6.2-jsonb-arrays.md), [6.4](../6-data/6.4-text-search.md), [7.1](../7-dev/7.1-fixtures.md), [7.4](../7-dev/7.4-robust-crud.md), [9.2](../9-sec/9.2-rls.md) | [разбор](../../solutions/2.3.md) |
| 2.4 | [Даты и время: DATE_TRUNC, AGE, INTERVAL](2.4-dates.md) | ◐ средний | 2,5 | 8 | [2.3](2.3-subqueries-cte.md) | [3.5](../3-write/3.5-views.md), [5.1](../5-bi/5.1-windows.md), [7.2](../7-dev/7.2-functions-triggers.md), [8.1](../8-admin/8.1-explain-analyze.md) | [разбор](../../solutions/2.4.md) |

## Связи узлов

Стрелка ведёт от узла к узлу, который его требует. Пунктирная рамка — узел другой части, на который опирается эта.

```mermaid
flowchart TD
  n2_1["2.1 FULL и CROSS JOIN,<br/>UNION"]
  n2_2["2.2 Условия в выражениях"]
  n2_3["2.3 Подзапросы и CTE"]
  n2_4["2.4 Даты и время"]
  n1_6["1.6 Соединение таблиц<br/>часть 1"]
  n1_6 --> n2_1
  n2_1 --> n2_2
  n2_2 --> n2_3
  n2_3 --> n2_4
  classDef ext stroke-dasharray: 5 5
  class n1_6 ext
```

## Роли

Через часть проходят маршруты:

* **Продуктовый аналитик**: [2.1](2.1-full-cross-union.md)–[2.4](2.4-dates.md) (4 из 15 узлов маршрута).
* **BI-инженер**: [2.1](2.1-full-cross-union.md)–[2.4](2.4-dates.md) (4 из 18 узлов маршрута).
* **Data-инженер**: [2.1](2.1-full-cross-union.md)–[2.4](2.4-dates.md) (4 из 23 узлов маршрута).
* **QA-инженер**: [2.1](2.1-full-cross-union.md)–[2.3](2.3-subqueries-cte.md) (3 из 16 узлов маршрута).
* **Backend-разработчик**: [2.1](2.1-full-cross-union.md)–[2.3](2.3-subqueries-cte.md) (3 из 19 узлов маршрута).
* **Администратор баз данных**: [2.1](2.1-full-cross-union.md)–[2.4](2.4-dates.md) (4 из 32 узлов маршрута).
* **Инженер по безопасности**: [2.1](2.1-full-cross-union.md)–[2.4](2.4-dates.md) (4 из 29 узлов маршрута).
* **Вводный курс**: [2.1](2.1-full-cross-union.md)–[2.4](2.4-dates.md).

## Коротко

Итоги узлов части на одном листе — [short/part-sql.md](../../short/part-sql.md); все листы — [КОРОТКО.md](../../КОРОТКО.md).

[⬅️ Часть 1 · Основы](../1-core/README.md) · [Все части](../README.md) · [Оглавление](../../СОДЕРЖАНИЕ.md#часть-2--сложные-запросы) · [README](../../README.md) · [Часть 3 · Изменение данных и структура ➡️](../3-write/README.md)

# Часть 4 · Транзакции и индексы

Транзакции, блокировки и уровни изоляции, индексы, EXPLAIN и EXPLAIN ANALYZE.

Часть основ: 3 узла, ≈ 10 ч, 30 задач, 10 вопросов «Проверьте себя».

[⬅️ Часть 3 · Изменение данных и структура](../3-write/README.md) · [Все части](../README.md) · [Оглавление](../../СОДЕРЖАНИЕ.md#часть-4--транзакции-и-индексы) · [README](../../README.md) · [Часть 5 · Аналитика ➡️](../5-bi/README.md)

## Узлы

| Узел | Название | Уровень | Часы | Задач | Требует | Открывает | Разбор |
|---|---|---|---:|---:|---|---|---|
| 4.1 | [Транзакции: BEGIN, COMMIT, ROLLBACK, SAVEPOINT](4.1-transactions.md) | ◐ средний | 2,5 | 8 | [3.4](../3-write/3.4-constraints.md) | [4.2](4.2-locks-isolation.md), [4.3](4.3-indexes-explain.md), [6.5](../6-data/6.5-batch-load.md), [7.1](../7-dev/7.1-fixtures.md), [7.2](../7-dev/7.2-functions-triggers.md), [9.2](../9-sec/9.2-rls.md) | [разбор](../../solutions/4.1.md) |
| 4.2 | [Блокировки и уровни изоляции: FOR UPDATE](4.2-locks-isolation.md) | ● продвинутый | 3 | 9 | [4.1](4.1-transactions.md) | [7.4](../7-dev/7.4-robust-crud.md), [8.2](../8-admin/8.2-vacuum-bloat.md) | [разбор](../../solutions/4.2.md) |
| 4.3 | [Индексы и EXPLAIN: B-Tree, Seq Scan против Index Scan](4.3-indexes-explain.md) | ◐ средний | 4,5 | 13 | [4.1](4.1-transactions.md) | [6.4](../6-data/6.4-text-search.md), [6.6](../6-data/6.6-partitioning.md), [7.4](../7-dev/7.4-robust-crud.md), [9.7](../9-sec/9.7-rls-perimeter.md) | [разбор](../../solutions/4.3.md) |

## Связи узлов

Стрелка ведёт от узла к узлу, который его требует. Пунктирная рамка — узел другой части, на который опирается эта.

```mermaid
flowchart TD
  n4_1["4.1 Транзакции"]
  n4_2["4.2 Блокировки и уровни<br/>изоляции"]
  n4_3["4.3 Индексы и EXPLAIN"]
  n3_4["3.4 Ограничения<br/>часть 3"]
  n3_4 --> n4_1
  n4_1 --> n4_2
  n4_1 --> n4_3
  classDef ext stroke-dasharray: 5 5
  class n3_4 ext
```

## Роли

Через часть проходят маршруты:

* **Data-инженер**: [4.1](4.1-transactions.md), [4.3](4.3-indexes-explain.md) (2 из 23 узлов маршрута).
* **QA-инженер**: [4.1](4.1-transactions.md) (1 из 16 узлов маршрута).
* **Backend-разработчик**: [4.1](4.1-transactions.md)–[4.3](4.3-indexes-explain.md) (3 из 19 узлов маршрута).
* **Администратор баз данных**: [4.1](4.1-transactions.md)–[4.3](4.3-indexes-explain.md) (3 из 32 узлов маршрута).
* **Инженер по безопасности**: [4.1](4.1-transactions.md), [4.3](4.3-indexes-explain.md) (2 из 29 узлов маршрута).
* **Вводный курс**: [4.1](4.1-transactions.md), [4.3](4.3-indexes-explain.md).

## Коротко

Итоги узлов части на одном листе — [short/part-tx.md](../../short/part-tx.md); все листы — [КОРОТКО.md](../../КОРОТКО.md).

[⬅️ Часть 3 · Изменение данных и структура](../3-write/README.md) · [Все части](../README.md) · [Оглавление](../../СОДЕРЖАНИЕ.md#часть-4--транзакции-и-индексы) · [README](../../README.md) · [Часть 5 · Аналитика ➡️](../5-bi/README.md)

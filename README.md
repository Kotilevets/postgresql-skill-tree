# PostgreSQL. Дерево навыков

[![PostgreSQL 18](https://img.shields.io/badge/PostgreSQL-18-336791?logo=postgresql&logoColor=white)](https://www.postgresql.org/docs/18/) ![узлов: 57](https://img.shields.io/badge/%D1%83%D0%B7%D0%BB%D0%BE%D0%B2-57-2b7bb9) ![задач: 449](https://img.shields.io/badge/%D0%B7%D0%B0%D0%B4%D0%B0%D1%87-449-2b7bb9) ![стендов: 5](https://img.shields.io/badge/%D1%81%D1%82%D0%B5%D0%BD%D0%B4%D0%BE%D0%B2-5-2b7bb9) [![лицензия: CC BY-NC-SA 4.0 / MIT](https://img.shields.io/badge/%D0%BB%D0%B8%D1%86%D0%B5%D0%BD%D0%B7%D0%B8%D1%8F-CC_BY--NC--SA_4.0_%2F_MIT-lightgrey)](LICENSE) [![Validate](https://github.com/Kotilevets/postgresql-skill-tree/actions/workflows/validate.yml/badge.svg)](https://github.com/Kotilevets/postgresql-skill-tree/actions/workflows/validate.yml)

Учебник по PostgreSQL 18 — от первого запроса до практикума для семи ролей, от
аналитика до инженера по безопасности. Все примеры работают на одной сквозной
базе корпорации «Меридиан»: умная доставка дронами, каталог нейромодулей,
биометрический доступ. Каждый запрос книги выполнен на настоящем сервере, и его
результат напечатан таким, каким его вернул сервер: повторите запрос на своей
базе — и увидите то же самое.

## Содержание

* [Что внутри](#что-внутри)
* [Для кого](#для-кого)
* [Сколько времени](#сколько-времени)
* [Быстрый старт](#быстрый-старт)
* [Дерево навыков](#дерево-навыков)
* [Программа](#программа)
* [Маршруты по ролям](#маршруты-по-ролям)
* [Стенды](#стенды)
* [Учиться с ИИ-тьютором](#учиться-с-ии-тьютором)
* [Курсы](#курсы)
* [Прогресс](#прогресс)
* [Структура репозитория](#структура-репозитория)
* [Скачать PDF, DOCX, HTML](#скачать-pdf-docx-html)
* [Участие](#участие)
* [Лицензия](#лицензия)

## Что внутри

* **Главы** — `book/`: 57 узлов в 9 частях — 4 части основ и 5 направлений; каждое направление ведёт к своим ролям. Список частей — [book/README.md](book/README.md); у каждой части есть обзор: `book/<часть>/README.md`, например [book/1-core/README.md](book/1-core/README.md). Рисунки глав — `book/img/` (24 файла).
* **Вопросы и задачи** — 173 вопроса «Проверьте себя» и 449 задач с разборами в `solutions/`, по файлу на узел; список — [solutions/README.md](solutions/README.md).
* **Итоги «Коротко»** — `short/` и [КОРОТКО.md](КОРОТКО.md): по частям, по вводному курсу и по маршрутам ролей.
* **Вход и справочники** — [ПРЕДИСЛОВИЕ.md](ПРЕДИСЛОВИЕ.md), [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md), [РАБОЧЕЕ-МЕСТО.md](РАБОЧЕЕ-МЕСТО.md); [ГЛОССАРИЙ.md](ГЛОССАРИЙ.md), [КОДЫ-ОШИБОК.md](КОДЫ-ОШИБОК.md) (68 кодов `SQLSTATE`), [БАЗА-МЕРИДИАН.md](БАЗА-МЕРИДИАН.md).
* **База «Меридиан»** — `schema/`, `docker-compose.yml`, `initdb/`, `dump/`, `docs/`: 15 таблиц, 16 710 строк данных; запуск — [«Быстрый старт»](#быстрый-старт).
* **Учебные стенды** — `lab/`: 5 стендов для узлов [8.4](book/8-admin/8.4-replication-backup.md), [8.6](book/8-admin/8.6-deadlocks-connections.md), [8.7](book/8-admin/8.7-dba-monitoring.md), [8.9](book/8-admin/8.9-point-in-time.md), [9.0](book/9-sec/9.0-server-access.md), [9.5](book/9-sec/9.5-pgaudit.md); обзор — [lab/README.md](lab/README.md).
* **Курсы по рабочим программам дисциплин** — `courses/`: [ПСМД](courses/psmd/README.md), [КССУБД](courses/kssubd/README.md), [РСПОД](courses/rspod/README.md), обзор — [courses/README.md](courses/README.md).
* **ИИ-тьютор** `pg-skilltree-tutor` — для Claude Code (`.claude/skills/`) и Codex (`.agents/skills/`); правила для ИИ-агентов — [CLAUDE.md](CLAUDE.md) и [AGENTS.md](AGENTS.md).
* **Проверки** — `scripts/validate.py` (ссылки и якоря, навыки, YAML и JSON, `bash -n`, диаграммы mermaid, личные пути) и `scripts/db_smoke.sh` (база после первого запуска); на GitHub их запускает `.github/workflows/validate.yml`.

## Для кого

SQL знать заранее не нужно: узел 1.0 начинается с того, как устроены данные, —
таблица, строка, ключ, — и с первого запроса. Нужно уметь открыть терминал,
перейти в папку и запустить команду, а также читать простые английские фразы —
сервер сообщает об ошибках по-английски. Для частей 7–9 нужно и другое: читать
простую программу на Python и запускать скрипты bash учебных стендов
(в Windows — Git Bash).

Из 57 узлов 7 — для новичка, 14 — среднего уровня и 36 — продвинутые: книга
начинается как учебник с нуля и дальше становится практикумом.
**Вводный курс** — 19 узлов первых двух уровней из четырёх частей основ; их
список печатает [оглавление](СОДЕРЖАНИЕ.md), а подробнее об уровнях и о курсе —
в [предисловии](ПРЕДИСЛОВИЕ.md).

Остальные 38 узлов — для тех, кто работает с PostgreSQL или готовится к одной
из семи ролей: продуктового аналитика, BI-инженера, Data-инженера,
QA-инженера, backend-разработчика, администратора баз данных или инженера
по безопасности. Маршрут роли — узел, которым он кончается (веха), и всё, что
этот узел требует; маршруты всех семи ролей — в оглавлении, раздел
[«Маршруты по ролям»](СОДЕРЖАНИЕ.md#маршруты-по-ролям).

## Сколько времени

Оценку времени на каждый узел и сумму часов по маршруту роли печатает [оглавление](СОДЕРЖАНИЕ.md); в оценку узла входят чтение основного хода (без подразделов «Для любопытных»), примеры, вопросы и задачи. Часы частей и всей книги ниже считаются так же, как часы маршрутов в оглавлении: оценки узлов складываются и округляются до целого часа.

| Часть | Узлов | Часов | Задач | Вопросов |
|---|---:|---:|---:|---:|
| [Часть 1 · Основы](book/1-core/README.md) | 7 | ≈ 17 | 54 | 22 |
| [Часть 2 · Сложные запросы](book/2-sql/README.md) | 4 | ≈ 10 | 31 | 12 |
| [Часть 3 · Изменение данных и структура](book/3-write/README.md) | 6 | ≈ 17 | 50 | 18 |
| [Часть 4 · Транзакции и индексы](book/4-tx/README.md) | 3 | ≈ 10 | 30 | 10 |
| [Часть 5 · Аналитика](book/5-bi/README.md) | 5 | ≈ 13 | 42 | 15 |
| [Часть 6 · Инженерия данных](book/6-data/README.md) | 7 | ≈ 25 | 57 | 21 |
| [Часть 7 · Разработка приложений](book/7-dev/README.md) | 7 | ≈ 20 | 45 | 21 |
| [Часть 8 · Администрирование](book/8-admin/README.md) | 9 | ≈ 30 | 71 | 27 |
| [Часть 9 · Безопасность](book/9-sec/README.md) | 9 | ≈ 29 | 69 | 27 |
| **Вся книга** | **57** | **≈ 171** | **449** | **173** |

Вводный курс — 19 узлов первых двух уровней из частей основ (1.0–1.6, 2.1–2.4, 3.1–3.6, 4.1, 4.3): ≈ 50 ч, 156 задач, 59 вопросов «Проверьте себя».

## Быстрый старт

Нужен Docker: Docker Desktop в Windows и macOS, Docker Engine в Linux; ссылки на установку — шаг 1 раздела [«Первый час»](ПРЕДИСЛОВИЕ.md#первый-час) предисловия. Docker Desktop перед работой должен быть запущен.

Без git — кнопка **Code → Download ZIP** на странице репозитория: распакуйте архив и откройте терминал в его папке. Все команды ниже выполняются из папки репозитория.

```bash
git clone https://github.com/Kotilevets/postgresql-skill-tree.git
cd postgresql-skill-tree
docker compose up -d
```

`docker compose up -d` — это шаги 3 и 4 «Первого часа» одной командой: контейнер `meridian-pg` с сервером PostgreSQL 18 на порту 55438 (пароль пользователя `postgres` — `meridian`), база `meridian` из `schema/001_schema.sql`, `schema/002_seed.sql` и `schema/003_streams.sql` и её копия — шаблон `meridian_tpl`, по которому базу возвращают к исходной. Первый запуск скачивает образ `postgres:18` (на диске он займёт несколько сотен мегабайт). Загрузка закончена, когда в журнале контейнера

```bash
docker logs meridian-pg
```

после строки `PostgreSQL init process complete; ready for start up.` стоит `database system is ready to accept connections`. Строки с таблицами `setval` в журнале — это выставляются счётчики идентификаторов, так и должно быть. Проверка:

```bash
docker exec meridian-pg psql -U postgres -d meridian -c "SELECT count(*) FROM clients"
```

Ответ 300 — база загружена. Подключение — шаг 5:

```bash
docker exec -it meridian-pg psql -U postgres -d meridian --pset border=2 --pset footer=off -v VERBOSITY=verbose
```

и шаг 6, первые два запроса:

```text
meridian=# SELECT count(*) FROM clients;
+-------+
| count |
+-------+
|   300 |
+-------+

meridian=# SELECT upper('эхо');
+-------+
| upper |
+-------+
| ЭХО   |
+-------+
```

Дальше — разделы предисловия [«Как читать вывод»](ПРЕДИСЛОВИЕ.md#как-читать-вывод) и [«Задачи и решения»](ПРЕДИСЛОВИЕ.md#задачи-и-решения), затем узел [1.0](book/1-core/1.0-data-model.md).

### База «Меридиан»

«Меридиан» — вымышленная корпорация: умная доставка дронами, каталог
нейромодулей, биометрический доступ. Данных настоящих людей в базе нет. Имена,
телефоны и города клиентов придуманы, почты — в домене `meridian.example`
(домены `.example` зарезервированы для примеров и никому не принадлежат),
адреса в журнале доступа — из частной сети `10.0.0.0/8`, а биометрические
«шаблоны» — хеши строк вида `meridian-template-N`. Когда книга называет
таблицы `clients` и `biometric_scans` персональными данными и их особой
категорией, это роль данных в учебных задачах, а не настоящие записи.

### Что важно знать о контейнере

Сервер слушает порт 55438 на всех сетевых адресах компьютера, как и контейнер
шага 3, — к нему подключаются не только с этой машины, но и из той же сети.
Пользователь `postgres` — суперпользователь, а его пароль `meridian` напечатан
в книге: войти и прочитать или изменить что угодно может любой сосед по сети
в кафе, общежитии, учебной аудитории. Держите в этой базе только учебные
данные, а в сети, которой не доверяете, останавливайте контейнер, как только
закончили работу: `docker stop meridian-pg`.

* Каталог `schema` смонтирован в контейнер как `/tmp/schema` только на чтение. Команды книги с путями `/tmp/schema/…` работают как есть, а `docker cp` в этот каталог не нужен и не пройдёт — Docker ответит `read-only file system`: ни первая команда шага 4, `docker cp schema meridian-pg:/tmp/`, ни совет разборов [9.7](solutions/9.7.md) и [9.8](solutions/9.8.md) «повторите оттуда `docker cp`» (файлы `/tmp/schema/fixtures/` уже на месте). В Git Bash перед командами с путём `/tmp/…` выполните `export MSYS_NO_PATHCONV=1`, а перед командой с ключом `-it` в окне mintty поставьте слово `winpty`.
* После перезагрузки компьютера контейнер сам не запустится: `docker start meridian-pg` или снова `docker compose up -d`. База хранится в томе `meridian-db_meridian-data` и второй раз не загружается.
* Имя контейнера и порт задают переменные `MERIDIAN_CONTAINER` и `MERIDIAN_PORT`; что делать, если имя или порт заняты, — [ниже](#если-имя-или-порт-заняты).
* Вернуть базу к исходной — раздел предисловия [«Как вернуть базу к исходной»](ПРЕДИСЛОВИЕ.md#как-вернуть-базу-к-исходной-узлы-31-32-71-81-85). Начать с чистого тома — `docker compose down -v` и снова `docker compose up -d`: `docker compose down -v` удаляет контейнер вместе с базой, шаблоном и ролями, которые завели главы.
* Без Docker и в графическом клиенте — приложение [«Рабочее место»](РАБОЧЕЕ-МЕСТО.md#без-docker).

Каталог `schema` контейнер берёт прямо из папки репозитория, поэтому папку
не удаляйте. Перенесли или переименовали её — выполните `docker compose up -d`
уже из нового места: контейнер пересоздастся с новыми путями, а база
сохранится. Без этого `docker start` пройдёт как обычно, но `/tmp/schema`
в контейнере окажется пуст, и команды с файлами из него — фикстуры узлов 9.7
и 9.8, `\copy` узла 6.5, сборка базы заново — ответят
`No such file or directory`.

### Если имя или порт заняты

Контейнер `meridian-pg`, заведённый раньше по шагу 3 командой `docker run`,
займёт то же имя, и `docker compose up -d` ответит `Conflict. The container
name "/meridian-pg" is already in use`. Тогда либо удалите старый контейнер
вместе с его базой — `docker rm -fv meridian-pg`, — либо дайте новому и другое
имя, и другой порт: 55438 остаётся за старым.

Имя и порт задают переменные `MERIDIAN_CONTAINER` и `MERIDIAN_PORT`. Проще
всего записать их в файл `.env` рядом с `docker-compose.yml` (git его
не хранит):

```text
MERIDIAN_CONTAINER=meridian-pg2
MERIDIAN_PORT=55439
```

Если старого контейнера нет и мешает только порт, хватит второй строки.
В PowerShell, встроенном в Windows, не создавайте файл командой
`echo … > .env`: она пишет его в кодировке UTF-16, и compose ответит
`unexpected character … in variable name`. Годится такая команда:

```powershell
Set-Content .env -Encoding ascii -Value "MERIDIAN_CONTAINER=meridian-pg2", "MERIDIAN_PORT=55439"
```

Если `docker compose up -d` уже ответил `port is already allocated`, новый
контейнер создан, но не запущен: поправьте `.env` и повторите
`docker compose up -d` — он пересоздаст контейнер с новым портом.

Windows держит за собой целые блоки портов; свободный номер подскажет
`netsh interface ipv4 show excludedportrange protocol=tcp`. Команды
`docker exec` порта не касаются: они работают внутри контейнера. А там, где
книга пишет 55438, называйте свой порт — своему `psql` (`-p 55439`),
графическому клиенту и константе `DSN` в программах узлов 7.6 и 7.7.
Другое имя контейнера придётся подставлять во все команды книги вместо
`meridian-pg`.

## Дерево навыков

```mermaid
flowchart TD
  subgraph g_basics["Основы: части 1–4"]
    p_core["1 · Основы<br/>1.0–1.6 · ≈ 17 ч"]
    p_sql["2 · Сложные запросы<br/>2.1–2.4 · ≈ 10 ч"]
    p_write["3 · Изменение данных и структура<br/>3.1–3.6 · ≈ 17 ч"]
    p_tx["4 · Транзакции и индексы<br/>4.1–4.3 · ≈ 10 ч"]
  end
  subgraph g_tracks["Направления: части 5–9"]
    p_bi["5 · Аналитика<br/>5.1–5.5 · ≈ 13 ч"]
    p_data["6 · Инженерия данных<br/>6.1–6.7 · ≈ 25 ч"]
    p_dev["7 · Разработка приложений<br/>7.1–7.7 · ≈ 20 ч"]
    p_admin["8 · Администрирование<br/>8.1–8.9 · ≈ 30 ч"]
    p_sec["9 · Безопасность<br/>9.0–9.8 · ≈ 29 ч"]
  end
  p_core -->|"2.1"| p_sql
  p_core -->|"3.1"| p_write
  p_core -->|"9.0, 9.1"| p_sec
  p_sql --> p_write
  p_sql -->|"5.1"| p_bi
  p_sql -->|"6.1, 6.2, 6.4"| p_data
  p_sql -->|"7.1, 7.2, 7.4"| p_dev
  p_sql -->|"8.1"| p_admin
  p_write -->|"4.1"| p_tx
  p_write --> p_bi
  p_tx -->|"6.4"| p_data
  p_tx -->|"7.1, 7.2, 7.4"| p_dev
  p_bi --> p_admin
  p_data -->|"8.1"| p_admin
  p_dev --> p_sec
  r_product(["Продуктовый аналитик"])
  p_bi -.->|"5.4"| r_product
  r_bi(["BI-инженер"])
  p_bi -.->|"5.5"| r_bi
  r_data(["Data-инженер"])
  p_data -.->|"6.7"| r_data
  r_qa(["QA-инженер"])
  p_dev -.->|"7.1"| r_qa
  r_backend(["Backend-разработчик"])
  p_dev -.->|"7.6"| r_backend
  r_dba(["Администратор баз данных"])
  p_admin -.->|"8.8"| r_dba
  r_sec(["Инженер по безопасности"])
  p_sec -.->|"9.8"| r_sec
```

Стрелка ведёт от части к той, чьи узлы опираются на её узлы. Показаны связи, которые не следуют из других, и связи, по которым в часть входят: подпись у стрелки — узлы входа, то есть узлы части, у которых все предпосылки — в других частях. Пунктир — веха роли: узел, которым кончается её маршрут. Связи отдельных узлов — в обзоре каждой части, строка «Требует» — в начале каждой главы.

## Программа

Обозначения: ○ новичок; ◐ средний; ● продвинутый; часы — оценка оглавления; «Требует» — узлы, которые нужно пройти раньше.

### Часть 1 · Основы

Таблицы и первый запрос, порядок и фильтры, агрегаты, группировка, соединения. Обзор части — [book/1-core/README.md](book/1-core/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-1--основы).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 1.0 | [Как устроены данные: таблица, строка, ключ, первый запрос](book/1-core/1.0-data-model.md) | ○ новичок | 2,5 | 7 | — | [разбор](solutions/1.0.md) |
| 1.1 | [Порядок и порции выдачи: AS, ORDER BY, LIMIT](book/1-core/1.1-order-limit.md) | ○ новичок | 2 | 7 | [1.0](book/1-core/1.0-data-model.md) | [разбор](solutions/1.1.md) |
| 1.2 | [Фильтры условий: WHERE, AND, OR, NOT, BETWEEN, IN](book/1-core/1.2-where.md) | ○ новичок | 2 | 7 | [1.1](book/1-core/1.1-order-limit.md) | [разбор](solutions/1.2.md) |
| 1.3 | [Шаблоны LIKE, строковые функции, DISTINCT и NULL](book/1-core/1.3-like-null.md) | ○ новичок | 2,5 | 7 | [1.2](book/1-core/1.2-where.md) | [разбор](solutions/1.3.md) |
| 1.4 | [Агрегатные функции и приведение типов: COUNT, SUM, AVG, MIN, MAX, CAST](book/1-core/1.4-aggregates.md) | ○ новичок | 2,5 | 9 | [1.3](book/1-core/1.3-like-null.md) | [разбор](solutions/1.4.md) |
| 1.5 | [Группировка данных: GROUP BY, HAVING](book/1-core/1.5-group-by.md) | ○ новичок | 2 | 8 | [1.4](book/1-core/1.4-aggregates.md) | [разбор](solutions/1.5.md) |
| 1.6 | [Соединение таблиц: INNER JOIN, LEFT JOIN](book/1-core/1.6-joins.md) | ○ новичок | 3 | 9 | [1.5](book/1-core/1.5-group-by.md) | [разбор](solutions/1.6.md) |

### Часть 2 · Сложные запросы

FULL и CROSS JOIN, UNION, CASE и COALESCE, подзапросы и CTE, даты и время. Обзор части — [book/2-sql/README.md](book/2-sql/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-2--сложные-запросы).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 2.1 | [FULL и CROSS JOIN, UNION](book/2-sql/2.1-full-cross-union.md) | ◐ средний | 2,5 | 7 | [1.6](book/1-core/1.6-joins.md) | [разбор](solutions/2.1.md) |
| 2.2 | [Условия в выражениях: CASE, COALESCE](book/2-sql/2.2-case-coalesce.md) | ◐ средний | 2,5 | 8 | [2.1](book/2-sql/2.1-full-cross-union.md) | [разбор](solutions/2.2.md) |
| 2.3 | [Подзапросы и CTE](book/2-sql/2.3-subqueries-cte.md) | ◐ средний | 2,5 | 8 | [2.2](book/2-sql/2.2-case-coalesce.md) | [разбор](solutions/2.3.md) |
| 2.4 | [Даты и время: DATE_TRUNC, AGE, INTERVAL](book/2-sql/2.4-dates.md) | ◐ средний | 2,5 | 8 | [2.3](book/2-sql/2.3-subqueries-cte.md) | [разбор](solutions/2.4.md) |

### Часть 3 · Изменение данных и структура

INSERT, UPDATE, DELETE, UPSERT и MERGE, структура, ограничения, представления, проектирование схемы. Обзор части — [book/3-write/README.md](book/3-write/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-3--изменение-данных-и-структура).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 3.1 | [Изменение данных: INSERT, UPDATE, DELETE, RETURNING](book/3-write/3.1-dml.md) | ◐ средний | 2,5 | 7 | [1.6](book/1-core/1.6-joins.md) | [разбор](solutions/3.1.md) |
| 3.2 | [Вставить или обновить: UPSERT и MERGE](book/3-write/3.2-upsert-merge.md) | ◐ средний | 2 | 5 | [3.1](book/3-write/3.1-dml.md) | [разбор](solutions/3.2.md) |
| 3.3 | [Структура: CREATE, ALTER, TRUNCATE](book/3-write/3.3-ddl.md) | ◐ средний | 2,5 | 9 | [3.2](book/3-write/3.2-upsert-merge.md) | [разбор](solutions/3.3.md) |
| 3.4 | [Ограничения: PRIMARY KEY, FOREIGN KEY, UNIQUE, CHECK](book/3-write/3.4-constraints.md) | ◐ средний | 3,5 | 11 | [3.3](book/3-write/3.3-ddl.md) | [разбор](solutions/3.4.md) |
| 3.5 | [Представления: обычные, материализованные, обновляемые](book/3-write/3.5-views.md) | ◐ средний | 3,5 | 11 | [3.1](book/3-write/3.1-dml.md), [2.4](book/2-sql/2.4-dates.md) | [разбор](solutions/3.5.md) |
| 3.6 | [Проектирование схемы: сущности, связи, нормальные формы](book/3-write/3.6-schema-design.md) | ◐ средний | 3 | 7 | [3.4](book/3-write/3.4-constraints.md) | [разбор](solutions/3.6.md) |

### Часть 4 · Транзакции и индексы

Транзакции, блокировки и уровни изоляции, индексы, EXPLAIN и EXPLAIN ANALYZE. Обзор части — [book/4-tx/README.md](book/4-tx/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-4--транзакции-и-индексы).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 4.1 | [Транзакции: BEGIN, COMMIT, ROLLBACK, SAVEPOINT](book/4-tx/4.1-transactions.md) | ◐ средний | 2,5 | 8 | [3.4](book/3-write/3.4-constraints.md) | [разбор](solutions/4.1.md) |
| 4.2 | [Блокировки и уровни изоляции: FOR UPDATE](book/4-tx/4.2-locks-isolation.md) | ● продвинутый | 3 | 9 | [4.1](book/4-tx/4.1-transactions.md) | [разбор](solutions/4.2.md) |
| 4.3 | [Индексы и EXPLAIN: B-Tree, Seq Scan против Index Scan](book/4-tx/4.3-indexes-explain.md) | ◐ средний | 4,5 | 13 | [4.1](book/4-tx/4.1-transactions.md) | [разбор](solutions/4.3.md) |

### Часть 5 · Аналитика

Оконные функции, ранги и смещения, рамка окна, воронки и когорты, панель выручки. Обзор части — [book/5-bi/README.md](book/5-bi/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-5--аналитика).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 5.1 | [Оконные функции: OVER, PARTITION BY](book/5-bi/5.1-windows.md) | ● продвинутый | 2 | 7 | [2.4](book/2-sql/2.4-dates.md) | [разбор](solutions/5.1.md) |
| 5.2 | [Ранги и смещения: ROW_NUMBER, RANK, LAG, LEAD](book/5-bi/5.2-ranks.md) | ● продвинутый | 2,5 | 8 | [5.1](book/5-bi/5.1-windows.md) | [разбор](solutions/5.2.md) |
| 5.3 | [Рамка окна: ROWS, RANGE, GROUPS](book/5-bi/5.3-frames.md) | ● продвинутый | 2,5 | 8 | [5.2](book/5-bi/5.2-ranks.md) | [разбор](solutions/5.3.md) |
| 5.4 | [Воронки, когорты, LTV и CAC](book/5-bi/5.4-funnels-cohorts.md) · **веха:** Продуктовый аналитик | ● продвинутый | 2,5 | 8 | [5.3](book/5-bi/5.3-frames.md) | [разбор](solutions/5.4.md) |
| 5.5 | [Панель выручки и когорт: витрины для BI](book/5-bi/5.5-revenue-dashboard.md) · **веха:** BI-инженер | ● продвинутый | 4 | 11 | [5.4](book/5-bi/5.4-funnels-cohorts.md), [3.5](book/3-write/3.5-views.md) | [разбор](solutions/5.5.md) |

### Часть 6 · Инженерия данных

Иерархии, JSONB, LATERAL, поиск по тексту, загрузка, секции, ETL. Обзор части — [book/6-data/README.md](book/6-data/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-6--инженерия-данных).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 6.1 | [Иерархии: WITH RECURSIVE](book/6-data/6.1-recursive.md) | ● продвинутый | 3 | 8 | [2.3](book/2-sql/2.3-subqueries-cte.md) | [разбор](solutions/6.1.md) |
| 6.2 | [JSONB, массивы и UNNEST](book/6-data/6.2-jsonb-arrays.md) | ● продвинутый | 3,5 | 7 | [2.3](book/2-sql/2.3-subqueries-cte.md) | [разбор](solutions/6.2.md) |
| 6.3 | [LATERAL и JSON_TABLE: документ в строки](book/6-data/6.3-lateral-json-table.md) | ● продвинутый | 2 | 5 | [6.2](book/6-data/6.2-jsonb-arrays.md) | [разбор](solutions/6.3.md) |
| 6.4 | [Поиск по тексту: регулярные выражения и полнотекстовый поиск](book/6-data/6.4-text-search.md) | ● продвинутый | 2,5 | 6 | [2.3](book/2-sql/2.3-subqueries-cte.md), [4.3](book/4-tx/4.3-indexes-explain.md) | [разбор](solutions/6.4.md) |
| 6.5 | [Загрузка данных: COPY, UPSERT и обновление витрин](book/6-data/6.5-batch-load.md) | ● продвинутый | 4 | 10 | [6.3](book/6-data/6.3-lateral-json-table.md), [4.1](book/4-tx/4.1-transactions.md), [3.5](book/3-write/3.5-views.md) | [разбор](solutions/6.5.md) |
| 6.6 | [Секционирование таблиц: RANGE, LIST, HASH](book/6-data/6.6-partitioning.md) | ● продвинутый | 4,5 | 11 | [6.2](book/6-data/6.2-jsonb-arrays.md), [4.3](book/4-tx/4.3-indexes-explain.md) | [разбор](solutions/6.6.md) |
| 6.7 | [Конвейер ETL: от журнала событий до витрины](book/6-data/6.7-etl.md) · **веха:** Data-инженер | ● продвинутый | 6 | 10 | [6.6](book/6-data/6.6-partitioning.md), [6.5](book/6-data/6.5-batch-load.md) | [разбор](solutions/6.7.md) |

### Часть 7 · Разработка приложений

Фикстуры, функции и триггеры, надёжная запись, наблюдение за приложением, SQL из приложения, пул и миграции. Обзор части — [book/7-dev/README.md](book/7-dev/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-7--разработка-приложений).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 7.1 | [Фикстуры, сброс стенда и проверки ссылочной целостности](book/7-dev/7.1-fixtures.md) · **веха:** QA-инженер | ◐ средний | 3 | 8 | [4.1](book/4-tx/4.1-transactions.md), [2.3](book/2-sql/2.3-subqueries-cte.md) | [разбор](solutions/7.1.md) |
| 7.2 | [Функции и триггеры: устройство](book/7-dev/7.2-functions-triggers.md) | ● продвинутый | 2,5 | 5 | [4.1](book/4-tx/4.1-transactions.md), [2.4](book/2-sql/2.4-dates.md) | [разбор](solutions/7.2.md) |
| 7.3 | [Триггеры в деле: журнал изменений, страж перехода, UPSERT](book/7-dev/7.3-triggers-practice.md) | ● продвинутый | 2,5 | 5 | [7.2](book/7-dev/7.2-functions-triggers.md) | [разбор](solutions/7.3.md) |
| 7.4 | [Надёжная запись: повтор транзакций и гонки](book/7-dev/7.4-robust-crud.md) | ● продвинутый | 3 | 9 | [4.2](book/4-tx/4.2-locks-isolation.md), [4.3](book/4-tx/4.3-indexes-explain.md), [2.3](book/2-sql/2.3-subqueries-cte.md) | [разбор](solutions/7.4.md) |
| 7.5 | [Наблюдение за приложением: задержка p95/p99 и целостность](book/7-dev/7.5-dev-monitoring.md) | ● продвинутый | 3 | 8 | [7.4](book/7-dev/7.4-robust-crud.md) | [разбор](solutions/7.5.md) |
| 7.6 | [Драйвер: подключение, параметры, транзакции, ошибки и повторы](book/7-dev/7.6-app-sql.md) · **веха:** Backend-разработчик | ● продвинутый | 3 | 5 | [7.4](book/7-dev/7.4-robust-crud.md) | [разбор](solutions/7.6.md) |
| 7.7 | [Пул, тест без следа и миграции](book/7-dev/7.7-app-pool.md) | ● продвинутый | 2,5 | 5 | [7.6](book/7-dev/7.6-app-sql.md) | [разбор](solutions/7.7.md) |

### Часть 8 · Администрирование

Глубокий разбор плана и статистика, очистка, диагностика, репликация, копии и восстановление на момент времени, память, блокировки и пул соединений, мониторинг. Обзор части — [book/8-admin/README.md](book/8-admin/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-8--администрирование).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 8.1 | [Глубокий разбор плана: EXPLAIN ANALYZE](book/8-admin/8.1-explain-analyze.md) | ● продвинутый | 4,5 | 12 | [6.3](book/6-data/6.3-lateral-json-table.md), [6.6](book/6-data/6.6-partitioning.md), [2.4](book/2-sql/2.4-dates.md) | [разбор](solutions/8.1.md) |
| 8.2 | [Обслуживание: VACUUM и раздувание таблиц](book/8-admin/8.2-vacuum-bloat.md) | ● продвинутый | 4 | 10 | [8.1](book/8-admin/8.1-explain-analyze.md), [5.2](book/5-bi/5.2-ranks.md), [4.2](book/4-tx/4.2-locks-isolation.md) | [разбор](solutions/8.2.md) |
| 8.3 | [Диагностика: pg_stat_activity и зависшие сессии](book/8-admin/8.3-diagnostics.md) | ● продвинутый | 3,5 | 9 | [8.2](book/8-admin/8.2-vacuum-bloat.md) | [разбор](solutions/8.3.md) |
| 8.4 | [Репликация и резервное копирование](book/8-admin/8.4-replication-backup.md) | ● продвинутый | 4 | 10 | [8.3](book/8-admin/8.3-diagnostics.md) | [разбор](solutions/8.4.md) |
| 8.5 | [Память и планировщик: work_mem, shared_buffers, стоимости](book/8-admin/8.5-dba-tuning.md) | ● продвинутый | 3 | 5 | [8.3](book/8-admin/8.3-diagnostics.md) | [разбор](solutions/8.5.md) |
| 8.6 | [Взаимоблокировки, соединения и пул](book/8-admin/8.6-deadlocks-connections.md) | ● продвинутый | 3 | 7 | [8.5](book/8-admin/8.5-dba-tuning.md) | [разбор](solutions/8.6.md) |
| 8.7 | [Мониторинг сервера: счётчики, TPS, кэш и учёт запросов](book/8-admin/8.7-dba-monitoring.md) | ● продвинутый | 4 | 6 | [8.6](book/8-admin/8.6-deadlocks-connections.md) | [разбор](solutions/8.7.md) |
| 8.8 | [Панель дежурного: временные файлы, ожидания и блокировки](book/8-admin/8.8-dba-dashboard.md) · **веха:** Администратор баз данных | ● продвинутый | 3 | 6 | [8.7](book/8-admin/8.7-dba-monitoring.md), [8.4](book/8-admin/8.4-replication-backup.md) | [разбор](solutions/8.8.md) |
| 8.9 | [Восстановление на момент времени: архив журнала и PITR](book/8-admin/8.9-point-in-time.md) | ● продвинутый | 2 | 6 | [8.4](book/8-admin/8.4-replication-backup.md) | [разбор](solutions/8.9.md) |

### Часть 9 · Безопасность

Вход на сервер, роли и права, политики изоляции строк, инъекции, шифрование, аудит, периметр доступа. Обзор части — [book/9-sec/README.md](book/9-sec/README.md), в оглавлении — [СОДЕРЖАНИЕ.md](СОДЕРЖАНИЕ.md#часть-9--безопасность).

| Узел | Название | Уровень | Часы | Задач | Требует | Разбор |
|---|---|---|---:|---:|---|---|
| 9.0 | [Вход на сервер: pg_hba.conf, пароли и TLS](book/9-sec/9.0-server-access.md) | ● продвинутый | 2,5 | 5 | [1.6](book/1-core/1.6-joins.md) | [разбор](solutions/9.0.md) |
| 9.1 | [Управление доступом: CREATE ROLE, GRANT, REVOKE](book/9-sec/9.1-dcl.md) | ◐ средний | 3,5 | 9 | [1.6](book/1-core/1.6-joins.md) | [разбор](solutions/9.1.md) |
| 9.2 | [Row-Level Security: политики изоляции строк](book/9-sec/9.2-rls.md) | ● продвинутый | 3,5 | 8 | [9.1](book/9-sec/9.1-dcl.md), [4.1](book/4-tx/4.1-transactions.md), [2.3](book/2-sql/2.3-subqueries-cte.md) | [разбор](solutions/9.2.md) |
| 9.3 | [Защита от инъекций: подготовленные выражения](book/9-sec/9.3-injections.md) | ● продвинутый | 3 | 7 | [9.2](book/9-sec/9.2-rls.md), [7.2](book/7-dev/7.2-functions-triggers.md) | [разбор](solutions/9.3.md) |
| 9.4 | [Криптография: pgcrypto и маскирование персональных данных](book/9-sec/9.4-pgcrypto.md) | ● продвинутый | 3,5 | 10 | [9.3](book/9-sec/9.3-injections.md) | [разбор](solutions/9.4.md) |
| 9.5 | [Журнал аудита сервера: pgaudit](book/9-sec/9.5-pgaudit.md) | ● продвинутый | 3 | 8 | [9.4](book/9-sec/9.4-pgcrypto.md), [7.3](book/7-dev/7.3-triggers-practice.md) | [разбор](solutions/9.5.md) |
| 9.6 | [Аудит триггерами и SECURITY DEFINER](book/9-sec/9.6-audit-triggers.md) | ● продвинутый | 3 | 8 | [9.5](book/9-sec/9.5-pgaudit.md) | [разбор](solutions/9.6.md) |
| 9.7 | [Периметр доступа: RLS, маски и пути обхода](book/9-sec/9.7-rls-perimeter.md) | ● продвинутый | 3 | 6 | [9.6](book/9-sec/9.6-audit-triggers.md), [3.5](book/3-write/3.5-views.md), [4.3](book/4-tx/4.3-indexes-explain.md), [9.0](book/9-sec/9.0-server-access.md) | [разбор](solutions/9.7.md) |
| 9.8 | [Панель инцидентов информационной безопасности](book/9-sec/9.8-incident-panel.md) · **веха:** Инженер по безопасности | ● продвинутый | 4 | 8 | [9.7](book/9-sec/9.7-rls-perimeter.md) | [разбор](solutions/9.8.md) |

## Маршруты по ролям

Маршрут роли — её веха и всё, что веха требует, в порядке чтения; часы — сумма оценок узлов маршрута. Узлы вне маршрута не обязательны. Что ещё нужно роли в книге и вне её — [СОДЕРЖАНИЕ.md, «Маршруты по ролям»](СОДЕРЖАНИЕ.md#маршруты-по-ролям).

| Роль | Веха | Узлов | Часов | Маршрут | «Коротко» |
|---|---|---:|---:|---|---|
| Продуктовый аналитик | [5.4 Воронки, когорты, LTV и CAC](book/5-bi/5.4-funnels-cohorts.md) | 15 | ≈ 36 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.4](book/2-sql/2.4-dates.md), [5.1](book/5-bi/5.1-windows.md)–[5.4](book/5-bi/5.4-funnels-cohorts.md) | [лист](short/route-product.md) |
| BI-инженер | [5.5 Панель выручки и когорт](book/5-bi/5.5-revenue-dashboard.md) | 18 | ≈ 46 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.4](book/2-sql/2.4-dates.md), [3.1](book/3-write/3.1-dml.md), [3.5](book/3-write/3.5-views.md), [5.1](book/5-bi/5.1-windows.md)–[5.5](book/5-bi/5.5-revenue-dashboard.md) | [лист](short/route-bi.md) |
| Data-инженер | [6.7 Конвейер ETL](book/6-data/6.7-etl.md) | 23 | ≈ 67 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.4](book/2-sql/2.4-dates.md), [3.1](book/3-write/3.1-dml.md)–[3.5](book/3-write/3.5-views.md), [4.1](book/4-tx/4.1-transactions.md), [4.3](book/4-tx/4.3-indexes-explain.md), [6.2](book/6-data/6.2-jsonb-arrays.md), [6.3](book/6-data/6.3-lateral-json-table.md), [6.5](book/6-data/6.5-batch-load.md)–[6.7](book/6-data/6.7-etl.md) | [лист](short/route-data.md) |
| QA-инженер | [7.1 Фикстуры, сброс стенда и проверки ссылочной целостности](book/7-dev/7.1-fixtures.md) | 16 | ≈ 40 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.3](book/2-sql/2.3-subqueries-cte.md), [3.1](book/3-write/3.1-dml.md)–[3.4](book/3-write/3.4-constraints.md), [4.1](book/4-tx/4.1-transactions.md), [7.1](book/7-dev/7.1-fixtures.md) | [лист](short/route-qa.md) |
| Backend-разработчик | [7.6 Драйвер](book/7-dev/7.6-app-sql.md) | 19 | ≈ 50 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.3](book/2-sql/2.3-subqueries-cte.md), [3.1](book/3-write/3.1-dml.md)–[3.4](book/3-write/3.4-constraints.md), [4.1](book/4-tx/4.1-transactions.md)–[4.3](book/4-tx/4.3-indexes-explain.md), [7.4](book/7-dev/7.4-robust-crud.md), [7.6](book/7-dev/7.6-app-sql.md) | [лист](short/route-backend.md) |
| Администратор баз данных | [8.8 Панель дежурного](book/8-admin/8.8-dba-dashboard.md) | 31 | ≈ 90 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.4](book/2-sql/2.4-dates.md), [3.1](book/3-write/3.1-dml.md)–[3.4](book/3-write/3.4-constraints.md), [4.1](book/4-tx/4.1-transactions.md)–[4.3](book/4-tx/4.3-indexes-explain.md), [5.1](book/5-bi/5.1-windows.md), [5.2](book/5-bi/5.2-ranks.md), [6.2](book/6-data/6.2-jsonb-arrays.md), [6.3](book/6-data/6.3-lateral-json-table.md), [6.6](book/6-data/6.6-partitioning.md), [8.1](book/8-admin/8.1-explain-analyze.md)–[8.8](book/8-admin/8.8-dba-dashboard.md) | [лист](short/route-dba.md) |
| Инженер по безопасности | [9.8 Панель инцидентов информационной безопасности](book/9-sec/9.8-incident-panel.md) | 29 | ≈ 81 | [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.4](book/2-sql/2.4-dates.md), [3.1](book/3-write/3.1-dml.md)–[3.5](book/3-write/3.5-views.md), [4.1](book/4-tx/4.1-transactions.md), [4.3](book/4-tx/4.3-indexes-explain.md), [7.2](book/7-dev/7.2-functions-triggers.md), [7.3](book/7-dev/7.3-triggers-practice.md), [9.0](book/9-sec/9.0-server-access.md)–[9.8](book/9-sec/9.8-incident-panel.md) | [лист](short/route-sec.md) |

**Вводный курс** — 19 узлов первых двух уровней из частей основ: [1.0](book/1-core/1.0-data-model.md)–[1.6](book/1-core/1.6-joins.md), [2.1](book/2-sql/2.1-full-cross-union.md)–[2.4](book/2-sql/2.4-dates.md), [3.1](book/3-write/3.1-dml.md)–[3.6](book/3-write/3.6-schema-design.md), [4.1](book/4-tx/4.1-transactions.md), [4.3](book/4-tx/4.3-indexes-explain.md), ≈ 50 ч; итоговая работа — последняя задача узла 4.3 (раздел 4.3.16). Итоги — [short/intro.md](short/intro.md).

## Стенды

Узлы, которые нельзя показать на книжном сервере `meridian-pg`, идут на учебных стендах — отдельных контейнерах, которые `meridian-pg` не трогают:

| Стенд | Узлы | Что на нём | Контейнеры | Интернет |
|---|---|---|---|---|
| [`replication`](lab/README.md#стенд-replication) | [8.4](book/8-admin/8.4-replication-backup.md), [8.9](book/8-admin/8.9-point-in-time.md) | Репликация, резервные копии и восстановление | `mer-a`, `mer-b`, `mer-c` | не нужен |
| [`pool`](lab/README.md#стенд-pool) | [8.6](book/8-admin/8.6-deadlocks-connections.md) | Пул соединений: PgBouncer и места на сервере | `mer-pool` | нужен |
| [`stats`](lab/README.md#стенд-stats) | [8.7](book/8-admin/8.7-dba-monitoring.md) | Учёт запросов: pg_stat_statements | `mer-stats` | не нужен |
| [`access`](lab/README.md#стенд-access) | [9.0](book/9-sec/9.0-server-access.md) | Доступ к серверу: pg_hba.conf и TLS | `mer-access` | не нужен |
| [`audit`](lab/README.md#стенд-audit) | [9.5](book/9-sec/9.5-pgaudit.md) | Аудит через pgaudit | `mer-audit` | нужен |

Поднимает стенд `bash lab/<стенд>/up.sh`, убирает — `bash lab/<стенд>/down.sh`. Нужны Docker и bash; в Windows — Git Bash. Порты, сеть и скрипты опытов — [lab/README.md](lab/README.md).

## Учиться с ИИ-тьютором

В репозиторий входит навык `pg-skilltree-tutor` — ИИ-тьютор по этой книге. Он подбирает узлы под роль и время, объясняет главу по её тексту, даёт подсказки к задачам и проверяет вас вопросами «Проверьте себя».

* **Claude Code.** Откройте папку репозитория и вызовите навык командой `/pg-skilltree-tutor` или просто задайте вопрос по книге. Навык — [.claude/skills/pg-skilltree-tutor/SKILL.md](.claude/skills/pg-skilltree-tutor/SKILL.md).
* **Codex.** Тот же навык — [.agents/skills/pg-skilltree-tutor/SKILL.md](.agents/skills/pg-skilltree-tutor/SKILL.md); вызов — `$pg-skilltree-tutor`.
* Если навык не виден, перезапустите Claude Code или Codex из корня репозитория: навыки читаются при запуске.

Правила тьютора:

1. Выводы не выдумывает: показывает вывод, только если выполнил запрос на вашем сервере (с вашего согласия) или цитирует книгу с узлом и разделом; иначе прямо говорит, что запрос не выполнялся.
2. Базу `meridian` разрушительно не меняет: только `BEGIN … ROLLBACK` или копия из шаблона `meridian_tpl`.
3. Разборы из `solutions/` без вашей просьбы не открывает — даёт подсказку к следующему шагу.
4. Проверяет по вопросам «Проверьте себя», по одному.
5. Маршрут строит по ролям и по часам из оглавления.
6. Отвечает на вашем языке.

Примеры запросов:

* «Я прошёл вводный курс. Что дальше по маршруту роли „BI-инженер“ и сколько это часов?»
* «Спроси меня по вопросам „Проверьте себя“ узла 5.4, по одному.»
* «Подскажи первый шаг задачи 3 узла 1.3, без решения.»
* «Что значит ошибка `40001` и где она разобрана?»

## Курсы

Три курса по рабочим программам дисциплин (РПД); университет — «МИРЭА — Российский технологический университет». Практические занятия, лекции и экзаменационные вопросы сопоставлены с узлами, разделами и задачами книги. Материал, которого в книге пока нет, каждый курс перечисляет отдельно — в разделе «В плане книги», без ссылок. Подробнее — [courses/README.md](courses/README.md).

| Курс | Дисциплина | Направление и квалификация | Курс и семестр | Узлов книги |
|---|---|---|---|---:|
| [ПСМД](courses/psmd/README.md) | Программные средства манипулирования данными | 09.03.02 Информационные системы и технологии, бакалавр | 3-й курс, 5-й семестр | 33 |
| [КССУБД](courses/kssubd/README.md) | Клиент-серверные системы управления банком данных | 10.05.05 Безопасность информационных технологий в правоохранительной сфере, специалист по защите информации | 3-й курс, 6-й семестр | 32 |
| [РСПОД](courses/rspod/README.md) | Распределённые системы и потоковая обработка данных | 09.04.02 Информационные системы и технологии, магистр | 2-й курс магистратуры, 3-й семестр | 24 + 19 вместо материала из плана книги |

## Прогресс

Скопируйте список в свою заметку или в issue своей копии репозитория и отмечайте узлы. Узел пройден, когда блоки главы выполнены по порядку вместе с «Уборкой», а вопросы «Проверьте себя» и задачи решены и сверены с разбором.

```markdown
**Часть 1 · Основы**

- [ ] 1.0 Как устроены данные: таблица, строка, ключ, первый запрос
- [ ] 1.1 Порядок и порции выдачи: AS, ORDER BY, LIMIT
- [ ] 1.2 Фильтры условий: WHERE, AND, OR, NOT, BETWEEN, IN
- [ ] 1.3 Шаблоны LIKE, строковые функции, DISTINCT и NULL
- [ ] 1.4 Агрегатные функции и приведение типов: COUNT, SUM, AVG, MIN, MAX, CAST
- [ ] 1.5 Группировка данных: GROUP BY, HAVING
- [ ] 1.6 Соединение таблиц: INNER JOIN, LEFT JOIN

**Часть 2 · Сложные запросы**

- [ ] 2.1 FULL и CROSS JOIN, UNION
- [ ] 2.2 Условия в выражениях: CASE, COALESCE
- [ ] 2.3 Подзапросы и CTE
- [ ] 2.4 Даты и время: DATE_TRUNC, AGE, INTERVAL

**Часть 3 · Изменение данных и структура**

- [ ] 3.1 Изменение данных: INSERT, UPDATE, DELETE, RETURNING
- [ ] 3.2 Вставить или обновить: UPSERT и MERGE
- [ ] 3.3 Структура: CREATE, ALTER, TRUNCATE
- [ ] 3.4 Ограничения: PRIMARY KEY, FOREIGN KEY, UNIQUE, CHECK
- [ ] 3.5 Представления: обычные, материализованные, обновляемые
- [ ] 3.6 Проектирование схемы: сущности, связи, нормальные формы

**Часть 4 · Транзакции и индексы**

- [ ] 4.1 Транзакции: BEGIN, COMMIT, ROLLBACK, SAVEPOINT
- [ ] 4.2 Блокировки и уровни изоляции: FOR UPDATE
- [ ] 4.3 Индексы и EXPLAIN: B-Tree, Seq Scan против Index Scan

**Часть 5 · Аналитика**

- [ ] 5.1 Оконные функции: OVER, PARTITION BY
- [ ] 5.2 Ранги и смещения: ROW_NUMBER, RANK, LAG, LEAD
- [ ] 5.3 Рамка окна: ROWS, RANGE, GROUPS
- [ ] 5.4 Воронки, когорты, LTV и CAC
- [ ] 5.5 Панель выручки и когорт: витрины для BI

**Часть 6 · Инженерия данных**

- [ ] 6.1 Иерархии: WITH RECURSIVE
- [ ] 6.2 JSONB, массивы и UNNEST
- [ ] 6.3 LATERAL и JSON_TABLE: документ в строки
- [ ] 6.4 Поиск по тексту: регулярные выражения и полнотекстовый поиск
- [ ] 6.5 Загрузка данных: COPY, UPSERT и обновление витрин
- [ ] 6.6 Секционирование таблиц: RANGE, LIST, HASH
- [ ] 6.7 Конвейер ETL: от журнала событий до витрины

**Часть 7 · Разработка приложений**

- [ ] 7.1 Фикстуры, сброс стенда и проверки ссылочной целостности
- [ ] 7.2 Функции и триггеры: устройство
- [ ] 7.3 Триггеры в деле: журнал изменений, страж перехода, UPSERT
- [ ] 7.4 Надёжная запись: повтор транзакций и гонки
- [ ] 7.5 Наблюдение за приложением: задержка p95/p99 и целостность
- [ ] 7.6 Драйвер: подключение, параметры, транзакции, ошибки и повторы
- [ ] 7.7 Пул, тест без следа и миграции

**Часть 8 · Администрирование**

- [ ] 8.1 Глубокий разбор плана: EXPLAIN ANALYZE
- [ ] 8.2 Обслуживание: VACUUM и раздувание таблиц
- [ ] 8.3 Диагностика: pg_stat_activity и зависшие сессии
- [ ] 8.4 Репликация и резервное копирование
- [ ] 8.5 Память и планировщик: work_mem, shared_buffers, стоимости
- [ ] 8.6 Взаимоблокировки, соединения и пул
- [ ] 8.7 Мониторинг сервера: счётчики, TPS, кэш и учёт запросов
- [ ] 8.8 Панель дежурного: временные файлы, ожидания и блокировки
- [ ] 8.9 Восстановление на момент времени: архив журнала и PITR

**Часть 9 · Безопасность**

- [ ] 9.0 Вход на сервер: pg_hba.conf, пароли и TLS
- [ ] 9.1 Управление доступом: CREATE ROLE, GRANT, REVOKE
- [ ] 9.2 Row-Level Security: политики изоляции строк
- [ ] 9.3 Защита от инъекций: подготовленные выражения
- [ ] 9.4 Криптография: pgcrypto и маскирование персональных данных
- [ ] 9.5 Журнал аудита сервера: pgaudit
- [ ] 9.6 Аудит триггерами и SECURITY DEFINER
- [ ] 9.7 Периметр доступа: RLS, маски и пути обхода
- [ ] 9.8 Панель инцидентов информационной безопасности
```

## Структура репозитория

```text
README.md                           этот файл
ПРЕДИСЛОВИЕ.md                      для кого книга, первый час, как читать вывод
СОДЕРЖАНИЕ.md                       оглавление по частям и маршруты по ролям
РАБОЧЕЕ-МЕСТО.md                    свой сервер без Docker, графический клиент
БАЗА-МЕРИДИАН.md                    таблицы, ключи и связи учебной базы
ГЛОССАРИЙ.md                        термины, функции и команды psql
КОДЫ-ОШИБОК.md                      коды SQLSTATE из книги
КОРОТКО.md                          итоги узлов на одном листе
book/README.md                      список частей
book/<часть>/                       главы: 1-core … 9-sec, в каждой папке README.md — обзор части
book/img/                           рисунки глав
solutions/                          разборы, по файлу на узел; README.md — список
short/                              «Коротко» по частям, вводному курсу и ролям
lab/<стенд>/                        стенды: up.sh, down.sh, steps/; README.md — обзор
schema/                             база «Меридиан»: схема, справочники, потоки, feeds/, fixtures/
docker-compose.yml                  сервер PostgreSQL 18 с базой — docker compose up -d
initdb/                             загрузка базы при первом запуске контейнера
dump/meridian.sql                   те же данные одним файлом pg_dump
docs/                               ER-схемы базы
courses/                            курсы по рабочим программам дисциплин
.claude/skills/pg-skilltree-tutor/  тьютор для Claude Code
.agents/skills/pg-skilltree-tutor/  тот же тьютор для Codex
CLAUDE.md, AGENTS.md                правила для ИИ-агентов
CONTRIBUTING.md                     как сообщить об ошибке и предложить правку
CHANGELOG.md                        журнал изменений
LICENSE                             лицензии: текст — CC BY-NC-SA 4.0, код — MIT
.github/                            шаблоны issue и pull request, проверка validate.yml
scripts/                            validate.py, db_smoke.sh, db_expected.txt
```

## Скачать PDF, DOCX, HTML

Готовые файлы книги — PDF, DOCX и HTML-издание архивом — на странице [Releases](https://github.com/Kotilevets/postgresql-skill-tree/releases). В HTML-издании номера разделов и узлов — ссылки: распакуйте архив и откройте `index.html`. В самом репозитории этих файлов нет: их текст — тот же, что в `book/`, `solutions/` и справочниках.

## Участие

Нашли ошибку — откройте issue по шаблону «Ошибка в книге»: узел и раздел, команду, вывод целиком и ответ `SELECT version();`. Что законно расходится с книгой (номера процессов и транзакций, метки времени, длительности), разобрано в приложении [«Рабочее место»](РАБОЧЕЕ-МЕСТО.md#что-у-вас-выйдет-иначе-и-почему).

Тексты глав, разборов и справочников — копия источника книги: правку из pull request автор переносит в источник, и репозиторий пересобирается. Перед pull request запустите `python3 scripts/validate.py`. Подробнее — [CONTRIBUTING.md](CONTRIBUTING.md).

* Открыть issue по шаблону: [выбрать шаблон](https://github.com/Kotilevets/postgresql-skill-tree/issues/new/choose).
* Документация PostgreSQL 18: [postgresql.org/docs/18](https://www.postgresql.org/docs/18/).

## Лицензия

* **Текст** (© 2026 Kotilevets, Creative Commons «Атрибуция — Некоммерческое использование — На тех же условиях» 4.0 Международная) — [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.ru):
  * главы — `book/<часть>/<узел>-<ключ>.md`;
  * рисунки глав — `book/img/`;
  * разборы вопросов и задач — `solutions/<узел>.md`;
  * итоги «Коротко» — `short/`, `КОРОТКО.md`;
  * предисловие, оглавление, приложение и справочники — `ПРЕДИСЛОВИЕ.md`, `СОДЕРЖАНИЕ.md`, `РАБОЧЕЕ-МЕСТО.md`, `БАЗА-МЕРИДИАН.md`, `ГЛОССАРИЙ.md`, `КОДЫ-ОШИБОК.md`;
  * остальные тексты репозитория — `README.md`, `book/README.md`, `book/<часть>/README.md`, `solutions/README.md`, `courses/`, `CONTRIBUTING.md`, `CHANGELOG.md`, `CLAUDE.md`, `AGENTS.md`, `.claude/skills/pg-skilltree-tutor/`, `.agents/skills/pg-skilltree-tutor/`;
  * ER-схемы базы — `docs/`.
* **Код, база и стенды** (Copyright (c) 2026 Kotilevets) — MIT:
  * база «Меридиан» — `schema/`, `dump/`, `initdb/`, `docker-compose.yml`;
  * учебные стенды — `lab/`;
  * скрипты и проверки — `scripts/`, `.github/`.

При использовании текста укажите источник: «PostgreSQL. Дерево навыков», © 2026 Kotilevets, https://github.com/Kotilevets/postgresql-skill-tree, лицензия CC BY-NC-SA 4.0.

Названия дисциплин, занятий и компетенций и экзаменационные вопросы в `courses/` цитируются по рабочим программам дисциплин университета; права на них принадлежат университету, и лицензии этого репозитория на них не распространяются.

Что под какой лицензией, ссылка на официальный текст CC BY-NC-SA 4.0 и полный текст MIT — в файле [LICENSE](LICENSE).

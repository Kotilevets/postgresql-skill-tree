# Учебные стенды

Узлы, которые нельзя показать на книжном сервере `meridian-pg`, идут на стендах — отдельных контейнерах на том же образе `postgres:18`. Стенды `meridian-pg` не трогают. Зачем нужен каждый, сказано в предисловии, раздел [«Расширения и стенды»](../ПРЕДИСЛОВИЕ.md#расширения-и-стенды-узлы-83-84-86-87-89-90-95).

| Стенд | Узлы | Контейнеры | Порты | Интернет | Поднять | Убрать |
|---|---|---|---|---|---|---|
| [`replication`](#стенд-replication) | [8.4](../book/8-admin/8.4-replication-backup.md), [8.9](../book/8-admin/8.9-point-in-time.md) | `mer-a`, `mer-b`, `mer-c` | 55440, 55441, 55442 | не нужен | `lab/replication/up.sh` | `lab/replication/down.sh` |
| [`pool`](#стенд-pool) | [8.6](../book/8-admin/8.6-deadlocks-connections.md) | `mer-pool` | не открыты | нужен | `lab/pool/up.sh` | `lab/pool/down.sh` |
| [`stats`](#стенд-stats) | [8.7](../book/8-admin/8.7-dba-monitoring.md) | `mer-stats` | не открыты | не нужен | `lab/stats/up.sh` | `lab/stats/down.sh` |
| [`access`](#стенд-access) | [9.0](../book/9-sec/9.0-server-access.md) | `mer-access` | не открыты | не нужен | `lab/access/up.sh` | `lab/access/down.sh` |
| [`audit`](#стенд-audit) | [9.5](../book/9-sec/9.5-pgaudit.md) | `mer-audit` | 55443 | нужен | `lab/audit/up.sh` | `lab/audit/down.sh` |

Порты открыты только для 127.0.0.1 — с этой машины.

## Как работать со стендами

* Нужны Docker и bash; в Windows — Git Bash, варианта скриптов для PowerShell нет. Команды ниже — из корня репозитория.
* Команды стендов, напечатанные в главах, в Git Bash выполняйте после `export MSYS_NO_PATHCONV=1` — в каждом новом окне заново: иначе Git Bash превратит путь вида `/tmp/…` или `/var/…` в путь Windows.
* Каждый вывод стенда печатает скрипт из `lab/<стенд>/steps/`. Строки вывода, начинающиеся с `--`, — подписи самого скрипта.
* Вывод стенда есть только в разделах и задачах, названных у каждого стенда ниже в строке «на стенде идут», остальное в этих узлах идёт на обычной базе. Без стендов узлы читаются как описание с настоящими выводами.

### Повторный запуск и удаление данных

Сначала проверьте, что свободны имена из таблицы. Для репликации нужны также
сеть `mer-net` и имя временной реплики `mer-d`. На одном сервере Docker может
работать только один экземпляр каждого стенда. У каждого контейнера и сети
есть метка стенда, зависящая от пути к копии репозитория.

* При занятом имени `up.sh` останавливается и сохраняет прежний стенд. Если
  нужен чистый стенд и данные можно удалить, запустите `down.sh` из той же
  копии репозитория, затем снова `up.sh`. Сделайте это и перед переносом папки.
* `down.sh` проверяет метки всех ресурсов перед удалением. Если метка чужая
  или отсутствует (например, у старой версии стенда), уточните у владельца,
  можно ли освободить имя. Скрипт такой ресурс не удаляет.
* При ошибке запуска скрипт убирает ресурсы, которые сам успел создать.
  Опыты с временной репликой убирают `mer-d` при выходе. После аварийного
  прерывания сначала проверьте, не идёт ли другой опыт с той же репликой.

## Стенд replication

**Репликация, резервные копии и восстановление.** Узлы [8.4 Репликация и резервное копирование](../book/8-admin/8.4-replication-backup.md), [8.9 Восстановление на момент времени](../book/8-admin/8.9-point-in-time.md); на стенде идут 8.4 (8.4.3–8.4.11, задачи 1–8 и 10); 8.9 (8.9.3–8.9.5, задачи 2 и 6).

| Что | Как |
|---|---|
| Контейнеры | `mer-a`, `mer-b`, `mer-c` |
| Порты | 55440, 55441, 55442 — только для 127.0.0.1 |
| Интернет | не нужен; у стенда своя сеть Docker `mer-net` |
| Поднять | `bash lab/replication/up.sh` |
| Убрать | `bash lab/replication/down.sh` — удаляет контейнеры вместе с их томами (`docker rm -fv`); `meridian-pg` не трогает |
| Скрипты опытов | `lab/replication/steps/` — 29 файлов, список ниже |
| Описание | [lab/replication/README.md](replication/README.md) |

✅ Готово, если в последней таблице вывода `bash lab/replication/up.sh` — `pg_stat_replication` сервера `mer-a` — у `mer_b` и `mer_c` в столбце `state` стоит `streaming`. Если за 30 проверок хотя бы одна из двух реплик не подключилась, скрипт выводит её имя и завершается с ошибкой.

<details>
<summary><b>Скрипты опытов: lab/replication/steps/</b></summary>

`01-topology.sh`, `02-standby-view.sh`, `03-write-propagates.sh`, `04-standby-readonly.sh`, `05-slots.sh`, `06-sync.sh`, `08-dump-restore.sh`, `09-incremental.sh`, `10-dump-stats.sh`, `11-new-standby.sh`, `12-promote.sh`, `13-standby-refused.sh`, `14-pitr.sh`, `15-globals.sh`, `16-pitr-pause.sh`, `17-archiver-fails.sh`, `18-standby-restart.sh`, `19-lag.sh`, `20-task1.sh`, `20-task2.sh`, `20-task3.sh`, `20-task4.sh`, `20-task5.sh`, `20-task6.sh`, `20-task8-summaries.sh`, `20-task8.sh`, `21-pitr-return.sh`, `22-slot-retained.sh`, `23-restore-table.sh`

</details>

## Стенд pool

**Пул соединений: PgBouncer и места на сервере.** Узел [8.6 Взаимоблокировки, соединения и пул](../book/8-admin/8.6-deadlocks-connections.md); на стенде идут 8.6 (8.6.4–8.6.6).

| Что | Как |
|---|---|
| Контейнеры | `mer-pool` |
| Порты | не открыты |
| Интернет | нужен: стенд при каждом подъёме скачивает `pgbouncer` |
| Поднять | `bash lab/pool/up.sh` |
| Убрать | `bash lab/pool/down.sh` — удаляет контейнеры вместе с их томами (`docker rm -fv`); `meridian-pg` не трогает |
| Скрипты опытов | `lab/pool/steps/` — 5 файлов, список ниже |

✅ Готово, если `bash lab/pool/up.sh` закончился без ошибки, и последняя строка его вывода начинается словами «стенд пула готов:».

<details>
<summary><b>Скрипты опытов: lab/pool/steps/</b></summary>

`01-slots.sh`, `02-session-mode.sh`, `03-transaction-mode.sh`, `04-role-limit.sh`, `05-idle-timeouts.sh`

</details>

## Стенд stats

**Учёт запросов: pg_stat_statements.** Узел [8.7 Мониторинг сервера](../book/8-admin/8.7-dba-monitoring.md); на стенде идут 8.7 (8.7.8, задача 6).

| Что | Как |
|---|---|
| Контейнеры | `mer-stats` |
| Порты | не открыты |
| Интернет | не нужен: у контейнера нет сети (`--network none`) |
| Поднять | `bash lab/stats/up.sh` |
| Убрать | `bash lab/stats/down.sh` — удаляет контейнеры вместе с их томами (`docker rm -fv`); `meridian-pg` не трогает |
| Скрипты опытов | `lab/stats/steps/` — 4 файла, список ниже |

✅ Готово, если `bash lab/stats/up.sh` закончился без ошибки, и последняя строка его вывода начинается словами «стенд учёта запросов готов:».

<details>
<summary><b>Скрипты опытов: lab/stats/steps/</b></summary>

`01-settings.sh`, `02-top.sh`, `03-task.sh`, `04-reset.sh`

</details>

## Стенд access

**Доступ к серверу: pg_hba.conf и TLS.** Узел [9.0 Вход на сервер](../book/9-sec/9.0-server-access.md); на стенде идут 9.0 (9.0.3–9.0.7, задача 5).

| Что | Как |
|---|---|
| Контейнеры | `mer-access` |
| Порты | не открыты |
| Интернет | не нужен: у контейнера нет сети (`--network none`) |
| Поднять | `bash lab/access/up.sh` |
| Убрать | `bash lab/access/down.sh` — удаляет контейнеры вместе с их томами (`docker rm -fv`); `meridian-pg` не трогает |
| Скрипты опытов | `lab/access/steps/` — 8 файлов, список ниже |

✅ Готово, если `bash lab/access/up.sh` закончился без ошибки, и последняя строка его вывода начинается словами «стенд доступа готов:».

<details>
<summary><b>Скрипты опытов: lab/access/steps/</b></summary>

`01-rules.sh`, `02-login.sh`, `03-wrong-password.sh`, `04-reject.sh`, `05-typo.sh`, `06-md5-secret.sh`, `07-tls.sh`, `08-db-rule.sh`

</details>

## Стенд audit

**Аудит через pgaudit.** Узел [9.5 Журнал аудита сервера](../book/9-sec/9.5-pgaudit.md); на стенде идут 9.5 (9.5.8–9.5.14, задачи 3–5).

| Что | Как |
|---|---|
| Контейнеры | `mer-audit` |
| Порты | 55443 — только для 127.0.0.1 |
| Интернет | нужен: стенд при каждом подъёме скачивает `postgresql-18-pgaudit` |
| Поднять | `bash lab/audit/up.sh` |
| Убрать | `bash lab/audit/down.sh` — удаляет контейнеры вместе с их томами (`docker rm -fv`); `meridian-pg` не трогает |
| Скрипты опытов | `lab/audit/steps/` — 11 файлов, список ниже |
| Описание | [lab/audit/README.md](audit/README.md) |

✅ Готово, если `bash lab/audit/up.sh` закончился без ошибки, и последняя строка его вывода начинается словами «стенд аудита готов:».

<details>
<summary><b>Скрипты опытов: lab/audit/steps/</b></summary>

`01-settings.sh`, `02-read.sh`, `03-write.sh`, `04-rollback.sh`, `05-ddl.sh`, `06-object.sh`, `07-who.sh`, `08-connections.sh`, `09-task3.sh`, `09-task4.sh`, `09-task5.sh`

</details>

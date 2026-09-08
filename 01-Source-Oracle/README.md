# 01 - Source: the Oracle Schema

The starting point of the migration: a small warehouse system with its logic in PL/SQL.

**This schema is an invented, typical example. It is not taken from any real system.** All names and all data are made up.

---

## Why It Looks Old

The code is written as legacy code on purpose. A migration never starts from clean, modern Oracle. It starts from what was found, and the old patterns are exactly the ones that are hard to translate. A source written in modern syntax would hide the work that this repository is about.

It runs on Oracle AI Database 26ai Free, because that is the version available as a free container. The code itself uses only old syntax, so nothing in it depends on the new version.

---

## Files

| File | What it creates |
|---|---|
| `01-Create-Schema.sql` | 8 tables (one of them temporary), 7 sequences, 4 indexes |
| `02-Triggers.sql` | 7 primary key triggers and 1 trigger that logs status changes |
| `03-Views.sql` | 4 reporting views |
| `04-Package-Specification.sql` | The public part of `PKG_WAREHOUSE` |
| `05-Package-Body.sql` | 4 functions and 8 procedures |
| `06-Seed-Data.sql` | 4240 rows in 7 tables |
| `07-Smoke-Test.sql` | 14 checks that call every routine of the package |

---

## Which Pattern Is Where, and Why It Matters

| Pattern | Where | Why it is here |
|---|---|---|
| `NUMBER` without precision | all tables | The target needs a precision, and the schema does not say which |
| `DATE` that holds a time | `order_date`, `last_count_date` and others | A SQL Server `DATE` would silently cut the time off |
| Unique constraint on an optional column | `tracking_number` | Oracle allows many `NULL` values, SQL Server only one |
| Sequence and `BEFORE INSERT` trigger | every permanent table | Two objects do the work of one column property |
| `FOR EACH ROW` trigger | `trg_shipping_orders_status` | SQL Server triggers run once per statement, not once per row |
| Global temporary table | `gtt_pick_candidates` | The definition is permanent, only the rows are private |
| Package with state | `g_last_order_id` | SQL Server has neither packages nor package variables |
| `PRAGMA AUTONOMOUS_TRANSACTION` | `log_event` | The log entry survives a rollback of the caller |
| Cursor loops | `allocate_order`, `close_completed_orders` | One can become a single query with some thought, the other easily |
| `WHEN NO_DATA_FOUND` | functions and procedures | In T-SQL an empty result raises no error |
| `WHEN OTHERS` | `allocate_order`, `allocate_open_orders` | It is not the same as a `CATCH` block |
| Sorting by a column with `NULL` | `last_count_date`, `priority` | Oracle sorts `NULL` last, SQL Server first, so other bins would be picked |
| `ROWNUM`, `NVL`, `DECODE`, `DUAL`, `\|\|` | package and views | Everyday syntax that changes |
| `(+)` joins | views | Legacy outer join |
| `CONNECT BY` | `vw_location_tree`, seed data | Becomes a recursive CTE, a different way of thinking |
| `MERGE` | `upsert_stock` | Exists in both databases and behaves differently |

---

## Planted Data

Clean data would make every comparison match and prove nothing. These values are in the data on purpose:

| Value | Rows |
|---|---|
| Weights whose decimals never end (a division by 3) | 10 |
| Descriptions with a letter outside ASCII | 12 |
| Lot numbers that end with a space | 30 |
| Notes that end with a space | 42 |
| Notes written as `''`, which Oracle stored as `NULL` | 30 |
| Customer references in lower case | 26 |
| Orders at exactly 00:00:00 | 12 |
| Orders without a priority | 85 |
| Stock rows without a count date | 72 |

Nothing is random. Every run creates the same rows.

---

## How to Run

The container is described here only once, the other folders use the same one. Choose your own passwords.

```bash
docker run -d --name oracle-warehouse \
  -e ORACLE_PASSWORD='<password>' -e APP_USER=WAREHOUSE_APP -e APP_USER_PASSWORD='<password>' \
  gvenzl/oracle-free:slim-faststart
```

Wait until `docker logs oracle-warehouse` shows `DATABASE IS READY TO USE`. Then, from the root of the repository:

```bash
tools/run-oracle.sh 01-Source-Oracle/0*.sql
```

**The first file drops the tables of an earlier run with all their data.**

The runner reads the password from the environment of the container and stops at the first SQL error. Expected result: 14 lines that start with `OK`, and no invalid objects.

---

## What to Notice

- **The smoke test runs before any translation.** Without it, a wrong result in the target could just as well be an old error of the source.
- **An invalid trigger or package does not stop SQL\*Plus.** It only prints a warning. That is why the files check `USER_ERRORS` and `USER_OBJECTS`.
- **`VW_LATE_ORDERS` depends on the current date**, so its number of rows changes from day to day. It must be compared on both sides on the same day.
- **`NULL || 5` is `'5'` in Oracle.** The seed file needs a separate branch to write a real `NULL`. `NULL + '5'` in SQL Server is `NULL`.

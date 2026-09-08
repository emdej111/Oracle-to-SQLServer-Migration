# 03 - Target: the Same System on SQL Server

The translated schema, code and data. Everything in this folder was run on SQL Server 2022, in the database `WarehouseOps`.

---

## Files

| File | Translates | Result |
|---|---|---|
| `01-Create-Database.sql` | - | Database with row versioning, schema `warehouse` |
| `02-Create-Schema.sql` | `01-Create-Schema.sql`, key triggers | 7 sequences, 7 tables, 5 indexes |
| `03-Status-Trigger.sql` | `02-Triggers.sql` | 1 trigger |
| `04-Views.sql` | `03-Views.sql` | 4 views |
| `05-Functions.sql` | `05-Package-Body.sql` | 4 functions |
| `06-Procedures.sql` | `04-Package-Specification.sql`, `05-Package-Body.sql` | 8 procedures |
| `07-Export-From-Oracle.sql` | - | Runs on Oracle, writes the rows as T-SQL |
| `08-Restart-Sequences.sql` | - | Moves the sequences behind the loaded keys |
| `09-Smoke-Test.sql` | `07-Smoke-Test.sql` | 24 checks |
| `transfer-data.sh` | - | Runs 07, loads the result and runs 08 |

---

## An Assumption, Not a Fact: the Weight

`ITEMS.UNIT_WEIGHT` holds up to 38 decimals in Oracle. The target column is `DECIMAL(12, 3)`. **Three decimals are my assumption.** How exactly a weight is kept is a business question, not a technical one. On a real project I would ask the client before the load, because freight costs or weight limits may depend on it.

What the choice changes, measured on the 120 items of the source:

| Decimals | Items whose weight changes | Largest change of one weight |
|---:|---:|---:|
| 0 | 114 | 0.5 |
| 1 | 106 | 0.05 |
| 2 | 10 | 0.00333333 |
| **3 (chosen)** | **10** | **0.00033333** |
| 4 | 10 | 0.00003333 |
| 6 | 10 | 0.00000033 |

- The 10 items appear in 151 of 1500 order lines. The largest difference in the weight of a whole order is 0.00333333.
- From 2 decimals on, the number of changed items stays at 10. Their decimals never end, so **no `DECIMAL` keeps them exactly**. More decimals make the difference smaller, not zero.
- The rounding stands in the export as `ROUND(q.unit_weight, 3)`, where it can be seen. Without it, SQL Server would round while loading and say nothing.

The other types are assumptions too, but they change no value in this data: ids and counters are `INT`, quantities `DECIMAL(12, 3)`, prices `DECIMAL(12, 2)`.

---

## Decisions

| Question | Choice | Why |
|---|---|---|
| Sequence and trigger | `SEQUENCE` in a default | The source reads the key before the insert, and existing keys load without `IDENTITY_INSERT`. For a new table `IDENTITY` would be simpler |
| Package | Schema `warehouse` | `GRANT EXECUTE ON SCHEMA::warehouse` replaces the grant on the package |
| Package variable | `SESSION_CONTEXT` | Also belongs to the session |
| Unique `tracking_number` | Filtered unique index | Oracle allows many `NULL` values in a unique constraint, SQL Server one. A normal constraint fails here with error 1505, *duplicate key value is (\<NULL\>)* |
| `DATE` | `DATETIME2(0)` | Keeps the time, in whole seconds |
| Collation | Default for the database, binary for codes | A binary database would also make the names of tables case sensitive |
| Empty text | `NULL` in the procedures, `CHECK` on the tables | An `''` written past the procedures fails instead of becoming a third state |
| Lots with a space at the end | Length added to the unique constraint | SQL Server ignores that space when it compares |
| Two nested loops in `allocate_order` | One query with running totals | Demand and supply are laid side by side, the overlap is the task |
| Loop in `close_completed_orders` | One `UPDATE` | Every order is independent |
| Loop in `allocate_open_orders` | **Stays a cursor** | Every order changes the stock for the next one, and one failure must not stop the rest |
| `ROWNUM` | `TOP` | `TOP` takes the first rows. `OFFSET FETCH` can also skip rows and is meant for pages |
| `MERGE` | `UPDATE`, then `INSERT` | `MERGE` needs `HOLDLOCK` to be safe with two sessions, and that is easy to forget |
| Global temporary table | Not needed | The query needs no table between its steps |

---

## What Behaves Differently

The translation is not identical. These differences are known and accepted:

| Situation | Oracle | SQL Server |
|---|---|---|
| Procedure called without a transaction | Nothing is final until the caller commits | Final as soon as the procedure ends |
| `allocate_order` fails inside a caller's transaction | The work of the caller is still there | **The whole transaction is rolled back** |
| `log_event`, then the caller rolls back | The entry stays | The entry disappears. The procedures therefore log after their own rollback |
| One order fails in `allocate_open_orders` | Its unfinished tasks stay | Its unfinished tasks are removed |
| Insert with `NULL` as the key | The trigger fills it | Error 515 |
| `get_order_status('SO-000401 ')`, with a space | `UNKNOWN` | `ALLOCATED` |

One weakness of the source was **not** repaired: `allocate_order` locks the order and not the stock, so two sessions could promise the same pieces to two orders. A repair changes behaviour, and a migration should not hide one. It belongs in a separate change.

---

## How to Run

You need the Oracle container with the data of folder [`01`](../01-Source-Oracle/) and a SQL Server container. Choose your own password.

```bash
docker run -e "ACCEPT_EULA=Y" -e "MSSQL_SA_PASSWORD=<password>" -e "MSSQL_PID=Developer" \
  -p 1433:1433 --name sql2022 -d mcr.microsoft.com/mssql/server:2022-latest
```

From the root of the repository:

```bash
tools/run-sqlserver.sh 03-Target-SQLServer/0[1-6]*.sql
03-Target-SQLServer/transfer-data.sh
tools/run-sqlserver.sh 03-Target-SQLServer/09-Smoke-Test.sql
```

**`02-Create-Schema.sql` drops the tables in `WarehouseOps` with all their data.** To repeat only the transfer, run files 02 to 06 first, because the tables have to be empty.

Expected result: 4240 exported rows and 24 lines that start with `OK`.

Every file sets the options it needs, so a plain `sqlcmd` works too:

```bash
cat 03-Target-SQLServer/04-Views.sql | docker exec -i sql2022 /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P '<password>' -C
```

---

## What to Notice

- **The load is all or nothing.** It was tested with one order missing from the export: the load stopped with error 547 and all tables stayed empty.
- **The filtered index has a price.** Every connection that writes to `ShippingOrders` needs `QUOTED_IDENTIFIER ON`. With `OFF`, which is the default of `sqlcmd`, an `UPDATE` fails with error 1934.
- **`DATETIME2(0)` rounds.** 23:59:59.6 becomes midnight of the next day. The defaults use `DATETRUNC`, because `SYSDATE` never does that.
- **A passed smoke test is not a verified migration.** It shows that the code works, not that it gives the same results as Oracle. That is the task of folder [`05`](../05-Verification/).

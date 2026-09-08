# 02 - Analysis: What Has to Change

The list of work, made before the first line is translated.

---

## The Result

| Object type | Mechanical | Decision | Dangerous | Total |
|---|---:|---:|---:|---:|
| Tables | 0 | 3 | 5 | 8 |
| Sequences | 0 | 7 | 0 | 7 |
| Triggers | 7 | 0 | 1 | 8 |
| Indexes | 4 | 0 | 0 | 4 |
| Views | 1 | 1 | 2 | 4 |
| Package | 0 | 1 | 0 | 1 |
| Package routines | 1 | 3 | 8 | 12 |
| **Total** | **13** | **15** | **16** | **44** |

An object belongs to the highest group that any part of it reaches. Indexes that belong to a constraint are counted with their table.

- **Mechanical:** one construct is replaced by another, without thinking.
- **Decision:** there are several ways, and one has to be chosen and explained.
- **Dangerous:** the obvious translation runs without an error and gives another result.

**The important number is 8 of 12 routines.** The tables look like the largest part of a migration, but the risk is in the code.

---

## Why This Comes First

The estimate of a migration comes from these numbers, and the total alone is misleading. Seven sequences need one decision. `ALLOCATE_ORDER` is one object and needs more work than all of them. No hours are given here, because nothing in this repository measured them.

The word *dangerous* is defined narrowly on purpose. A translation that fails with an error is not dangerous, somebody will notice it. The dangerous one passes every compilation and is found months later.

---

## Files

| File | Question it answers |
|---|---|
| `01-Pattern-Scan.sql` | Which Oracle constructs are used, and how often? |
| `02-Data-Profile.sql` | What do the columns really contain? |
| `03-Object-Classification.sql` | Which object is in which group, and is any object missing from the list? |

All three run on the Oracle side. They do not change any data. The third one creates two helper views and drops them at the end.

```bash
tools/run-oracle.sh 02-Analysis/0*.sql
```

---

## Group 1: Mechanical

| In the source | What happens in SQL Server | Risk |
|---|---|---|
| `NVL` (13 times) | `ISNULL` or `COALESCE` | Low. `ISNULL` takes the type and length of its first argument |
| `NVL2` (1) | `CASE` or `IIF` | Low |
| `SYSDATE` (5) | `SYSDATETIME()` | Low, if both servers use the same time zone |
| `FROM DUAL` (9) | Left out | None |
| `TRUNC` on a date (4) | `CAST(... AS DATE)` | Low |
| `(+)` (3) | `LEFT JOIN` | Low. The condition has to stay in `ON`, not move to `WHERE` |
| `RAISE_APPLICATION_ERROR` (6) | `THROW` with a number from 50000 | Low. The caller has to know the new numbers |
| 7 primary key triggers | Dropped, the key moves into a default | Low, after the sequence is decided |

## Group 2: Decision

| In the source | What happens in SQL Server | Risk |
|---|---|---|
| Package | Does not exist. Own schema with procedures, or a naming rule | Medium |
| Package variable `g_last_order_id` | `SESSION_CONTEXT`, or an output parameter | Medium |
| Package constants | No shared constants. Literals, a table or a function | Low |
| Sequence and trigger | `IDENTITY`, or `SEQUENCE` with a default | Medium. Decides how existing keys are loaded |
| `NUMBER` without precision | `INT`, `BIGINT` or `DECIMAL(p,s)`, column by column | Medium |
| `VARCHAR2` | `VARCHAR` or `NVARCHAR`, and which collation | Medium |
| Cursor loops (4) | Query over a set where possible, cursor where not | Medium |
| Global temporary table | `#table`, table variable, or no table at all | Low |
| `CONNECT BY` (1) | Recursive CTE | Medium. Another way of thinking, not only another syntax |
| `ROWNUM` (2) | `TOP` or `OFFSET FETCH` | Low, if the sort is taken over together with it |
| `FOR UPDATE` (2) | `UPDLOCK` hint inside a transaction | Medium |

## Group 3: Dangerous

| In the source | What happens in SQL Server | Risk |
|---|---|---|
| `''` is `NULL` | `''` is a value, so `IS NULL` no longer finds it | High |
| Text joined with `NULL` (15 uses of `\|\|`) | `+` returns `NULL` for the whole text | High |
| `DECODE` that searches for `NULL` | `CASE x WHEN NULL` never matches | High |
| `DATE` holds a time | `DATE` cuts it off without an error | High |
| `ORDER BY` on a column with `NULL` | `NULL` comes first instead of last | High. Other bins and other orders are chosen |
| `WHEN NO_DATA_FOUND` (5) | An empty result raises nothing, the variable keeps its old value | High. A missing row looks like a success |
| Autonomous transaction (1) | Does not exist, the log entry is rolled back too | High. The error disappears together with its trace |
| `FOR EACH ROW` trigger (1) | Runs once per statement | High. Only one row of a larger update would be logged |
| Transaction starts by itself | Every statement commits by itself | High. `ROLLBACK` no longer saves anything |
| `'LOT-08'` and `'LOT-08 '` are different | Equal, spaces at the end are ignored | High. Stock of two lots is mixed |
| Upper and lower case are different | Equal with the usual collation | High |
| `1/2` is `0.5` | `0`, if both numbers are `INT` | High. Appears only after `NUMBER` became `INT` |
| `MERGE` (1) | Same name, own rules and known defects | Medium |

This table is a forecast. Folders [`05`](../05-Verification/) and [`06`](../06-Traps/) test it on data.

---

## What the Data Says

The schema does not say which numbers are allowed in a `NUMBER` column. The profile does:

| Finding | Consequence for the target |
|---|---|
| All ids are whole numbers with at most 4 digits | `INT` is enough |
| `STOCK.QUANTITY` has 1 decimal, other quantities have none | All quantities need the same `DECIMAL`. With `INT`, half a unit would disappear |
| `ITEMS.UNIT_WEIGHT` has up to 38 decimals | Has to be rounded. The difference must be agreed on, not discovered |
| `STOCK.LAST_COUNT_DATE` has a time in 276 rows, none in 12, no value in 72 | `DATETIME2(0)`, and the sort needs a rule for `NULL` |
| `SHIPPING_ORDERS.TRACKING_NUMBER` is unique and 213 times `NULL` | A normal unique constraint would reject the load. Needs a filtered unique index |
| `ITEMS.DESCRIPTION` has 12 rows with letters outside ASCII | `NVARCHAR` |
| `SHIPPING_ORDERS.CUSTOMER_REF` has 26 values that differ from another one only in case | The column needs a case sensitive collation |
| `EVENT_LOG.MESSAGE` ends with a space in 67 rows | Nobody planned this. The text ends with a carrier, and for 67 orders the carrier is `NULL`. The space is harmless, but a translation with `+` would turn all 67 messages into `NULL`, see [trap 2](../06-Traps/README.md#trap-2) |

The last row shows why the data is measured and not only the schema.

---

## What to Notice

- **The classification is an opinion, the list of objects is not.** `03-Object-Classification.sql` compares the list with the Oracle dictionary, and an object that was forgotten appears as a row.
- **The scan finds text, not meaning.** It counts 4 uses of `ORDER BY`. That 3 of them depend on the position of `NULL` was found by reading.
- **Some rules belong to the project, not to an object.** Collation, empty text and the meaning of a transaction are decided once and then apply everywhere.

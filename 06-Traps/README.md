# 06 - Traps: Differences Without an Error

Thirteen differences between Oracle and SQL Server. Most of them raise no error, they only change the result.

Every trap has two files that run on the same data, one per database. Trap 13 needs two sessions at once and has its own folder. All results below are real output. Each trap was confirmed on the data of this schema.

---

## Overview

| # | Trap | Danger | Loud or silent |
|---:|---|---|---|
| 1 | [A space at the end](#trap-1) | High | Silent |
| 2 | [Joining text with `NULL`](#trap-2) | High | Silent |
| 3 | [`NULL` joined with a number](#trap-3) | High | Silent |
| 4 | [`UNIQUE` and `NULL`](#trap-4) | Low | Loud |
| 5 | [Empty text](#trap-5) | High | Silent |
| 6 | [An error in the transaction of somebody else](#trap-6) | High | Silent |
| 7 | [`NULL` in `ORDER BY`](#trap-7) | High | Silent |
| 8 | [Upper and lower case](#trap-8) | High | Silent |
| 9 | [Division of whole numbers](#trap-9) | High | Silent |
| 10 | [`DATE` with and without a time](#trap-10) | High | Silent |
| 11 | [`QUOTED_IDENTIFIER`](#trap-11) | Medium | Loud |
| 12 | [Autocommit](#trap-12) | High | Silent |
| 13 | [Readers and writers](#trap-13) | High | Silent, only waiting |

```bash
tools/run-oracle.sh 06-Traps/*-Oracle.sql
tools/run-sqlserver.sh 06-Traps/*-SQLServer.sql
06-Traps/13-Readers-And-Writers/run.sh
```

The last command needs about 20 seconds. It switches `READ_COMMITTED_SNAPSHOT` off for a moment, only in `WarehouseOps`, and on again at the end.

The files leave the data as it was. The queries that find these traps in an unknown database are in folder [`07`](../07-What-I-Would-Check/).

---

<a id="trap-1"></a>

## 1. A space at the end

**Danger: High.** Stock of two lots is added up, or an order is found that should not exist. The result looks normal.

SQL Server fills the shorter text with spaces before it compares. The collation does not matter, the binary one does the same. `LEN` ignores the space too, only `DATALENGTH` counts it.

**Oracle** ([`01-Trailing-Space-Oracle.sql`](01-Trailing-Space-Oracle.sql))

Search for 'SO-000401 ':

| ROWSFOUND |
|---|
| 0 |

Stock of the lots 04:

| LOT | TEXTLENGTH | STOCKROWS |
|---|---|---|
| [LOT-04] | 6 | 10 |
| [LOT-04 ] | 7 | 10 |

**SQL Server** ([`01-Trailing-Space-SQLServer.sql`](01-Trailing-Space-SQLServer.sql))

Search for 'SO-000401 ':

| RowsFound |
|---|
| 1 |

Stock of the lots 04:

| Lot | TextLength | StockRows |
|---|---|---|
| [LOT-04] | 6 | 20 |

The same with DATALENGTH:

| Lot | TextLength | StockRows |
|---|---|---|
| [LOT-04] | 6 | 10 |
| [LOT-04 ] | 7 | 10 |

**What to do:** Compare `DATALENGTH` as well, as `usp_UpsertStock` does, or clean the data before the load. Cleaning is a decision of the data owner.

**How to find it before production:** Count the values that end with a space in every text column. Here: 30 lots, 42 notes and 67 log messages.

---

<a id="trap-2"></a>

## 2. Joining text with `NULL`

**Danger: High.** Not only the missing part is lost, but the whole text. In a log this is noticed when somebody needs the entry.

The 67 messages are the best example in this repository. The carrier of these orders is `NULL`. In Oracle the message only ends with a space. With `+` in SQL Server **the complete message would be `NULL`**, including the order number that was known.

`+` is an operator, and an operator with an unknown operand gives an unknown result. `CONCAT` is a function that turns every `NULL` into an empty text before it joins. That is what `||` does in Oracle, so `CONCAT` returns the same 387 messages, character by character.

**Oracle** ([`02-Text-With-Null-Oracle.sql`](02-Text-With-Null-Oracle.sql))

The 387 messages:

| MESSAGES | MESSAGESNULL | ENDWITHSPACE |
|---|---|---|
| 387 | 0 | 67 |

Two examples:

| ORDERNUMBER | MESSAGE |
|---|---|
| SO-000004 | [Order SO-000004 shipped with STD] |
| SO-000005 | [Order SO-000005 shipped with ] |

**SQL Server** ([`02-Text-With-Null-SQLServer.sql`](02-Text-With-Null-SQLServer.sql))

The 387 messages:

| Method | Messages | MessagesNull | EndWithSpace |
|---|---|---|---|
| with + | 387 | 67 | 0 |
| with CONCAT | 387 | 0 | 67 |

Two examples:

| OrderNumber | WithPlus | WithConcat |
|---|---|---|
| SO-000004 | [Order SO-000004 shipped with STD] | [Order SO-000004 shipped with STD] |
| SO-000005 | `NULL` | [Order SO-000005 shipped with ] |

Compared with the loaded messages:

| EqualMessages |
|---|
| 387 |

**What to do:** Translate `||` into `CONCAT`, always, also where no `NULL` is expected today.

**How to find it before production:** Search the code for optional columns next to `||`. In a test, compare the number of `NULL` values per column on both sides.

---

<a id="trap-3"></a>

## 3. `NULL` joined with a number

**Danger: High.** The key is a valid number and simply wrong.

`||` always makes a text, so `NULL || 5` is `'5'` and the `NULL` is gone. `+` adds as soon as one side is a number: `'7' + 5` is 12. The keys from 0 to 36 became numbers from 2 to 9, and 85 are `NULL`.

The source has a weakness here as well. A key without a priority has one digit less and looks like a valid one.

**Oracle** ([`03-Null-And-Number-Oracle.sql`](03-Null-And-Number-Oracle.sql))

Fixed values:

| NULLANDFIVE | SEVENANDFIVE | TWOANDONE |
|---|---|---|
| 5 | 75 | 21 |

Priority joined with a digit from 0 to 6:

| ORDERS | KEYSNULL | LOWEST | HIGHEST |
|---|---|---|---|
| 600 | 0 | 0 | 36 |

**SQL Server** ([`03-Null-And-Number-SQLServer.sql`](03-Null-And-Number-SQLServer.sql))

Fixed values:

| NullAndFive | SevenAndFive | TwoAndOne |
|---|---|---|
| `NULL` | 12 | 3 |

Priority joined with a digit from 0 to 6:

| Orders | KeysNull | Lowest | Highest |
|---|---|---|---|
| 600 | 85 | 2 | 9 |

The same with CONCAT:

| NullAndFive | SevenAndFive | TwoAndOne | Lowest | Highest |
|---|---|---|---|---|
| 5 | 75 | 21 | 0 | 36 |

**What to do:** `CONCAT` again. It joins, whatever the types are.

**How to find it before production:** Search the code for numbers next to `||`, and compare the lowest and highest value of every calculated column.

---

<a id="trap-4"></a>

## 4. `UNIQUE` and `NULL`

**Danger: Low.** The load stops with an error, so nobody can miss it. It is dangerous only if somebody removes the constraint to get the load through.

Oracle does not write a row into a unique index if all its columns are `NULL`. SQL Server treats `NULL` as a value and allows it once.

**Oracle** ([`04-Unique-And-Null-Oracle.sql`](04-Unique-And-Null-Oracle.sql))

Orders without a tracking number, under a UNIQUE constraint:

| CONSTRAINTSTATUS | ORDERSWITHOUTNUMBER |
|---|---|
| ENABLED | 213 |

The same number twice:

| ErrorText |
|---|
| ORA-00001 |

**SQL Server** ([`04-Unique-And-Null-SQLServer.sql`](04-Unique-And-Null-SQLServer.sql))

A normal unique index on the same column:

| ErrorNumber | ErrorText |
|---|---|
| 1505 | The CREATE UNIQUE INDEX statement terminated because a duplicate key was found for the object name 'dbo.ShippingOrders' and the index name 'ux_Demo'. The duplicate key value is (<NULL>). |

The same number twice, with the filtered index:

| ErrorNumber | OrdersWithoutNumber |
|---|---|
| 2601 | 213 |

**What to do:** A filtered unique index: `WHERE tracking_number IS NOT NULL`.

**How to find it before production:** List the unique constraints on optional columns and count their `NULL` rows.

---

<a id="trap-5"></a>

## 5. Empty text

**Danger: High.** It starts after the migration, with the first new row. The loaded data is clean, so every comparison of the load is equal.

Oracle stores `''` as `NULL`. SQL Server keeps it as a third state, next to a text and `NULL`. In the test, `IS NULL` finds 474 instead of 504 orders without a note.

**Oracle** ([`05-Empty-Text-Oracle.sql`](05-Empty-Text-Oracle.sql))

How the notes can be found:

| ISNULLFINDS | EMPTYFINDS |
|---|---|
| 504 | 0 |

**SQL Server** ([`05-Empty-Text-SQLServer.sql`](05-Empty-Text-SQLServer.sql))

How the notes can be found:

| IsNullFinds | EmptyFinds |
|---|---|
| 474 | 30 |

The real table:

| ErrorNumber | Result |
|---|---|
| 547 | refused by ck_ShippingOrders_note |

A note of two spaces:

| WithNullif | WithDatalength |
|---|---|
| becomes NULL | stays |

**What to do:** Turn `''` into `NULL` in the procedures and refuse it with a `CHECK` constraint. `NULLIF(x, '')` also swallows a text of spaces, because of trap 1.

**How to find it before production:** The data of the source cannot show it. Test the application against the target and send empty fields on purpose.

---

<a id="trap-6"></a>

## 6. An error in the transaction of somebody else

**Danger: High.** The work of the caller is gone, and everything the caller writes afterwards is final at once.

In Oracle an exception undoes only the statement that failed. In SQL Server a `ROLLBACK` inside a procedure ends all open transactions, also the one of the caller. The value 99 is gone, and no transaction is open any more.

**Oracle** ([`06-Error-In-Transaction-Oracle.sql`](06-Error-In-Transaction-Oracle.sql))

The caller after a failed call:

| ErrorNumber | PackSize | TransactionOpen |
|---|---|---|
| -20001 | 99 | yes |

**SQL Server** ([`06-Error-In-Transaction-SQLServer.sql`](06-Error-In-Transaction-SQLServer.sql))

The caller after a failed call:

| ErrorNumber | PackSize | TransactionOpen |
|---|---|---|
| 50001 | 6 | no |

The check that the caller needs:

| NextStep |
|---|
| The transaction is gone, start again from the beginning |

**What to do:** After every caught error the caller has to check `XACT_STATE()`. If it is 0, the work starts again from the beginning.

**How to find it before production:** Test every procedure with an error inside an open transaction, and read `@@TRANCOUNT` afterwards. A test of the procedure alone does not show it.

---

<a id="trap-7"></a>

## 7. `NULL` in `ORDER BY`

**Danger: High.** All quantities are correct, every total matches, and the picker still goes to the wrong bin.

Oracle sorts `NULL` last, SQL Server first. The second result compares the translated procedure with a copy of itself that lacks only the rule for `NULL`. For the same order Oracle and the translation take bin 251, the literal version takes bin 250, which was never counted. The first bin changes for 72 of 120 items.

**Oracle** ([`07-Null-In-Sort-Oracle.sql`](07-Null-In-Sort-Oracle.sql))

Bins of item 4:

| STOCKID | LASTCOUNT |
|---|---|
| 11 | 2026-02-09 |
| 12 | 2026-02-13 |
| 10 | `NULL` |

Bins chosen by allocate_order for SO-000436:

| LINENO | ITEMID | STOCKID | QUANTITY |
|---|---|---|---|
| 1 | 84 | 251 | 9 |

Items whose first bin depends on the place of NULL:

| ITEMS |
|---|
| 72 |

**SQL Server** ([`07-Null-In-Sort-SQLServer.sql`](07-Null-In-Sort-SQLServer.sql))

Bins of item 4:

| StockId | LastCount |
|---|---|
| 10 | `NULL` |
| 11 | 2026-02-09 |
| 12 | 2026-02-13 |

Bins chosen by allocate_order for SO-000436:

| LineNo | ItemId | StockTranslated | StockLiteral | Quantity |
|---|---|---|---|---|
| 1 | 84 | 251 | 250 | 9.000 |

Items whose first bin depends on the place of NULL:

| Items |
|---|
| 72 |

**What to do:** `ORDER BY CASE WHEN x IS NULL THEN 1 ELSE 0 END, x`.

**How to find it before production:** Search for `ORDER BY` on optional columns without `NULLS LAST`. Compare results in their order, not sorted again.

---

<a id="trap-8"></a>

## 8. Upper and lower case

**Danger: High.** Customers are merged without a message.

With the usual collation `cust-024` and `CUST-024` are the same customer: 40 customers instead of 66. The binary collation of the column restores the behaviour of Oracle.

**Oracle** ([`08-Upper-And-Lower-Case-Oracle.sql`](08-Upper-And-Lower-Case-Oracle.sql))

Orders of CUST-024:

| ORDERS |
|---|
| 14 |

Different customer references:

| CUSTOMERREFS |
|---|
| 66 |

**SQL Server** ([`08-Upper-And-Lower-Case-SQLServer.sql`](08-Upper-And-Lower-Case-SQLServer.sql))

Orders of CUST-024:

| UsualCollation | BinaryCollation |
|---|---|
| 15 | 14 |

Different customer references:

| UsualCollation | BinaryCollation |
|---|---|
| 40 | 66 |

**What to do:** Choose the collation per column. Whether the two spellings mean one customer is a question for the owner of the data.

**How to find it before production:** Compare `COUNT(DISTINCT x)` with `COUNT(DISTINCT UPPER(x))` for every text column. Here: 26 references.

---

<a id="trap-9"></a>

## 9. Division of whole numbers

**Danger: High.** The cause is a type in a table, the wrong result is in a query that nobody touched.

`NUMBER` always keeps decimals. `INT / INT` cuts them off. All 12 orders that were shipped incomplete show a share of 0. Division by zero is an error on both sides and therefore not a trap.

The source contains a second case: `TRUNC(SYSDATE) + 2 + 16/24` sets the shipping time to 16:00. In T-SQL `16/24` is 0. `usp_CreateOrder` uses `DATEADD(HOUR, 16, ...)` instead.

**Oracle** ([`09-Integer-Division-Oracle.sql`](09-Integer-Division-Oracle.sql))

One divided by two:

| HALF |
|---|
| .5 |

Share of picked pieces, incomplete orders:

| ORDERS | SHOWNASZERO | LOWESTSHARE |
|---|---|---|
| 12 | 0 | .71 |

Division by zero:

| ErrorText |
|---|
| ORA-01476: divisor is equal to zero |

**SQL Server** ([`09-Integer-Division-SQLServer.sql`](09-Integer-Division-SQLServer.sql))

One divided by two:

| Half | HalfAsDecimal |
|---|---|
| 0 | .500000 |

Share of picked pieces, incomplete orders:

| Orders | ShownAsZeroInt | ShownAsZeroDecimal | LowestShare |
|---|---|---|---|
| 12 | 12 | 0 | .71 |

Division by zero:

| ErrorText |
|---|
| Msg 8134: Divide by zero error encountered. |

**What to do:** Keep quantities as `DECIMAL`, and multiply by `1.0` where two `INT` columns are divided.

**How to find it before production:** Search the code for `/` and look at the target types of both sides.

---

<a id="trap-10"></a>

## 10. `DATE` with and without a time

**Danger: High.** The time cannot be brought back once the source is switched off.

Both databases have a type called `DATE`. In Oracle it holds a time, in SQL Server it does not. 588 of 600 orders would lose their time without a warning, and a filter on March 6 would find 10 orders instead of 1.

**Oracle** ([`10-Date-With-Time-Oracle.sql`](10-Date-With-Time-Oracle.sql))

Order 123:

| ORDERDATE |
|---|
| 2026-03-14 03:51:00 |

Orders where order_date = March 6:

| ORDERS |
|---|
| 1 |

Orders that have a time:

| ORDERS |
|---|
| 588 |

**SQL Server** ([`10-Date-With-Time-SQLServer.sql`](10-Date-With-Time-SQLServer.sql))

Order 123:

| AsDate | AsDatetime2 |
|---|---|
| 2026-03-14 | 2026-03-14 03:51:00 |

Orders where order_date = March 6:

| OrdersAsDate | OrdersAsDatetime2 |
|---|---|
| 10 | 1 |

Orders that have a time:

| Orders |
|---|
| 588 |

**What to do:** `DATETIME2(0)`.

**How to find it before production:** Count the values with a time in every `DATE` column. Compare not only the day after the load but the full value.

---

<a id="trap-11"></a>

## 11. `QUOTED_IDENTIFIER`

**Danger: Medium.** It is loud, but it appears late: only in one tool, one job or one procedure, while everything works for the developer.

This is a difference of the **environment**, not of the language. The same `UPDATE` works in one tool and fails in another. `sqlcmd` starts with the setting `OFF` (measured here with `SESSIONPROPERTY`), SQL Server Management Studio with `ON` (from its documentation, not tested here).

Tables with a filtered index, an index on a computed column or an indexed view need `ON` for every change. With `OFF` the statement fails with error 1934. A procedure keeps the setting of the moment when it was **created**, so a deployment through `sqlcmd` without `-I` breaks it for everybody.

This trap has already appeared in two different repositories of mine.

**Oracle** ([`11-Quoted-Identifier-Oracle.sql`](11-Quoted-Identifier-Oracle.sql))

Double quotes:

| ORDERNUMBER |
|---|
| SO-000001 |

Update of a table with a unique index on an optional column:

| RowsUpdated |
|---|
| 1 |

**SQL Server** ([`11-Quoted-Identifier-SQLServer.sql`](11-Quoted-Identifier-SQLServer.sql))

Three updates that change nothing, with the setting OFF:

| UpdatedTable | Reason | ErrorNumber |
|---|---|---|
| ShippingOrders | filtered index | 1934 |
| Stock | index on a computed column | 1934 |
| Locations | indexed view | 1934 |

The procedure, called by a session with the setting ON:

| ErrorNumber | Result |
|---|---|
| 1934 | the setting of the procedure counts |

How such a procedure is found:

| ObjectName | QuotedIdentifier |
|---|---|
| usp_DemoSetting | 0 |

**What to do:** `SET QUOTED_IDENTIFIER ON` at the top of every script, or `sqlcmd -I`.

**How to find it before production:** `sys.sql_modules.uses_quoted_identifier = 0` finds the procedures, `sys.dm_exec_sessions` the connections.

---

<a id="trap-12"></a>

## 12. Autocommit

**Danger: High.** There is no way back except a restore. The habit of years, *I can still roll back*, is suddenly wrong.

In Oracle the first change starts a transaction by itself, and `ROLLBACK` brings all 1500 rows back. In SQL Server the `DELETE` is final as soon as it ends. The `ROLLBACK` even raises error 3903, but the rows are already gone.

Two details are often forgotten:

- **It is the client that decides, not only the database.** With `SET AUTOCOMMIT ON` in SQL\*Plus the rows are lost in Oracle too.
- **In Oracle an `ALTER TABLE` commits everything before it.** 250 rows were deleted, and the `ROLLBACK` after the `ALTER TABLE` did not bring them back. SQL Server undoes the `ALTER TABLE` together with the `DELETE`. Here it is the safer one.

**Oracle** ([`12-Autocommit-Oracle.sql`](12-Autocommit-Oracle.sql))

DELETE and ROLLBACK:

| ROWSBEFORE | ROWSAFTERDELETE | ROWSAFTERROLLBACK |
|---|---|---|
| 1500 | 0 | 1500 |

DELETE, then ALTER TABLE, then ROLLBACK:

| ROWSAFTERROLLBACK |
|---|
| 1250 |

DELETE and ROLLBACK with SET AUTOCOMMIT ON:

| ROWSAFTERROLLBACK |
|---|
| 0 |

**SQL Server** ([`12-Autocommit-SQLServer.sql`](12-Autocommit-SQLServer.sql))

DELETE and ROLLBACK:

| RowsBefore | RowsAfterDelete | RowsAfterRollback | ErrorOfRollback |
|---|---|---|---|
| 1500 | 0 | 0 | 3903 |

BEGIN TRANSACTION, DELETE, ALTER TABLE, ROLLBACK:

| RowsAfterRollback | NewColumn |
|---|---|
| 1500 | undone too |

DELETE and ROLLBACK with IMPLICIT_TRANSACTIONS ON:

| RowsAfterRollback |
|---|
| 1500 |

**What to do:** `BEGIN TRANSACTION` before every change by hand, then look at the number of rows, then `COMMIT`. `IMPLICIT_TRANSACTIONS ON` imitates Oracle, but code that does not expect it leaves transactions and locks open.

**How to find it before production:** Search for procedures with several changes and no `BEGIN TRANSACTION`. Their first half stays if the second one fails.

---

<a id="trap-13"></a>

## 13. Readers and writers

**Danger: High.** Nothing is wrong and nothing fails. The application only stands still, and only when several people work at the same time. A test with one user never shows it.

Session A changes the priority of one order to 99 and keeps the transaction open. Two seconds later session B reads the same row. Session A finally rolls back, so the correct answer is always 2.

Code: [`13-Readers-And-Writers`](13-Readers-And-Writers/), started with `run.sh`.

**Oracle**

| Action | Result | WaitedMs |
|---|---|---|
| Second writer, waits at most 1 second | ORA-00054 | 1005 |
| Normal reader | priority 2 | 2 |

**SQL Server, `READ_COMMITTED_SNAPSHOT OFF`, the default of a new database**

| Action | Result | WaitedMs |
|---|---|---|
| Second writer, waits at most 1 second | error 1222 | 1009 |
| Reader with NOLOCK | priority 99 | 4 |
| Normal reader | priority 2 | 3023 |

**SQL Server, `READ_COMMITTED_SNAPSHOT ON`, the setting of this migration**

| Action | Result | WaitedMs |
|---|---|---|
| Second writer, waits at most 1 second | error 1222 | 1003 |
| Reader with NOLOCK | priority 99 | 4 |
| Normal reader | priority 2 | 5 |

- **Oracle** gives the reader the last committed version of the row. The reader does not wait.
- **SQL Server without row versions** lets the reader wait until the writer has finished. Here that was about 3 seconds. In production it is as long as the longest transaction.
- **SQL Server with `READ_COMMITTED_SNAPSHOT`** behaves like Oracle. The old versions are kept in `tempdb`, which needs space and has to be watched.
- **Two writers** of the same row exclude each other everywhere. The setting does not change that.
- **`NOLOCK` is not the solution.** It does not wait either, but it returned 99, a priority that was rolled back and never existed.

The times are from one run and differ a little every time.

**What to do:** `ALTER DATABASE ... SET READ_COMMITTED_SNAPSHOT ON` before the application is connected. The change needs a moment without other sessions in the database.

**How to find it before production:** Read `is_read_committed_snapshot_on` in `sys.databases`, search the code for `NOLOCK`, and run a test with at least two sessions, a long update and a report.

---

## What to Notice

- **The loud traps are the harmless ones.** Trap 4 stops the load and has to be solved. Trap 7 can stay unnoticed for as long as nobody asks why a picker was sent to that bin.
- **Correct totals prove little.** In traps 2, 7 and 10 every count and every sum is right.
- **Trap 5 cannot be seen in the data.** It begins with the first row that the application writes to the new database.

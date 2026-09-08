# 07 - What to Check on a Real Migration

A procedure, not a story. For every trap of folder [`06`](../06-Traps/) and for the three largest decisions of folder [`02`](../02-Analysis/) it answers three questions:

1. What is checked first, and with which query?
2. How is it found **before** production?
3. What is the first step if it appears in production anyway?

---

## Files

| File | When | What it does |
|---|---|---|
| `01-Find-Traps-Oracle.sql` | Before the migration, on the source | One search per trap. It reads the dictionary, so it works on a schema nobody knows |
| `02-Check-Target-SQLServer.sql` | After the migration, on the target | One check per trap, to find what slipped through |

```bash
tools/run-oracle.sh 07-What-I-Would-Check/01-Find-Traps-Oracle.sql
tools/run-sqlserver.sh 07-What-I-Would-Check/02-Check-Target-SQLServer.sql
```

The step numbers in both files are the numbers of the traps.

---

## What the Search Finds in This Schema

This is the output of the first file on the Oracle side of this repository. On an unknown database it would be the first page of the report.

| # | Trap | Found | Where |
|---:|---|---|---|
| 1 | Space at the end | 3 columns | `EVENT_LOG.MESSAGE` 67, `SHIPPING_ORDERS.NOTE` 42, `STOCK.LOT_NUMBER` 30 |
| 2 | Text joined with `NULL` | 1 place | `VW_STOCK_BY_LOCATION`, column `LOT_NUMBER` |
| 3 | Number joined with `NULL` | none | The search was tested with a planted example |
| 4 | `UNIQUE` and `NULL` | 1 constraint | `UQ_SHIPPING_ORDERS_TRACKING`, 213 rows |
| 5 | Empty text | 6 columns | Every optional text column that contains `NULL` |
| 6 | Errors and transactions | 1 package | 3 times `WHEN OTHERS`, 2 of them raise again, 1 autonomous transaction |
| 7 | `NULL` in a sort | 3 lines | `PKG_WAREHOUSE`, lines 70, 135 and 214 |
| 8 | Upper and lower case | 1 column | `SHIPPING_ORDERS.CUSTOMER_REF`, 26 values |
| 9 | Whole number division | 2 places | `16/24` in the package, line 90, and the percentage in `VW_ORDER_OVERVIEW` |
| 10 | `DATE` with a time | 7 columns | All `DATE` columns of the permanent tables |
| 11 | `QUOTED_IDENTIFIER` | 1 candidate | The unique constraint that needs a filtered index |
| 12 | Autocommit | 1 package | 14 changes and 1 `COMMIT`, which belongs to the log. The caller has to end the transaction |
| 13 | Readers and writers | 2 lines | `FOR UPDATE` in `PKG_WAREHOUSE`, lines 146 and 232. Every other read relies on row versions |

Two limits of the search are visible here:

- **It does not see code outside the database.** The 67 messages of trap 2 were written by a script. Step 1 found them through the data, step 2 could not find them through the code.
- **It finds too much rather than too little.** Line 135 is also listed for `STOCK_ID`, because that column is optional in the temporary table. Reading a line takes seconds.

---

## The Thirteen Traps

### 1. A space at the end

1. **Check first:** step 1 of the search. For every column it finds, the next question is whether the column is used in `=`, `JOIN`, `GROUP BY` or `UNIQUE`. A note may keep its space, a lot number may not.
2. **Before production:** compare the number of groups on both sides, `COUNT(DISTINCT lot_number)` in Oracle with the same in SQL Server. Here it is 15 and 12.
3. **In production:** find out which values were merged before anything is corrected.

   ```sql
   SELECT s.item_id, s.location_id, s.lot_number, DATALENGTH(s.lot_number) AS TextLength, s.quantity
   FROM dbo.Stock s
   WHERE s.lot_number IN (SELECT q.lot_number FROM dbo.Stock q
                          GROUP BY q.lot_number HAVING COUNT(DISTINCT DATALENGTH(q.lot_number)) > 1)
   ORDER BY s.lot_number, TextLength;
   ```

### 2. Joining text with `NULL`

1. **Check first:** step 2 of the search, then every `||` in the application. Each optional column next to it is a hit.
2. **Before production:** compare the number of `NULL` values per text column on both sides. A column that has none in Oracle must have none in SQL Server.
3. **In production:** see since when it happens. The day points to the release that brought the code.

   ```sql
   SELECT CAST(e.event_date AS DATE) AS EventDay, COUNT(*) AS MessagesNull
   FROM dbo.EventLog e
   WHERE e.message IS NULL
   GROUP BY CAST(e.event_date AS DATE)
   ORDER BY EventDay;
   ```

   If the parts still exist in other tables, the text can be built again with `CONCAT`.

### 3. `NULL` joined with a number

1. **Check first:** step 3 of the search. Then every place where a key or a number is built from several columns.
2. **Before production:** compare `MIN`, `MAX` and `COUNT(DISTINCT)` of every calculated key. Joined keys and added keys have different ranges, 0 to 36 and 2 to 9 in the test.
3. **In production:** stop the job that writes the keys. New wrong keys can collide with correct old ones, and after that the two can no longer be told apart.

### 4. `UNIQUE` and `NULL`

1. **Check first:** step 4 of the search. Every constraint in the result becomes a filtered unique index.
2. **Before production:** the load itself is the test. Error 1505 while the index is created, or 2627 while rows are inserted, names the index.
3. **In production:** do not drop the index to get the load through. Look whether duplicates came in while it was missing.

   ```sql
   SELECT o.tracking_number, COUNT(*) AS Orders
   FROM dbo.ShippingOrders o
   WHERE o.tracking_number IS NOT NULL
   GROUP BY o.tracking_number
   HAVING COUNT(*) > 1;
   ```

### 5. Empty text

1. **Check first:** step 5 lists the columns that can be affected. In the application, search for `IS NULL` on these columns.
2. **Before production:** the comparison of the load cannot find it. Save a form with empty fields against the target and look at the row. A `CHECK (DATALENGTH(x) > 0)` turns the rest into errors. Step 5 of the second file lists columns that have no such protection, here `EventLog.message`, `EventLog.source_name` and `PickTasks.assigned_to`.
3. **In production:** count first, then correct, then add the constraint.

   ```sql
   SELECT COUNT(*) AS EmptyUsers
   FROM dbo.PickTasks t
   WHERE t.assigned_to = '' AND DATALENGTH(t.assigned_to) = 0;
   ```

### 6. An error in the transaction of somebody else

1. **Check first:** step 6. `WHEN OTHERS` without `RAISE` means that a caller goes on after an error. Each of these callers relies on work that SQL Server will have undone.
2. **Before production:** call every procedure with an invalid value inside an open transaction and look at what is left.

   ```sql
   BEGIN TRANSACTION;
   BEGIN TRY
       EXEC warehouse.usp_ConfirmPick @PickTaskId = -1, @UserName = 'TEST';
   END TRY
   BEGIN CATCH
       SELECT ERROR_NUMBER() AS ErrorNumber, @@TRANCOUNT AS OpenTransactions, XACT_STATE() AS TransactionState;
   END CATCH;
   IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
   ```

3. **In production:** look for work that is only half there, for example finished tasks whose quantity never reached the order line.

   ```sql
   SELECT l.order_line_id, l.picked_qty, SUM(t.quantity) AS PickedByTasks
   FROM dbo.OrderLines l
   JOIN dbo.PickTasks t
       ON t.order_line_id = l.order_line_id
   WHERE t.status = 'DONE'
   GROUP BY l.order_line_id, l.picked_qty
   HAVING ISNULL(l.picked_qty, 0) <> SUM(t.quantity);
   ```

### 7. `NULL` in `ORDER BY`

1. **Check first:** step 7. For every hit, ask whether the order decides something (which bin, which order next) or only how a list looks.
2. **Before production:** compare the result **in its order**. A comparison that sorts both sides first hides exactly this difference. The test data must contain `NULL` in the sort column.
3. **In production:** no error and no total will show it. Look for decisions in favour of rows with `NULL`.

   ```sql
   SELECT COUNT(*) AS TasksFromUncountedBins
   FROM dbo.PickTasks t
   JOIN dbo.Stock s
       ON t.stock_id = s.stock_id
   WHERE s.last_count_date IS NULL
     AND EXISTS (SELECT 1 FROM dbo.Stock c
                 WHERE c.item_id = s.item_id AND c.last_count_date IS NOT NULL AND c.quantity > 0);
   ```

   A hit is a reason to look closer, not a proof. The counted bins may have been reserved at that moment. In this repository the query returns 208, because the finished tasks of the seed file were written without the rule. Old data needs a limit by date.

### 8. Upper and lower case

1. **Check first:** step 8. For every hit, ask the owner of the data whether the two spellings mean the same thing.
2. **Before production:** set the collation per column in the script that creates the tables. Step 8 of the second file shows how many columns have which one. Changing it later means rebuilding every index on the column.
3. **In production:** determine which values were merged, before a report or an invoice uses them.

   ```sql
   SELECT UPPER(o.customer_ref) AS CustomerRef, COUNT(DISTINCT o.customer_ref) AS Spellings
   FROM dbo.ShippingOrders o
   GROUP BY UPPER(o.customer_ref)
   HAVING COUNT(DISTINCT o.customer_ref) > 1;
   ```

### 9. Division of whole numbers

1. **Check first:** step 9. `16/24` shows that not only columns are affected but also constants for the time of day.
2. **Before production:** test every percentage and every average with values that do not divide evenly. A test with 10 of 10 pieces returns 1 on both sides and proves nothing.
3. **In production:** look at the types of both sides. The stored data is usually correct and only the display is wrong. If the result was stored, it has to be calculated again.

   ```sql
   SELECT SQL_VARIANT_PROPERTY(l.line_no / 2, 'BaseType') AS TypeOfInt,
          SQL_VARIANT_PROPERTY(l.ordered_qty / 2, 'BaseType') AS TypeOfDecimal
   FROM dbo.OrderLines l
   WHERE l.order_line_id = 1;
   ```

### 10. `DATE` with a time

1. **Check first:** step 10. Every column in the result needs `DATETIME2(0)`.
2. **Before production:** compare the full value and not the day. In SQL Server, count the rows whose time is not midnight and compare the number with step 10. A column of type `date` in step 10 of the second file is an alarm.
3. **In production:** protect the source or its last backup first. The time exists only there. Then add a new column, fill it from the source and compare it, before the old one is replaced.

### 11. `QUOTED_IDENTIFIER`

1. **Check first:** step 11 gives the candidates. If the target gets a filtered index, an indexed view or an index on a computed column, all connections need the setting `ON`.
2. **Before production:** run the deployment with the same tool as in production, and one `UPDATE` through every application and every job. Then step 11 of the second file. Both numbers must be 0.
3. **In production:** error 1934 names the setting. Two queries tell whether it comes from the code or from the connection.

   ```sql
   SELECT OBJECT_NAME(m.object_id) AS ObjectName
   FROM sys.sql_modules m
   WHERE m.uses_quoted_identifier = 0;

   SELECT s.program_name, s.login_name, COUNT(*) AS Sessions
   FROM sys.dm_exec_sessions s
   WHERE s.is_user_process = 1 AND s.quoted_identifier = 0
   GROUP BY s.program_name, s.login_name;
   ```

   Code is created again with the setting `ON`. A connection is corrected in its settings, for `sqlcmd` with `-I`.

### 12. Autocommit

1. **Check first:** step 12. An object with changes and without `COMMIT` relies on its caller. For each one, find out who ends the transaction, and whether the application turns autocommit off in its driver.
2. **Before production:** step 12 of the second file lists modules with several changes and no transaction. It must be empty. Also test one procedure with an error after its first change, and check that the first change is gone. For work by hand, the rule is `BEGIN TRANSACTION` first, `COMMIT` only after the number of rows was read.
3. **In production:** after a wrong `DELETE`, note the time and stop the writing jobs. The rows come back only from a backup. Check which way is open:

   ```sql
   SELECT d.name AS DatabaseName, d.recovery_model_desc AS RecoveryModel,
          MAX(IIF(b.type = 'D', b.backup_finish_date, NULL)) AS LastFullBackup,
          MAX(IIF(b.type = 'L', b.backup_finish_date, NULL)) AS LastLogBackup
   FROM sys.databases d
   LEFT JOIN msdb.dbo.backupset b
       ON b.database_name = d.name
   WHERE d.database_id = DB_ID()
   GROUP BY d.name, d.recovery_model_desc;
   ```

   With the recovery model `FULL` and log backups, the database is restored next to the original, to the moment before the `DELETE`, and only the missing rows are copied back.

### 13. Readers and writers

1. **Check first:** step 13. In Oracle nobody had to think about readers, so the absence of locks in the code says nothing. The question is which long updates and which reports run at the same time.
2. **Before production:** step 13 of the second file. Row versions must be on and the number of modules with `NOLOCK` 0. Then a test with two sessions, as in [trap 13](../06-Traps/README.md#trap-13). A test with one user cannot find this.
3. **In production:** find the session at the beginning of the chain, not the ones that wait.

   ```sql
   SELECT r.session_id AS WaitingSession, r.blocking_session_id AS BlockedBy,
          r.wait_type AS WaitType, r.wait_time AS WaitedMs,
          b.program_name AS BlockingProgram, b.open_transaction_count AS OpenTransactions
   FROM sys.dm_exec_requests r
   JOIN sys.dm_exec_sessions b
       ON r.blocking_session_id = b.session_id
   WHERE r.blocking_session_id <> 0;
   ```

   A blocking session that is sleeping with an open transaction points to code that forgot its `COMMIT`, often after trap 12 was solved with `IMPLICIT_TRANSACTIONS`.

---

## The Three Largest Decisions

### Package to schema

1. **Check first:** what the package keeps in memory. Variables of the package and autonomous transactions decide how hard the translation will be, not the number of lines. Both are counted in [`02-Analysis`](../02-Analysis/).
2. **Before production:** compare the behaviour, not the existence of the procedures. The same working day runs through both versions and every resulting row is compared, as in [`06-Behaviour`](../05-Verification/).
3. **In production:** if a procedure is missing or refuses access, compare the list of routines and the rights on the schema.

   ```sql
   SELECT p.name AS ProcedureName, p.modify_date AS LastChange
   FROM sys.procedures p
   WHERE p.schema_id = SCHEMA_ID('warehouse')
   ORDER BY p.name;

   SELECT USER_NAME(x.grantee_principal_id) AS Grantee, x.permission_name AS Permission
   FROM sys.database_permissions x
   WHERE x.class_desc = 'SCHEMA' AND x.major_id = SCHEMA_ID('warehouse');
   ```

### `NUMBER` to a real type

1. **Check first:** the profile in [`02-Data-Profile.sql`](../02-Analysis/02-Data-Profile.sql). It gives the digits before and after the decimal point for every column.
2. **Before production:** count how many rows change with the chosen number of decimals, and let the owner of the data confirm it. For the weight it is 10 of 120. A total over many rows, like the weight of an order, shows the effect better than the single value.
3. **In production:** a value that is too large fails with error 8115, a value with too many decimals is rounded silently. If a total is wrong, compare the exact value of the source with the type of the column first.

   ```sql
   SELECT OBJECT_NAME(c.object_id) AS TableName, c.name AS ColumnName, c.precision, c.scale
   FROM sys.columns c
   JOIN sys.tables t
       ON c.object_id = t.object_id
   WHERE TYPE_NAME(c.user_type_id) = 'decimal'
   ORDER BY TableName, ColumnName;
   ```

### Sequence and trigger to a default

1. **Check first:** whether code reads `NEXTVAL` before the insert, and whether callers send their own keys. If yes, `IDENTITY` does not fit without changing them.
2. **Before production:** after the load, the next key of every sequence must be higher than the highest key of its table. Insert one row into every table in a transaction and roll it back.
3. **In production:** error 2627 on a primary key shortly after the start means that a sequence was not moved. Compare both numbers, then restart the sequence as in [`08-Restart-Sequences.sql`](../03-Target-SQLServer/08-Restart-Sequences.sql).

   ```sql
   SELECT CAST(s.current_value AS INT) AS SequenceValue,
          (SELECT MAX(o.order_id) FROM dbo.ShippingOrders o) AS HighestKey
   FROM sys.sequences s
   WHERE s.name = 'SeqShippingOrders';
   ```

---

## What to Notice

- **The third question never starts with a correction.** First comes the extent: which rows, since when. A quick `UPDATE` destroys the evidence.
- **For most traps the source answers the question.** That is why it stays available, read only, until the comparison is finished.

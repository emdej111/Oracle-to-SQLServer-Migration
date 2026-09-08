# 04 - Translation Reference

The same task written twice, in Oracle and in T-SQL, with the result of both.

Every query was run on both databases, and the results below are the real output. Where only one result is shown, both sides returned the same values. Column names are written as in SQL Server, because Oracle returns them in upper case.

---

## Files

| Topic | Oracle | SQL Server |
|---|---|---|
| Everyday syntax, 18 topics | `01-Everyday-Syntax-Oracle.sql` | `01-Everyday-Syntax-SQLServer.sql` |
| Hierarchies, 6 topics | `02-Hierarchies-Oracle.sql` | `02-Hierarchies-SQLServer.sql` |
| Dictionary, 6 topics | `03-Dictionary-Oracle.sql` | `03-Dictionary-SQLServer.sql` |

```bash
tools/run-oracle.sh 04-Translation-Reference/*-Oracle.sql
tools/run-sqlserver.sh 04-Translation-Reference/*-SQLServer.sql
```

Columns whose name starts with `Wrong` show what a literal translation returns. None of them raises an error, and that is the point.

---

## Part 1: Hierarchies

This is the largest difference in the whole reference, because it is not a difference in syntax. The two databases describe the same tree in two ways.

**Oracle describes a relation, and the database walks.** `CONNECT BY PRIOR location_id = parent_location_id` says how a row and its parent belong together. Oracle goes from the root into the first branch, down to its end, back up and into the next one. While it walks, it knows where it is, and offers that as `LEVEL`, `SYS_CONNECT_BY_PATH` and `CONNECT_BY_ISLEAF`.

**SQL Server describes one step, and repeats it.** A recursive CTE has a starting set and a rule for the next set. First come all roots, then all their children, then all grandchildren, until a step returns nothing. There is no walk and no current position. Everything Oracle knew by itself has to be carried along as a column.

| Oracle | Recursive CTE | Why |
|---|---|---|
| `START WITH` | The first `SELECT` | The rows before the first step |
| `CONNECT BY PRIOR` | `JOIN` to the CTE itself | One step further |
| `LEVEL` | Own column, `+ 1` per step | A step does not know its number |
| `SYS_CONNECT_BY_PATH` | Own column, text added per step | The way here is not remembered |
| `CONNECT_BY_ROOT` | Own column, passed on unchanged | The root is not remembered either |
| `CONNECT_BY_ISLEAF` | `EXISTS` on the children | A step does not look ahead |
| `ORDER SIBLINGS BY` | Own sort key per level | The result comes by generations, not by branches |
| `NOCYCLE` | Compare with the path so far | A step does not know who was already visited |
| Error in a circle: at once | Error in a circle: after 100 steps | The limit is a counter, not a recognition |

Three rules follow from this:

1. **`WHERE` works at a different time.** In Oracle it filters after the walk, so a hidden row still leads to its children. A condition inside the recursive part of a CTE cuts off the whole branch. A translated `WHERE` therefore belongs into the outer query.
2. **A tree deeper than 100 levels** needs `OPTION (MAXRECURSION n)`. That option cannot stand inside a view, only in the query that reads it.
3. **Types must match exactly.** The text column of the first part sets the length for all steps, which is why the path is cast to `VARCHAR(4000)` in both parts.

Oracle itself also knows the recursive `WITH`, since version 11g Release 2. If the source can still be changed, the query can be rewritten there first and compared on the same database, before it moves.

### 1. From the root down

**Oracle**

```sql
SELECT t.location_code AS LocationCode,
       LEVEL AS TreeLevel,
       SYS_CONNECT_BY_PATH(t.location_code, '/') AS TreePath,
       CONNECT_BY_ISLEAF AS IsLeaf
FROM locations t
WHERE t.location_type IN ('WAREHOUSE', 'ZONE')
   OR t.location_code = 'WH1-A-01'
START WITH t.parent_location_id IS NULL
CONNECT BY PRIOR t.location_id = t.parent_location_id
ORDER SIBLINGS BY t.location_code;
```

**SQL Server**

```sql
WITH Tree AS (
    SELECT t.location_id, t.location_code, t.location_type, 1 AS TreeLevel,
           CAST('/' + t.location_code AS VARCHAR(4000)) AS TreePath,
           CAST('0001' AS VARCHAR(400)) AS SortKey
    FROM dbo.Locations t
    WHERE t.parent_location_id IS NULL

    UNION ALL

    SELECT c.location_id, c.location_code, c.location_type, p.TreeLevel + 1,
           CAST(p.TreePath + '/' + c.location_code AS VARCHAR(4000)),
           CAST(p.SortKey + FORMAT(ROW_NUMBER() OVER (PARTITION BY c.parent_location_id
                                                      ORDER BY c.location_code), '0000')
                AS VARCHAR(400))
    FROM dbo.Locations c
    JOIN Tree p
        ON c.parent_location_id = p.location_id
)
SELECT t.location_code AS LocationCode,
       t.TreeLevel,
       t.TreePath,
       IIF(EXISTS (SELECT 1 FROM dbo.Locations c
                   WHERE c.parent_location_id = t.location_id), 0, 1) AS IsLeaf
FROM Tree t
WHERE t.location_type IN ('WAREHOUSE', 'ZONE')
   OR t.location_code = 'WH1-A-01'
ORDER BY t.SortKey;
```

**Result on both sides**

| LocationCode | TreeLevel | TreePath | IsLeaf |
|---|---|---|---|
| WH1 | 1 | /WH1 | 0 |
| WH1-A | 2 | /WH1/WH1-A | 0 |
| WH1-A-01 | 3 | /WH1/WH1-A/WH1-A-01 | 0 |
| WH1-B | 2 | /WH1/WH1-B | 0 |
| WH1-C | 2 | /WH1/WH1-C | 0 |
| WH1-D | 2 | /WH1/WH1-D | 0 |

The sort key is the part that is usually missing. `ORDER BY TreePath` looks the same as long as no code contains a character that sorts before the separator. The codes here contain `-`, which does sort before `/`. The key therefore numbers the siblings instead.

### 2. From a bin up to the root

**Oracle**

```sql
SELECT LEVEL AS StepNo, t.location_code AS LocationCode, t.location_type AS LocationType
FROM locations t
START WITH t.location_code = 'WH1-B-03-007'
CONNECT BY t.location_id = PRIOR t.parent_location_id
ORDER BY LEVEL;
```

**SQL Server**

```sql
WITH Ancestors AS (
    SELECT t.location_code, t.location_type, t.parent_location_id, 1 AS StepNo
    FROM dbo.Locations t
    WHERE t.location_code = 'WH1-B-03-007'

    UNION ALL

    SELECT p.location_code, p.location_type, p.parent_location_id, a.StepNo + 1
    FROM dbo.Locations p
    JOIN Ancestors a
        ON p.location_id = a.parent_location_id
)
SELECT a.StepNo, a.location_code AS LocationCode, a.location_type AS LocationType
FROM Ancestors a
ORDER BY a.StepNo;
```

**Result on both sides**

| StepNo | LocationCode | LocationType |
|---|---|---|
| 1 | WH1-B-03-007 | BIN |
| 2 | WH1-B-03 | AISLE |
| 3 | WH1-B | ZONE |
| 4 | WH1 | WAREHOUSE |

The same table, but the join is reversed. Going up there is one parent per step, so nothing has to be sorted.

### 3. Totals per branch

**Oracle**

```sql
SELECT q.zone_code AS ZoneCode, SUM(s.quantity) AS Quantity, COUNT(*) AS StockRows
FROM (SELECT CONNECT_BY_ROOT t.location_code AS zone_code, t.location_id
      FROM locations t
      START WITH t.location_type = 'ZONE'
      CONNECT BY PRIOR t.location_id = t.parent_location_id) q, stock s
WHERE s.location_id = q.location_id
GROUP BY q.zone_code
ORDER BY q.zone_code;
```

**SQL Server**

```sql
WITH Branch AS (
    SELECT t.location_id, t.location_code AS zone_code
    FROM dbo.Locations t
    WHERE t.location_type = 'ZONE'

    UNION ALL

    SELECT c.location_id, b.zone_code -- carried along unchanged, that is CONNECT_BY_ROOT
    FROM dbo.Locations c
    JOIN Branch b
        ON c.parent_location_id = b.location_id
)
SELECT b.zone_code AS ZoneCode, SUM(s.quantity) AS Quantity, COUNT(*) AS StockRows
FROM Branch b
JOIN dbo.Stock s
    ON s.location_id = b.location_id
GROUP BY b.zone_code
ORDER BY b.zone_code;
```

**Result on both sides**

| ZoneCode | Quantity | StockRows |
|---|---|---|
| WH1-A | 9859.000 | 90 |
| WH1-B | 11438.000 | 91 |
| WH1-C | 10239.000 | 89 |
| WH1-D | 11143.500 | 90 |

Every bin has to know its zone. The CTE carries the code of the zone down through all levels, and a normal `GROUP BY` does the rest.

### 4. A circle in the data

**Oracle**

```sql
BEGIN
    FOR r IN (WITH links AS (SELECT 1 AS id, 3 AS parent_id FROM DUAL UNION ALL
                             SELECT 2, 1 FROM DUAL UNION ALL
                             SELECT 3, 2 FROM DUAL)
              SELECT l.id FROM links l
              START WITH l.id = 1
              CONNECT BY PRIOR l.id = l.parent_id) LOOP
        NULL;
    END LOOP;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ErrorText');
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/
```

**SQL Server**

```sql
BEGIN TRY
    DECLARE @Rows INT;
    WITH Links AS (SELECT v.id, v.parent_id FROM (VALUES (1, 3), (2, 1), (3, 2)) v (id, parent_id)),
    Tree AS (
        SELECT l.id FROM Links l WHERE l.id = 1
        UNION ALL
        SELECT l.id FROM Links l JOIN Tree t ON l.parent_id = t.id
    )
    SELECT @Rows = COUNT(*) FROM Tree;
END TRY
BEGIN CATCH
    SELECT CONCAT('Msg ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()) AS ErrorText;
END CATCH;
```

**Result in Oracle**

| ErrorText |
|---|
| ORA-01436: CONNECT BY loop in user data |

**Result in SQL Server**

| ErrorText |
|---|
| Msg 530: The statement terminated. The maximum recursion 100 has been exhausted before statement completion. |

Both databases stop, but for different reasons. Oracle recognises the circle. SQL Server counts to 100 and gives up, so a tree that is only very deep raises the same error.

### 5. A circle, stopped by hand

**Oracle**

```sql
WITH links AS (SELECT 1 AS id, 3 AS parent_id FROM DUAL UNION ALL
               SELECT 2, 1 FROM DUAL UNION ALL
               SELECT 3, 2 FROM DUAL)
SELECT l.id AS Id, LEVEL AS TreeLevel, CONNECT_BY_ISCYCLE AS ClosesCircle
FROM links l
START WITH l.id = 1
CONNECT BY NOCYCLE PRIOR l.id = l.parent_id
ORDER BY LEVEL;
```

**SQL Server**

```sql
WITH Links AS (SELECT v.id, v.parent_id FROM (VALUES (1, 3), (2, 1), (3, 2)) v (id, parent_id)),
Tree AS (
    SELECT l.id, 1 AS TreeLevel, CAST(CONCAT('/', l.id, '/') AS VARCHAR(400)) AS Visited
    FROM Links l
    WHERE l.id = 1

    UNION ALL

    SELECT l.id, t.TreeLevel + 1, CAST(CONCAT(t.Visited, l.id, '/') AS VARCHAR(400))
    FROM Links l
    JOIN Tree t
        ON l.parent_id = t.id
    WHERE t.Visited NOT LIKE CONCAT('%/', l.id, '/%')
)
SELECT t.id AS Id, t.TreeLevel,
       IIF(EXISTS (SELECT 1 FROM Links l
                   WHERE l.parent_id = t.id
                     AND t.Visited LIKE CONCAT('%/', l.id, '/%')), 1, 0) AS ClosesCircle
FROM Tree t
ORDER BY t.TreeLevel;
```

**Result on both sides**

| Id | TreeLevel | ClosesCircle |
|---|---|---|
| 1 | 1 | 0 |
| 2 | 2 | 0 |
| 3 | 3 | 1 |

The path of visited ids replaces `NOCYCLE`. The separators around each id matter, otherwise 1 would be found inside 11.

### 6. Generating rows

**Oracle**

```sql
SELECT LEVEL AS DayNo, TO_CHAR(DATE '2026-03-01' + LEVEL, 'YYYY-MM-DD') AS CalendarDay
FROM DUAL
CONNECT BY LEVEL <= 3;
```

**SQL Server**

```sql
SELECT g.value AS DayNo,
       CONVERT(CHAR(10), DATEADD(DAY, g.value, CAST('2026-03-01' AS DATE)), 120) AS CalendarDay
FROM GENERATE_SERIES(1, 3) g
ORDER BY g.value;
```

**Result on both sides**

| DayNo | CalendarDay |
|---|---|
| 1 | 2026-03-02 |
| 2 | 2026-03-03 |
| 3 | 2026-03-04 |

`CONNECT BY LEVEL` was a trick to produce rows and has nothing to do with a tree. `GENERATE_SERIES` exists from SQL Server 2022. Translating this into a recursive CTE works, but it is slower and hides the intention.

---

## Part 2: Everyday Syntax

### 1. NVL

**Oracle**

```sql
SELECT o.order_number AS OrderNumber,
       NVL(o.carrier_code, 'NOT ASSIGNED YET') AS Carrier
FROM shipping_orders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;
```

**SQL Server**

```sql
SELECT o.order_number AS OrderNumber,
       ISNULL(o.carrier_code, 'NOT ASSIGNED YET') AS CarrierIsNull,
       COALESCE(o.carrier_code, 'NOT ASSIGNED YET') AS CarrierCoalesce
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;
```

**Result in Oracle**

| ORDERNUMBER | CARRIER |
|---|---|
| SO-000001 | EXP |
| SO-000005 | NOT ASSIGNED YET |

**Result in SQL Server**

| OrderNumber | CarrierIsNull | CarrierCoalesce |
|---|---|---|
| SO-000001 | EXP | EXP |
| SO-000005 | NOT ASSIGN | NOT ASSIGNED YET |

`ISNULL` takes the length of its first argument. The column is `VARCHAR(10)`, so the text is cut after 10 characters and no error appears. `COALESCE` does not do that.

### 2. NVL2

**Oracle**

```sql
SELECT o.order_number AS OrderNumber,
       NVL2(o.tracking_number, 'sent', 'not sent') AS SendState
FROM shipping_orders o
WHERE o.order_id IN (1, 600)
ORDER BY o.order_id;
```

**SQL Server**

```sql
SELECT o.order_number AS OrderNumber,
       IIF(o.tracking_number IS NOT NULL, 'sent', 'not sent') AS SendState
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 600)
ORDER BY o.order_id;
```

**Result on both sides**

| OrderNumber | SendState |
|---|---|
| SO-000001 | sent |
| SO-000600 | not sent |

The order of the arguments stays: first the value for *not* `NULL`.

### 3. DECODE

**Oracle**

```sql
SELECT o.order_number AS OrderNumber,
       DECODE(o.carrier_code, 'EXP', 'Express', NULL, 'Unassigned', 'Other') AS Carrier
FROM shipping_orders o
WHERE o.order_id IN (1, 2, 5)
ORDER BY o.order_id;
```

**SQL Server**

```sql
SELECT o.order_number AS OrderNumber,
       CASE WHEN o.carrier_code = 'EXP' THEN 'Express'
            WHEN o.carrier_code IS NULL THEN 'Unassigned'
            ELSE 'Other' END AS Carrier,
       CASE o.carrier_code WHEN 'EXP' THEN 'Express'
                           WHEN NULL THEN 'Unassigned'
                           ELSE 'Other' END AS WrongCarrier
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 2, 5)
ORDER BY o.order_id;
```

**Result in Oracle**

| ORDERNUMBER | CARRIER |
|---|---|
| SO-000001 | Express |
| SO-000002 | Other |
| SO-000005 | Unassigned |

**Result in SQL Server**

| OrderNumber | Carrier | WrongCarrier |
|---|---|---|
| SO-000001 | Express | Express |
| SO-000002 | Other | Other |
| SO-000005 | Unassigned | Other |

`DECODE` finds `NULL`. `CASE x WHEN NULL` never does, and the last column shows what a literal translation gives.

### 4. SYSDATE

**Oracle**

```sql
SELECT CASE WHEN SYSDATE = CAST(SYSTIMESTAMP AS DATE)
            THEN 'whole seconds' END AS SysdatePrecision,
       TO_CHAR(SYSDATE + 1, 'YYYY-MM-DD') AS Tomorrow
FROM DUAL;
```

**SQL Server**

```sql
SELECT CASE WHEN DATEPART(NANOSECOND, DATETRUNC(SECOND, SYSDATETIME())) = 0
            THEN 'whole seconds' END AS SysdatePrecision,
       CONVERT(CHAR(10), DATEADD(DAY, 1, SYSDATETIME()), 120) AS Tomorrow;
```

**Result on both sides**

| SysdatePrecision | Tomorrow |
|---|---|
| whole seconds | 2026-12-27 |

`SYSDATE` has whole seconds, `SYSDATETIME()` has seven decimals. `SYSDATE + 1` is a day in Oracle. `SYSDATETIME() + 1` is an error, only the old type `DATETIME` allows it.

### 5. TRUNC on a date

**Oracle**

```sql
SELECT TO_CHAR(TRUNC(o.order_date), 'YYYY-MM-DD HH24:MI') AS DayStart,
       TO_CHAR(TRUNC(o.order_date, 'MM'), 'YYYY-MM-DD') AS MonthStart,
       TO_CHAR(TRUNC(o.order_date, 'HH24'), 'HH24:MI') AS HourStart
FROM shipping_orders o
WHERE o.order_id = 123;
```

**SQL Server**

```sql
SELECT CONVERT(CHAR(16), DATETRUNC(DAY, o.order_date), 120) AS DayStart,
       CONVERT(CHAR(10), DATETRUNC(MONTH, o.order_date), 120) AS MonthStart,
       CONVERT(CHAR(5), DATETRUNC(HOUR, o.order_date), 108) AS HourStart
FROM dbo.ShippingOrders o
WHERE o.order_id = 123;
```

**Result on both sides**

| DayStart | MonthStart | HourStart |
|---|---|---|
| 2026-03-14 00:00 | 2026-03-01 | 03:00 |

`DATETRUNC` exists from SQL Server 2022. Before that, `CAST(x AS DATE)` for a day and `DATEFROMPARTS` for a month.

### 6. TO_CHAR

**Oracle**

```sql
SELECT TO_CHAR(o.order_date, 'YYYY-MM-DD HH24:MI:SS') AS IsoText,
       TO_CHAR(o.order_date, 'DD.MM.YYYY') AS LocalText,
       TO_CHAR(1234.5, 'FM9990.00') AS NumberText
FROM shipping_orders o
WHERE o.order_id = 123;
```

**SQL Server**

```sql
SELECT CONVERT(CHAR(19), o.order_date, 120) AS IsoText,
       CONVERT(CHAR(10), o.order_date, 104) AS LocalText,
       CONVERT(VARCHAR(20), CAST(1234.5 AS DECIMAL(12, 2))) AS NumberText
FROM dbo.ShippingOrders o
WHERE o.order_id = 123;
```

**Result on both sides**

| IsoText | LocalText | NumberText |
|---|---|---|
| 2026-03-14 03:51:00 | 14.03.2026 | 1234.50 |

`CONVERT` uses style numbers. `FORMAT` reads more like `TO_CHAR`, but it is much slower on many rows. In `FORMAT`, `mm` means minutes and `MM` months.

### 7. TO_DATE

**Oracle**

```sql
SELECT TO_CHAR(TO_DATE('05.03.2026 14:30', 'DD.MM.YYYY HH24:MI'), 'YYYY-MM-DD HH24:MI') AS Parsed
FROM DUAL;
```

**SQL Server**

```sql
SELECT CONVERT(CHAR(16), CONVERT(DATETIME2(0), '05.03.2026 14:30', 104), 120) AS Parsed,
       TRY_CONVERT(DATETIME2(0), '31.02.2026', 104) AS ImpossibleDate;
```

**Result in Oracle**

| PARSED |
|---|
| 2026-03-05 14:30 |

**Result in SQL Server**

| Parsed | ImpossibleDate |
|---|---|
| 2026-03-05 14:30 | `NULL` |

Always give the style. Without it the result depends on the language of the session, and 05.03. can become May 3rd. `TRY_CONVERT` returns `NULL` instead of an error.

### 8. ROWNUM: the first rows

**Oracle**

```sql
SELECT q.item_code AS ItemCode, q.unit_price AS UnitPrice
FROM (SELECT i.item_code, i.unit_price
      FROM items i
      ORDER BY i.unit_price DESC) q
WHERE ROWNUM <= 3;
```

**SQL Server**

```sql
SELECT TOP (3) i.item_code AS ItemCode, i.unit_price AS UnitPrice
FROM dbo.Items i
ORDER BY i.unit_price DESC;
```

**Result on both sides**

| ItemCode | UnitPrice |
|---|---|
| ITM-0120 | 138.80 |
| ITM-0119 | 137.69 |
| ITM-0118 | 136.57 |

`ROWNUM` is given out before the sort, so Oracle needs the subquery. `TOP` works together with `ORDER BY` in the same query.

### 9. ROWNUM: a page

**Oracle**

```sql
SELECT p.item_code AS ItemCode, p.unit_price AS UnitPrice
FROM (SELECT q.item_code, q.unit_price, ROWNUM AS rn
      FROM (SELECT i.item_code, i.unit_price
            FROM items i
            ORDER BY i.unit_price DESC) q
      WHERE ROWNUM <= 6) p
WHERE p.rn > 3
ORDER BY p.rn;
```

**SQL Server**

```sql
SELECT i.item_code AS ItemCode, i.unit_price AS UnitPrice
FROM dbo.Items i
ORDER BY i.unit_price DESC
OFFSET 3 ROWS FETCH NEXT 3 ROWS ONLY;
```

**Result on both sides**

| ItemCode | UnitPrice |
|---|---|
| ITM-0117 | 135.46 |
| ITM-0116 | 134.34 |
| ITM-0115 | 133.23 |

`TOP` cannot skip rows, `OFFSET FETCH` can. Both need an `ORDER BY` that gives one clear order, otherwise a row can appear on two pages.

### 10. Joining text

**Oracle**

```sql
SELECT 'Order ' || o.order_number || ' by ' || o.carrier_code || '.' AS Label
FROM shipping_orders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;
```

**SQL Server**

```sql
SELECT CONCAT('Order ', o.order_number, ' by ', o.carrier_code, '.') AS Label,
       'Order ' + o.order_number + ' by ' + o.carrier_code + '.' AS WrongLabel
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;
```

**Result in Oracle**

| LABEL |
|---|
| Order SO-000001 by EXP. |
| Order SO-000005 by . |

**Result in SQL Server**

| Label | WrongLabel |
|---|---|
| Order SO-000001 by EXP. | Order SO-000001 by EXP. |
| Order SO-000005 by . | `NULL` |

`||` becomes `CONCAT`, not `+`. See trap 2 in folder [`06`](../06-Traps/).

### 11. DUAL

**Oracle**

```sql
SELECT 40 + 2 AS Answer FROM DUAL;
```

**SQL Server**

```sql
SELECT 40 + 2 AS Answer;
```

**Result on both sides**

| Answer |
|---|
| 42 |

`FROM` is optional in T-SQL, so `DUAL` is simply left out.

### 12. SUBSTR

**Oracle**

```sql
SELECT SUBSTR('WH1-A-01-007', 5, 1) AS ZoneCode,
       SUBSTR('WH1-A-01-007', 5) AS FromZone,
       SUBSTR('WH1-A-01-007', -3) AS BinCode
FROM DUAL;
```

**SQL Server**

```sql
SELECT SUBSTRING('WH1-A-01-007', 5, 1) AS ZoneCode,
       SUBSTRING('WH1-A-01-007', 5, 8000) AS FromZone,
       RIGHT('WH1-A-01-007', 3) AS BinCode,
       SUBSTRING('WH1-A-01-007', -3, 6) AS WrongBinCode;
```

**Result in Oracle**

| ZONECODE | FROMZONE | BINCODE |
|---|---|---|
| A | A-01-007 | 007 |

**Result in SQL Server**

| ZoneCode | FromZone | BinCode | WrongBinCode |
|---|---|---|---|
| A | A-01-007 | 007 | WH |

A negative position counts from the end in Oracle. In T-SQL it means a place before the text, and the result is wrong without an error. The length is required up to SQL Server 2022.

### 13. INSTR

**Oracle**

```sql
SELECT INSTR('WH1-A-01-007', '-') AS FirstDash,
       INSTR('WH1-A-01-007', '-', 1, 2) AS SecondDash,
       INSTR('WH1-A-01-007', '#') AS NotFound
FROM DUAL;
```

**SQL Server**

```sql
SELECT CHARINDEX('-', 'WH1-A-01-007') AS FirstDash,
       CHARINDEX('-', 'WH1-A-01-007', CHARINDEX('-', 'WH1-A-01-007') + 1) AS SecondDash,
       CHARINDEX('#', 'WH1-A-01-007') AS NotFound;
```

**Result on both sides**

| FirstDash | SecondDash | NotFound |
|---|---|---|
| 4 | 6 | 0 |

**The arguments are the other way round.** `CHARINDEX` has no parameter for the n-th occurrence, so the call is nested.

### 14. Sequences

**Oracle**

```sql
CREATE SEQUENCE seq_reference_demo START WITH 100;
SELECT seq_reference_demo.NEXTVAL AS NewKey FROM DUAL;
SELECT seq_reference_demo.CURRVAL AS SameKeyAgain FROM DUAL;
DROP SEQUENCE seq_reference_demo;
```

**SQL Server**

```sql
CREATE SEQUENCE dbo.SeqReferenceDemo AS INT START WITH 100;
DECLARE @NewKey INT = NEXT VALUE FOR dbo.SeqReferenceDemo;
SELECT @NewKey AS NewKey;
SELECT @NewKey AS SameKeyAgain;
DROP SEQUENCE dbo.SeqReferenceDemo;
```

**Result on both sides**

| NewKey |
|---|
| 100 |
| SameKeyAgain |
| 100 |

There is no `CURRVAL`. The value goes into a variable. `sys.sequences.current_value` is not a replacement, because it also shows the numbers other sessions took.

### 15. LISTAGG

**Oracle**

```sql
SELECT l.order_id AS OrderId,
       LISTAGG(i.item_code, ', ') WITHIN GROUP (ORDER BY i.item_code) AS ItemList
FROM order_lines l, items i
WHERE l.item_id = i.item_id
  AND l.order_id IN (2, 3)
GROUP BY l.order_id
ORDER BY l.order_id;
```

**SQL Server**

```sql
SELECT l.order_id AS OrderId,
       STRING_AGG(i.item_code, ', ') WITHIN GROUP (ORDER BY i.item_code) AS ItemList
FROM dbo.OrderLines l
JOIN dbo.Items i
    ON l.item_id = i.item_id
WHERE l.order_id IN (2, 3)
GROUP BY l.order_id
ORDER BY l.order_id;
```

**Result on both sides**

| OrderId | ItemList |
|---|---|
| 2 | ITM-0046, ITM-0077, ITM-0108 |
| 3 | ITM-0026, ITM-0053, ITM-0084, ITM-0115 |

Almost the same. Both skip `NULL`. For lists over 8000 bytes `STRING_AGG` needs `CAST(x AS VARCHAR(MAX))` inside.

### 16. Analytic functions

**Oracle**

```sql
SELECT o.order_number AS OrderNumber,
       ROW_NUMBER() OVER (ORDER BY o.order_date) AS RowNo,
       LAG(o.order_number) OVER (ORDER BY o.order_date) AS PreviousOrder,
       COUNT(*) OVER (PARTITION BY o.carrier_code) AS SameCarrier
FROM shipping_orders o
WHERE o.order_id BETWEEN 1 AND 6
ORDER BY o.order_date;
```

**SQL Server**

```sql
SELECT o.order_number AS OrderNumber,
       ROW_NUMBER() OVER (ORDER BY o.order_date) AS RowNo,
       LAG(o.order_number) OVER (ORDER BY o.order_date) AS PreviousOrder,
       COUNT(*) OVER (PARTITION BY o.carrier_code) AS SameCarrier
FROM dbo.ShippingOrders o
WHERE o.order_id BETWEEN 1 AND 6
ORDER BY o.order_date;
```

**Result on both sides**

| OrderNumber | RowNo | PreviousOrder | SameCarrier |
|---|---|---|---|
| SO-000001 | 1 | `NULL` | 2 |
| SO-000002 | 2 | SO-000001 | 2 |
| SO-000003 | 3 | SO-000002 | 1 |
| SO-000004 | 4 | SO-000003 | 2 |
| SO-000005 | 5 | SO-000004 | 1 |
| SO-000006 | 6 | SO-000005 | 2 |

**Word for word the same**, only the table name changes. The place of `NULL` in `ORDER BY` still differs, see trap 7. Oracle's `KEEP (DENSE_RANK FIRST ...)` and `RATIO_TO_REPORT` have no direct counterpart.

### 17. GREATEST and LEAST

**Oracle**

```sql
SELECT GREATEST(3, 7) AS BothGiven,
       GREATEST(3, NULL) AS OneMissing
FROM DUAL;
```

**SQL Server**

```sql
SELECT GREATEST(3, 7) AS BothGiven,
       GREATEST(3, NULL) AS OneMissing;
```

**Result in Oracle**

| BOTHGIVEN | ONEMISSING |
|---|---|
| 7 | `NULL` |

**Result in SQL Server**

| BothGiven | OneMissing |
|---|---|
| 7 | 3 |

Same name, different result. Oracle returns `NULL` as soon as one value is missing, SQL Server ignores the missing one.

### 18. ADD_MONTHS

**Oracle**

```sql
SELECT TO_CHAR(ADD_MONTHS(DATE '2026-02-28', 1), 'YYYY-MM-DD') AS OneMonthLater
FROM DUAL;
```

**SQL Server**

```sql
SELECT CONVERT(CHAR(10), DATEADD(MONTH, 1, CAST('2026-02-28' AS DATE)), 120) AS OneMonthLater,
       CONVERT(CHAR(10), EOMONTH('2026-02-28', 1), 120) AS EndOfNextMonth;
```

**Result in Oracle**

| ONEMONTHLATER |
|---|
| 2026-03-31 |

**Result in SQL Server**

| OneMonthLater | EndOfNextMonth |
|---|---|
| 2026-03-28 | 2026-03-31 |

If the date is the last day of its month, Oracle stays on the last day. `DATEADD` keeps the day number.

---

## Part 3: Dictionary

### 1. Tables

**Oracle**

```sql
SELECT COUNT(*) AS TableCount FROM user_tables;
```

**SQL Server**

```sql
SELECT COUNT(*) AS TableCount FROM sys.tables;
```

**Result in Oracle**

| TABLECOUNT |
|---|
| 8 |

**Result in SQL Server**

| TableCount |
|---|
| 7 |

`USER_TABLES` shows the objects of the user, `sys.tables` those of the database. Oracle counts one more, the global temporary table.

### 2. Columns and types

**Oracle**

```sql
SELECT c.column_name AS ColumnName, c.data_type AS DataType, c.nullable AS IsOptional
FROM user_tab_columns c
WHERE c.table_name = 'STOCK'
ORDER BY c.column_id;
```

**SQL Server**

```sql
SELECT c.name AS ColumnName, TYPE_NAME(c.user_type_id) AS DataType,
       IIF(c.is_nullable = 1, 'Y', 'N') AS IsOptional
FROM sys.columns c
WHERE c.object_id = OBJECT_ID('dbo.Stock')
ORDER BY c.column_id;
```

**Result in Oracle**

| COLUMNNAME | DATATYPE | ISOPTIONAL |
|---|---|---|
| STOCK_ID | NUMBER | N |
| ITEM_ID | NUMBER | N |
| LOCATION_ID | NUMBER | N |
| LOT_NUMBER | VARCHAR2 | Y |
| QUANTITY | NUMBER | N |
| LAST_COUNT_DATE | DATE | Y |

**Result in SQL Server**

| ColumnName | DataType | IsOptional |
|---|---|---|
| stock_id | int | N |
| item_id | int | N |
| location_id | int | N |
| lot_number | varchar | Y |
| lot_length | int | Y |
| quantity | decimal | N |
| last_count_date | datetime2 | Y |

`lot_length` was added in the target. `INFORMATION_SCHEMA.COLUMNS` also works, but it does not show computed columns and identity as such.

### 3. Constraints

**Oracle**

```sql
SELECT k.constraint_type AS ConstraintType, COUNT(*) AS HowMany
FROM user_constraints k
WHERE k.constraint_type <> 'C'
GROUP BY k.constraint_type
ORDER BY k.constraint_type;
```

**SQL Server**

```sql
SELECT o.type AS ConstraintType, COUNT(*) AS HowMany
FROM sys.objects o
WHERE o.type IN ('PK', 'UQ', 'F')
GROUP BY o.type
ORDER BY o.type;
```

**Result in Oracle**

| CONSTRAINTTYPE | HOWMANY |
|---|---|
| P | 7 |
| R | 7 |
| U | 6 |

**Result in SQL Server**

| ConstraintType | HowMany |
|---|---|
| F  | 7 |
| PK | 7 |
| UQ | 5 |

P is PK, R is F and U is UQ. The target has one `UQ` less, because the tracking number became a filtered index. `NOT NULL` is a check constraint in the Oracle dictionary, which is why type C is left out here.

### 4. Source code

**Oracle**

```sql
SELECT COUNT(DISTINCT s.name) AS ObjectsWithMerge
FROM user_source s
WHERE REGEXP_LIKE(s.text, '^\s*MERGE\s+INTO', 'i');
```

**SQL Server**

```sql
SELECT COUNT(*) AS ObjectsWithMerge
FROM sys.sql_modules m
WHERE m.definition LIKE '%MERGE INTO%';
```

**Result in Oracle**

| OBJECTSWITHMERGE |
|---|
| 1 |

**Result in SQL Server**

| ObjectsWithMerge |
|---|
| 0 |

Oracle stores one row per line, SQL Server the whole text in one value. A search for something that spans two lines works only in SQL Server.

### 5. What depends on a table

**Oracle**

```sql
SELECT d.name AS ObjectName, d.type AS ObjectType
FROM user_dependencies d
WHERE d.referenced_name = 'STOCK'
ORDER BY d.name, d.type;
```

**SQL Server**

```sql
SELECT OBJECT_NAME(d.referencing_id) AS ObjectName, o.type_desc AS ObjectType
FROM sys.sql_expression_dependencies d
JOIN sys.objects o
    ON d.referencing_id = o.object_id
WHERE d.referenced_id = OBJECT_ID('dbo.Stock')
  AND o.type IN ('V', 'P', 'FN', 'TR')
ORDER BY ObjectName;
```

**Result in Oracle**

| OBJECTNAME | OBJECTTYPE |
|---|---|
| PKG_WAREHOUSE | PACKAGE BODY |
| TRG_STOCK_BI | TRIGGER |
| VW_STOCK_BY_LOCATION | VIEW |

**Result in SQL Server**

| ObjectName | ObjectType |
|---|---|
| fn_GetAvailableQty | SQL_SCALAR_FUNCTION |
| usp_AllocateOrder | SQL_STORED_PROCEDURE |
| usp_ConfirmPick | SQL_STORED_PROCEDURE |
| usp_UpsertStock | SQL_STORED_PROCEDURE |
| vw_StockByLocation | VIEW |

In Oracle the whole package depends on the table. In SQL Server it is visible which procedure does. Neither sees dynamic SQL.

### 6. Invalid objects

**Oracle**

```sql
SELECT COUNT(*) AS InvalidObjects
FROM user_objects o
WHERE o.status = 'INVALID';
```

**SQL Server**

```sql
SELECT COUNT(*) AS UnresolvedReferences
FROM sys.sql_expression_dependencies d
WHERE d.referenced_id IS NULL
  AND d.referenced_schema_name IS NOT NULL
  AND d.referenced_schema_name <> 'sys';
```

**Result in Oracle**

| INVALIDOBJECTS |
|---|
| 0 |

**Result in SQL Server**

| UnresolvedReferences |
|---|
| 0 |

SQL Server has no status `INVALID`. A procedure that uses a table that does not exist is created without an error and fails when it runs. The query is the closest check. It skips names without a schema, because `inserted` and `deleted` inside a trigger are listed as unresolved too.

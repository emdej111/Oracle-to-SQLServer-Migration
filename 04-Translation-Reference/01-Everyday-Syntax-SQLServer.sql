/*
===============================================================================
FILE NAME:    01-Everyday-Syntax-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  The same tasks in both languages. SQL Server side.
===============================================================================
1. GOAL:       Look up how an Oracle expression is written in T-SQL.
2. TABLES:     dbo.ShippingOrders, dbo.OrderLines, dbo.Items (read only).
3. LOGIC:      - Every topic has the same number in both files.
               - The results are compared in the README.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: NVL
PRINT '== 01 NVL';
SELECT o.order_number AS OrderNumber,
       ISNULL(o.carrier_code, 'NOT ASSIGNED YET') AS CarrierIsNull,
       COALESCE(o.carrier_code, 'NOT ASSIGNED YET') AS CarrierCoalesce
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;
GO

-- STEP 2: NVL2
PRINT '== 02 NVL2';
SELECT o.order_number AS OrderNumber,
       IIF(o.tracking_number IS NOT NULL, 'sent', 'not sent') AS SendState
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 600)
ORDER BY o.order_id;
GO

-- STEP 3: DECODE
PRINT '== 03 DECODE';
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
GO

-- STEP 4: SYSDATE
PRINT '== 04 SYSDATE';
SELECT CASE WHEN DATEPART(NANOSECOND, DATETRUNC(SECOND, SYSDATETIME())) = 0
            THEN 'whole seconds' END AS SysdatePrecision,
       CONVERT(CHAR(10), DATEADD(DAY, 1, SYSDATETIME()), 120) AS Tomorrow;
GO

-- STEP 5: TRUNC on a date
PRINT '== 05 TRUNC on a date';
SELECT CONVERT(CHAR(16), DATETRUNC(DAY, o.order_date), 120) AS DayStart,
       CONVERT(CHAR(10), DATETRUNC(MONTH, o.order_date), 120) AS MonthStart,
       CONVERT(CHAR(5), DATETRUNC(HOUR, o.order_date), 108) AS HourStart
FROM dbo.ShippingOrders o
WHERE o.order_id = 123;
GO

-- STEP 6: TO_CHAR
PRINT '== 06 TO_CHAR';
SELECT CONVERT(CHAR(19), o.order_date, 120) AS IsoText,
       CONVERT(CHAR(10), o.order_date, 104) AS LocalText,
       CONVERT(VARCHAR(20), CAST(1234.5 AS DECIMAL(12, 2))) AS NumberText
FROM dbo.ShippingOrders o
WHERE o.order_id = 123;
GO

-- STEP 7: TO_DATE
PRINT '== 07 TO_DATE';
SELECT CONVERT(CHAR(16), CONVERT(DATETIME2(0), '05.03.2026 14:30', 104), 120) AS Parsed,
       TRY_CONVERT(DATETIME2(0), '31.02.2026', 104) AS ImpossibleDate;
GO

-- STEP 8: ROWNUM: the first rows
PRINT '== 08 ROWNUM: the first rows';
SELECT TOP (3) i.item_code AS ItemCode, i.unit_price AS UnitPrice
FROM dbo.Items i
ORDER BY i.unit_price DESC;
GO

-- STEP 9: ROWNUM: a page
PRINT '== 09 ROWNUM: a page';
SELECT i.item_code AS ItemCode, i.unit_price AS UnitPrice
FROM dbo.Items i
ORDER BY i.unit_price DESC
OFFSET 3 ROWS FETCH NEXT 3 ROWS ONLY;
GO

-- STEP 10: Joining text
PRINT '== 10 Joining text';
SELECT CONCAT('Order ', o.order_number, ' by ', o.carrier_code, '.') AS Label,
       'Order ' + o.order_number + ' by ' + o.carrier_code + '.' AS WrongLabel
FROM dbo.ShippingOrders o
WHERE o.order_id IN (1, 5)
ORDER BY o.order_id;
GO

-- STEP 11: DUAL
PRINT '== 11 DUAL';
SELECT 40 + 2 AS Answer;
GO

-- STEP 12: SUBSTR
PRINT '== 12 SUBSTR';
SELECT SUBSTRING('WH1-A-01-007', 5, 1) AS ZoneCode,
       SUBSTRING('WH1-A-01-007', 5, 8000) AS FromZone,
       RIGHT('WH1-A-01-007', 3) AS BinCode,
       SUBSTRING('WH1-A-01-007', -3, 6) AS WrongBinCode;
GO

-- STEP 13: INSTR
PRINT '== 13 INSTR';
SELECT CHARINDEX('-', 'WH1-A-01-007') AS FirstDash,
       CHARINDEX('-', 'WH1-A-01-007', CHARINDEX('-', 'WH1-A-01-007') + 1) AS SecondDash,
       CHARINDEX('#', 'WH1-A-01-007') AS NotFound;
GO

-- STEP 14: Sequences
PRINT '== 14 Sequences';
CREATE SEQUENCE dbo.SeqReferenceDemo AS INT START WITH 100;
DECLARE @NewKey INT = NEXT VALUE FOR dbo.SeqReferenceDemo;
SELECT @NewKey AS NewKey;
SELECT @NewKey AS SameKeyAgain;
DROP SEQUENCE dbo.SeqReferenceDemo;
GO

-- STEP 15: LISTAGG
PRINT '== 15 LISTAGG';
SELECT l.order_id AS OrderId,
       STRING_AGG(i.item_code, ', ') WITHIN GROUP (ORDER BY i.item_code) AS ItemList
FROM dbo.OrderLines l
JOIN dbo.Items i
    ON l.item_id = i.item_id
WHERE l.order_id IN (2, 3)
GROUP BY l.order_id
ORDER BY l.order_id;
GO

-- STEP 16: Analytic functions
PRINT '== 16 Analytic functions';
SELECT o.order_number AS OrderNumber,
       ROW_NUMBER() OVER (ORDER BY o.order_date) AS RowNo,
       LAG(o.order_number) OVER (ORDER BY o.order_date) AS PreviousOrder,
       COUNT(*) OVER (PARTITION BY o.carrier_code) AS SameCarrier
FROM dbo.ShippingOrders o
WHERE o.order_id BETWEEN 1 AND 6
ORDER BY o.order_date;
GO

-- STEP 17: GREATEST and LEAST
PRINT '== 17 GREATEST and LEAST';
SELECT GREATEST(3, 7) AS BothGiven,
       GREATEST(3, NULL) AS OneMissing;
GO

-- STEP 18: ADD_MONTHS
PRINT '== 18 ADD_MONTHS';
SELECT CONVERT(CHAR(10), DATEADD(MONTH, 1, CAST('2026-02-28' AS DATE)), 120) AS OneMonthLater,
       CONVERT(CHAR(10), EOMONTH('2026-02-28', 1), 120) AS EndOfNextMonth;
GO

/*
LOGIC EXPLANATION:
1. Columns whose name starts with "Wrong" show the result of a literal translation.
2. The files only read, the demo sequence is dropped again.
*/

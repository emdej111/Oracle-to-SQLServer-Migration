/*
===============================================================================
FILE NAME:    07-Null-In-Sort-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  NULL is sorted last or first.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.Stock, dbo.ShippingOrders. Everything is rolled back.
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: The bins of one item, ORDER BY taken over word for word
PRINT '== 1 Bins of item 4';
SELECT s.stock_id AS StockId, CONVERT(CHAR(10), s.last_count_date, 120) AS LastCount
FROM dbo.Stock s
WHERE s.item_id = 4
ORDER BY s.last_count_date, s.stock_id;
GO

-- STEP 2: The translated procedure, and a copy of it without the rule for NULL
-- The copy is made from the real text, so nothing else is different
PRINT '== 2 Bins chosen by allocate_order for SO-000436';
BEGIN TRANSACTION;

DECLARE @Rule NVARCHAR(200) = N'CASE WHEN f.last_count_date IS NULL THEN 1 ELSE 0 END,',
        @Text NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('warehouse.usp_AllocateOrder'));

IF CHARINDEX(@Rule, @Text) = 0
    THROW 50998, 'The rule was not found, the demonstration would be wrong.', 1;

SET @Text = REPLACE(REPLACE(@Text, @Rule, N''), N'usp_AllocateOrder', N'usp_AllocateOrderLiteral');
SET @Text = REPLACE(@Text, N'CREATE OR ALTER PROCEDURE', N'CREATE PROCEDURE');
EXEC (@Text);

CREATE TABLE #Result (Version VARCHAR(20), line_no INT, item_id INT, stock_id INT, quantity DECIMAL(12, 3));

SAVE TRANSACTION BeforeAllocation;
EXEC warehouse.usp_AllocateOrder 436;
DECLARE @Translated TABLE (line_no INT, item_id INT, stock_id INT, quantity DECIMAL(12, 3));
INSERT INTO @Translated
SELECT l.line_no, l.item_id, t.stock_id, t.quantity
FROM dbo.PickTasks t
JOIN dbo.OrderLines l ON t.order_line_id = l.order_line_id
WHERE l.order_id = 436;
ROLLBACK TRANSACTION BeforeAllocation; -- the table variable keeps its rows

EXEC warehouse.usp_AllocateOrderLiteral 436;

SELECT a.line_no AS [LineNo], a.item_id AS ItemId, a.stock_id AS StockTranslated,
       t.stock_id AS StockLiteral, a.quantity AS Quantity
FROM @Translated a
JOIN dbo.OrderLines l ON l.order_id = 436 AND l.line_no = a.line_no
JOIN dbo.PickTasks t ON t.order_line_id = l.order_line_id
ORDER BY a.line_no, a.stock_id;

ROLLBACK TRANSACTION;
GO

-- STEP 3: How many items are affected
PRINT '== 3 Items whose first bin depends on the place of NULL';
SELECT COUNT(*) AS Items
FROM (SELECT DISTINCT s.item_id,
             FIRST_VALUE(s.stock_id) OVER (PARTITION BY s.item_id
                 ORDER BY IIF(s.last_count_date IS NULL, 1, 0), s.last_count_date, s.stock_id) AS BinLast,
             FIRST_VALUE(s.stock_id) OVER (PARTITION BY s.item_id
                 ORDER BY s.last_count_date, s.stock_id) AS BinFirst
      FROM dbo.Stock s) q
WHERE q.BinLast <> q.BinFirst;
GO

/*
LOGIC EXPLANATION:
1. SQL Server treats NULL as smaller than every value and has no NULLS LAST. The rule has to be written as an additional sort column.
2. The order is filled completely in both versions, no quantity is wrong. The picker is only sent to a bin that nobody has ever counted.
*/

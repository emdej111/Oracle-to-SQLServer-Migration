/*
===============================================================================
FILE NAME:    09-Integer-Division-SQLServer.sql
PROJECT:      Oracle to SQL Server Migration
AUTHOR:       emdej111 - Monika Jurak
DATE:         26-12-2026
RUNS ON:      SQL Server
DESCRIPTION:  1/2 is a half or zero.
===============================================================================
1. GOAL:       Show the behaviour of SQL Server on the same data.
2. TABLES:     dbo.OrderLines, dbo.ShippingOrders (read only).
3. LOGIC:      - The numbered results have the same number in the other file.
===============================================================================
*/

USE WarehouseOps;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- STEP 1: Two whole numbers
PRINT '== 1 One divided by two';
SELECT 1/2 AS Half, 1.0/2 AS HalfAsDecimal;

-- STEP 2: Orders that were shipped incomplete, with INT and with the DECIMAL of the target
PRINT '== 2 Share of picked pieces, incomplete orders';
SELECT COUNT(*) AS Orders,
       SUM(IIF(q.ShareInt = 0, 1, 0)) AS ShownAsZeroInt,
       SUM(IIF(q.ShareDecimal = 0, 1, 0)) AS ShownAsZeroDecimal,
       CAST(MIN(q.ShareDecimal) AS DECIMAL(9, 2)) AS LowestShare
FROM (SELECT SUM(CAST(l.picked_qty AS INT)) / SUM(CAST(l.ordered_qty AS INT)) AS ShareInt,
             SUM(l.picked_qty) / SUM(l.ordered_qty) AS ShareDecimal
      FROM dbo.ShippingOrders o
      JOIN dbo.OrderLines l
          ON o.order_id = l.order_id
      WHERE o.status = 'SHIPPED'
      GROUP BY o.order_id
      HAVING SUM(l.picked_qty) < SUM(l.ordered_qty)) q;

-- STEP 3: Division by zero is loud
PRINT '== 3 Division by zero';
BEGIN TRY
    DECLARE @Result INT, @Zero INT = 0;
    SET @Result = 1 / @Zero;
END TRY
BEGIN CATCH
    SELECT CONCAT('Msg ', ERROR_NUMBER(), ': ', ERROR_MESSAGE()) AS ErrorText;
END CATCH;
GO

/*
LOGIC EXPLANATION:
1. INT divided by INT is INT, the decimals are cut off and not rounded.
2. The trap is set when NUMBER is translated to INT, and it closes in a query that nobody touched.
3. Dividing by zero raises an error on both sides, so it is not a silent difference.
*/
